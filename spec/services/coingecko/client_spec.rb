require "rails_helper"

RSpec.describe Coingecko::Client do
  subject(:client) { described_class.new(api_key: "test-key") }

  describe "#price" do
    it "returns parsed price data on success" do
      stub_coingecko_success(symbol: "bitcoin", price: 104_352.33, last_updated_at: 1_719_000_000)

      expect(client.price("bitcoin")).to eq(
        price: 104_352.33, currency: "usd", last_updated_at: 1_719_000_000
      )
    end

    it "sends the demo API key as a header" do
      stub_coingecko_success(symbol: "bitcoin")

      client.price("bitcoin")

      expect(WebMock).to have_requested(:get, coingecko_url)
        .with(query: hash_including("ids" => "bitcoin"),
              headers: { "x-cg-demo-api-key" => "test-key" })
    end

    it "raises a domain error on a non-2xx response" do
      stub_coingecko_status(symbol: "bitcoin", status: 429)

      expect { client.price("bitcoin") }
        .to raise_error(Coingecko::Client::Error, /status 429/)
    end

    it "raises a domain error on a timeout" do
      stub_coingecko_timeout(symbol: "bitcoin")

      expect { client.price("bitcoin") }
        .to raise_error(Coingecko::Client::Error, /network error/)
    end

    it "raises a domain error on invalid JSON" do
      stub_request(:get, coingecko_url)
        .with(query: hash_including("ids" => "bitcoin"))
        .to_return(status: 200, body: "not-json")

      expect { client.price("bitcoin") }
        .to raise_error(Coingecko::Client::Error, /invalid JSON/)
    end

    it "raises a domain error when the symbol is unknown" do
      stub_coingecko_unknown_symbol(symbol: "doesnotexist")

      expect { client.price("doesnotexist") }
        .to raise_error(Coingecko::Client::Error, /no data for symbol/)
    end

    it "raises a domain error when the requested currency is absent from the payload" do
      stub_request(:get, coingecko_url)
        .with(query: hash_including("ids" => "bitcoin"))
        .to_return(status: 200,
                   body: { "bitcoin" => { "last_updated_at" => 1 } }.to_json,
                   headers: { "Content-Type" => "application/json" })

      expect { client.price("bitcoin") }
        .to raise_error(Coingecko::Client::Error, /no 'usd' price/)
    end
  end
end
