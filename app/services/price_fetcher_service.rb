# Orchestrates a single fetch-and-store cycle for one symbol.
#
# Where Coingecko::Client only knows HTTP, this service ties together the three
# things we want to happen on a fetch: (1) call the client, (2) persist the
# price, (3) refresh the cache. Crucially it SWALLOWS client failures instead of
# raising, so when CoinGecko is down the API can keep serving the last stored
# value. It always reports what happened via a Result object.
#
# Usage:
#   PriceFetcherService.new("bitcoin").call  #=> #<Result success=true ...>
class PriceFetcherService
  # A tiny value object describing the outcome of #call. Using a Result instead
  # of returning a bare boolean/record lets callers ask `result.success?` and
  # read `result.error` without us raising exceptions for an expected outcome.
  # `keyword_init: true` means you build it with names: Result.new(success: true).
  Result = Struct.new(:success, :record, :error, keyword_init: true) do
    def success? = success
  end

  # `client:` is injected (defaulting to a real client) so tests can pass a fake
  # one and never touch the network. This is dependency injection.
  def initialize(symbol, currency: "usd", client: Coingecko::Client.new)
    @symbol = symbol.to_s.downcase # normalize so "BTC" and "btc" map to one row
    @currency = currency
    @client = client
  end

  # Runs the fetch→persist→cache cycle. The `rescue` is the whole point of this
  # class: an upstream failure becomes a failed Result, never an exception that
  # would crash the job or leave data half-written.
  def call
    data = @client.price(@symbol, currency: @currency)
    record = persist(data)
    PriceCache.write(@symbol, CryptoPriceSerializer.call(record)) # keep cache fresh
    Rails.logger.info("[PriceFetcher] stored #{@symbol} = #{record.price} #{record.currency}")
    Result.new(success: true, record: record)
  rescue Coingecko::Client::Error => e
    # Fallback path: do NOT raise. The previously stored row is left untouched,
    # so the read endpoint keeps serving the last known price.
    Rails.logger.error("[PriceFetcher] #{@symbol} failed: #{e.message}")
    Result.new(success: false, error: e.message)
  end

  private

  # Upsert: find the existing row for this symbol or build a new one, then update
  # it. We keep exactly one row per symbol (find_or_initialize_by + the unique
  # index on the model), so the table always holds the latest price.
  def persist(data)
    record = CryptoPrice.find_or_initialize_by(symbol: @symbol)
    record.assign_attributes(price: data[:price], currency: data[:currency])
    # Touch updated_at even when the price is unchanged, so the timestamp always
    # reflects the last successful fetch (useful for spotting a stalled feed).
    record.updated_at = Time.current
    record.save!
    record
  end
end
