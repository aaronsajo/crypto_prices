# Single owner of the crypto-price cache.
#
# The key format and TTL live here so the read path (PricesController) and the
# write path (PriceFetcherService) can never drift out of sync. Backed by
# Rails.cache: Redis in production, in-memory in development and test.
class PriceCache
  TTL = 10.minutes

  class << self
    def read(symbol)
      Rails.cache.read(key(symbol))
    end

    # Write-through: called after every successful fetch so the cache always
    # reflects the freshest persisted price. Returns the payload for chaining.
    def write(symbol, payload)
      Rails.cache.write(key(symbol), payload, expires_in: TTL)
      payload
    end

    # Read-through: serve the cached payload, or compute it once via the block,
    # cache it, and return it. Nothing is cached when the block yields nil
    # (a missing record), so a 404 never gets memoized.
    def fetch(symbol)
      if (cached = read(symbol))
        Rails.logger.info("[PriceCache] hit #{key(symbol)}")
        return cached
      end

      Rails.logger.info("[PriceCache] miss #{key(symbol)}")
      value = yield
      value && write(symbol, value)
    end

    def key(symbol)
      "crypto_price:#{symbol.to_s.downcase}"
    end
  end
end
