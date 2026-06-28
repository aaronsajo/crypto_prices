# Crypto Prices API

A small Rails 8 API that fetches cryptocurrency prices from [CoinGecko](https://www.coingecko.com/),
persists the latest value for each tracked coin, and serves it from a cache. A
background job refreshes prices every minute. If CoinGecko is unavailable, the
API keeps serving the last known price.

## Overview

```
GET /prices/:symbol  ->  { "symbol": "bitcoin", "price": 104352.33,
                           "currency": "usd", "updated_at": "...", "success": true }
```

The request path and the fetch path are deliberately separate:

- **Read path** (`GET /prices/:symbol`) never calls CoinGecko. It reads the
  cache, falls back to the database, and warms the cache on a miss. This keeps
  responses fast and isolates clients from upstream latency or outages.
- **Write path** (`FetchCryptoPriceJob` → `PriceFetcherService` →
  `Coingecko::Client`) runs on a schedule, fetches fresh prices, persists them,
  and writes them through to the cache.

## Architecture

```
HTTP GET /prices/:symbol
        │
        ▼
PricesController ──reads── PriceCache ──miss──▶ CryptoPrice (DB) ──warms──▶ PriceCache
                                                                              ▲
sidekiq-cron (every minute)                                                   │ write-through
        │                                                                     │
        ▼                                                                     │
FetchCryptoPriceJob ──▶ PriceFetcherService ──▶ Coingecko::Client (HTTP)      │
                              │                                               │
                              └── persists ──▶ CryptoPrice (DB) ──────────────┘
```

Responsibilities are split by layer:

| Component | Responsibility |
|-----------|----------------|
| `Coingecko::Client` | Talk HTTP to CoinGecko; translate every failure into one `Coingecko::Client::Error`; return a plain hash. Knows nothing about the DB or cache. |
| `PriceFetcherService` | Orchestrate one fetch→persist→cache cycle for a symbol; swallow client errors so the last stored value survives; report the outcome via a `Result`. |
| `FetchCryptoPriceJob` | Scheduled entry point. Decide which symbols to refresh and run the service for each. Never raises. |
| `PriceCache` | Single owner of the cache key format and TTL. Read-through for the endpoint, write-through for the fetcher. |
| `CryptoPriceSerializer` | Single definition of the JSON payload shape, shared by the endpoint and the cache. |
| `PricesController` | Thin read-only endpoint: cache → DB → 404. |
| `CryptoPrice` | One row per symbol; validations + a unique index on `symbol`. |

## Folder structure

```
app/
  controllers/prices_controller.rb     # GET /prices/:symbol
  jobs/fetch_crypto_price_job.rb        # scheduled refresh
  models/crypto_price.rb                # persistence + validations
  serializers/crypto_price_serializer.rb
  services/
    coingecko/client.rb                 # HTTP boundary
    price_fetcher_service.rb            # fetch + persist + cache orchestration
    price_cache.rb                      # cache abstraction
config/
  initializers/sidekiq.rb               # Sidekiq + cron schedule loading
  schedule.yml                          # sidekiq-cron schedule (every minute)
  routes.rb
spec/                                   # RSpec suite (see Running the tests)
```

## Requirements

- Ruby 3.3.6 (see `.ruby-version`)
- Redis (powers both Sidekiq and the production cache)
- SQLite (default; swap for PostgreSQL in production via `config/database.yml`)

## Setup & installation

```bash
bundle install
bin/rails db:prepare      # create + migrate
```

## Environment variables

| Variable | Purpose | Default |
|----------|---------|---------|
| `COINGECKO_API_KEY` | CoinGecko demo API key (sent as the `x-cg-demo-api-key` header) | falls back to `Rails.application.credentials.dig(:coingecko, :api_key)` |
| `REDIS_URL` | Redis connection for Sidekiq and the production cache | `redis://localhost:6379/0` |
| `RAILS_MAX_THREADS` | DB connection pool / Puma threads | `5` |

The API key is read from the environment first, then from encrypted Rails
credentials, so it never needs to live in source. For local development:

```bash
export COINGECKO_API_KEY="your-demo-key"
```

## Running the app

Start the API server:

```bash
bin/rails server
```

Start the background worker (processes jobs **and** loads the cron schedule):

```bash
bundle exec sidekiq
```

The schedule lives in `config/schedule.yml` and is loaded by the Sidekiq server
on boot (`config/initializers/sidekiq.rb`). The `fetch_crypto_prices` job runs
every minute (`"* * * * *"`). No separate scheduler process is required —
`sidekiq-cron` runs inside the Sidekiq process.

To trigger a fetch manually:

```bash
bin/rails runner 'FetchCryptoPriceJob.perform_now'            # all tracked symbols
bin/rails runner 'FetchCryptoPriceJob.perform_now("bitcoin")' # one symbol
```

## Running the tests

```bash
bundle exec rspec
```

The suite mocks every outbound HTTP request with WebMock
(`WebMock.disable_net_connect!`) — the real CoinGecko API is never called.
Coverage is reported by SimpleCov to `coverage/`.

## API examples

```bash
# Known symbol (served from cache or DB)
$ curl localhost:3000/prices/bitcoin
{"symbol":"bitcoin","price":104352.33,"currency":"usd","updated_at":"2026-06-28T12:00:00Z","success":true}

# Unknown symbol
$ curl -i localhost:3000/prices/notacoin
HTTP/1.1 404 Not Found
{"success":false,"error":"price not found for 'notacoin'"}
```

## Design decisions

**Read and write paths are separate.** The endpoint is read-only and never
calls CoinGecko, so client latency is decoupled from upstream behaviour and a
slow or failing CoinGecko can never block or break a request.

**Failures are normalized at the HTTP boundary.** `Coingecko::Client` converts
timeouts, non-2xx responses, bad JSON, and unknown symbols into a single
`Coingecko::Client::Error`. Callers rescue one thing instead of a zoo of network
exceptions.

**The fetcher swallows errors by design.** `PriceFetcherService` rescues
`Coingecko::Client::Error`, logs it, and returns an unsuccessful `Result`
without raising. The existing row is left untouched, so the API keeps serving
the last known price — this is the fallback requirement.

**Dependency injection for testability.** The service takes an injectable
`client:`, and the job resolves the service by name, so both can be tested in
isolation without hitting the network.

**Money is stored as `decimal(20, 8)`, never a float,** to avoid rounding error.

**Sidekiq over Solid Queue.** The app uses Sidekiq + sidekiq-cron + Redis for
both queuing and scheduling. The Rails 8 default Solid Queue / Cache / Cable
scaffolding was removed so the configured stack matches the gems actually in the
`Gemfile`.

## Caching strategy

`PriceCache` is the single owner of the cache key (`crypto_price:<symbol>`) and
TTL (10 minutes), so the read and write paths can never drift apart.

- **Read-through:** on a miss the endpoint loads from the DB and warms the
  cache. A missing record (404) is never cached.
- **Write-through:** every successful fetch writes the fresh payload to the
  cache, so the cache tracks the once-a-minute refresh and is never staler than
  the database. The 10-minute TTL is only a safety net for when the worker stops.

Backed by `:memory_store` in development, `:redis_cache_store` in production
(shared across web and worker processes), and an in-memory store in test.

## Failure strategy

| Failure | Behaviour |
|---------|-----------|
| CoinGecko timeout / 5xx / 429 | Client raises a domain error; service logs and returns failure; **last stored price keeps being served**. |
| Unknown symbol from CoinGecko | Treated as a fetch failure; nothing is persisted. |
| Symbol never seen, requested via API | `404 Not Found` with a JSON error body. |
| Worker down | Endpoint keeps serving the last persisted price from the DB (re-warming the cache as needed). |

## Assumptions

- A coin is "tracked" once it appears in the database; the job refreshes a
  default set (`bitcoin`, `ethereum`) plus every symbol already stored, so a coin
  requested once keeps getting refreshed.
- Prices are quoted in USD. The plumbing supports other currencies
  (`PriceFetcherService.new(symbol, currency: "eur")`) but the endpoint exposes
  USD only.
- `updated_at` reflects the time of the last successful fetch, not CoinGecko's
  `last_updated_at`.

## Future improvements

- Expose currency as a query parameter (`/prices/bitcoin?currency=eur`).
- Track price history (a row per fetch) instead of upserting a single row.
- Add metrics / instrumentation: fetch latency, success rate, cache hit rate.
- Move the tracked-symbol allowlist into configuration.
- Rate-limit the public endpoint and add request authentication.
- Swap SQLite for PostgreSQL in production.
