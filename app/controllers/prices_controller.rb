# Handles GET /prices/:symbol — the only public endpoint.
#
# It is READ-ONLY and never calls CoinGecko: that's the background job's job.
# The lookup order is cache -> database -> 404. On a cache miss it warms the
# cache from the DB, so even if the fetch job is down we keep serving the last
# stored price. Each method is kept tiny so the flow reads top to bottom.
class PricesController < ApplicationController
  def show
    # PriceCache.fetch returns the cached payload, or runs the block (a DB
    # lookup) on a miss and caches the result. nil means "not found anywhere".
    payload = PriceCache.fetch(symbol) { price_from_db }
    return render_not_found unless payload

    # Add the success flag at the edge so the cached payload stays clean.
    render json: payload.merge(success: true), status: :ok
  end

  private

  # Symbols are case-insensitive: "BTC" and "btc" are the same coin.
  def symbol
    params[:symbol].to_s.downcase
  end

  # The block PriceCache calls on a miss: load the row and serialize it, or
  # return nil if we've never stored this symbol.
  def price_from_db
    record = CryptoPrice.find_by(symbol: symbol)
    CryptoPriceSerializer.call(record) if record
  end

  def render_not_found
    render json: { success: false, error: "price not found for '#{symbol}'" },
           status: :not_found
  end
end
