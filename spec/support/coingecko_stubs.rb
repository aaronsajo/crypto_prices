# WebMock helpers for the CoinGecko /simple/price endpoint. Centralised here so
# specs describe *what* CoinGecko returns, not the mechanics of stubbing it.
module CoingeckoStubs
  def coingecko_url
    "https://api.coingecko.com/api/v3/simple/price"
  end

  def stub_coingecko_success(symbol:, price: 104_352.33, currency: "usd", last_updated_at: 1_719_000_000)
    stub_request(:get, coingecko_url)
      .with(query: { ids: symbol, vs_currencies: currency, include_last_updated_at: "true" })
      .to_return(
        status: 200,
        body: { symbol => { currency => price, "last_updated_at" => last_updated_at } }.to_json,
        headers: { "Content-Type" => "application/json" }
      )
  end

  def stub_coingecko_status(symbol:, status:, currency: "usd")
    stub_request(:get, coingecko_url)
      .with(query: { ids: symbol, vs_currencies: currency, include_last_updated_at: "true" })
      .to_return(status: status, body: "")
  end

  def stub_coingecko_timeout(symbol:, currency: "usd")
    stub_request(:get, coingecko_url)
      .with(query: { ids: symbol, vs_currencies: currency, include_last_updated_at: "true" })
      .to_timeout
  end

  # 200 OK but an empty object: CoinGecko's response when the coin id is unknown.
  def stub_coingecko_unknown_symbol(symbol:, currency: "usd")
    stub_request(:get, coingecko_url)
      .with(query: { ids: symbol, vs_currencies: currency, include_last_updated_at: "true" })
      .to_return(status: 200, body: {}.to_json, headers: { "Content-Type" => "application/json" })
  end
end

RSpec.configure { |config| config.include CoingeckoStubs }
