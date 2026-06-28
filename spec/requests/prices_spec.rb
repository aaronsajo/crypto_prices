require "rails_helper"

RSpec.describe "GET /prices/:symbol", type: :request do
  it "serves the cached price on a hit without reading the DB" do
    PriceCache.write("bitcoin",
                     symbol: "bitcoin", price: 1.5, currency: "usd",
                     updated_at: "2026-06-28T00:00:00Z")
    expect(CryptoPrice).not_to receive(:find_by)

    get "/prices/bitcoin"

    expect(response).to have_http_status(:ok)
    expect(JSON.parse(response.body))
      .to include("success" => true, "symbol" => "bitcoin", "price" => 1.5)
  end

  it "warms the cache from the DB on a miss" do
    create(:crypto_price, symbol: "ethereum", price: 3_200.0)

    get "/prices/ethereum"

    expect(response).to have_http_status(:ok)
    expect(JSON.parse(response.body)).to include("symbol" => "ethereum", "price" => 3_200.0)
    expect(PriceCache.read("ethereum")).to include(symbol: "ethereum", price: 3_200.0)
  end

  it "is case-insensitive on the symbol" do
    create(:crypto_price, symbol: "bitcoin", price: 100.0)

    get "/prices/BITCOIN"

    expect(response).to have_http_status(:ok)
    expect(JSON.parse(response.body)).to include("symbol" => "bitcoin")
  end

  it "returns 404 when the symbol is unknown to both cache and DB" do
    get "/prices/unknowncoin"

    expect(response).to have_http_status(:not_found)
    body = JSON.parse(response.body)
    expect(body["success"]).to be(false)
    expect(body["error"]).to match(/not found/)
  end

  it "never caches a 404" do
    get "/prices/ghost"

    expect(PriceCache.read("ghost")).to be_nil
  end
end
