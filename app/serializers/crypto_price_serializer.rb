# Plain-Ruby serializer for a CryptoPrice.
#
# Defines the JSON-ready payload shape in exactly one place. Used both by the
# read endpoint (PricesController) and by the write-through cache
# (PriceFetcherService), which guarantees a cached payload is byte-for-byte
# what the endpoint would have rendered.
class CryptoPriceSerializer
  def self.call(record)
    new(record).as_json
  end

  def initialize(record)
    @record = record
  end

  def as_json(*)
    {
      symbol: @record.symbol,
      price: @record.price.to_f,
      currency: @record.currency,
      updated_at: @record.updated_at.utc.iso8601
    }
  end
end
