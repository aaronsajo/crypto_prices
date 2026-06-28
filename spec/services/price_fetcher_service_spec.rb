require "rails_helper"

RSpec.describe PriceFetcherService do
  let(:client) { instance_double(Coingecko::Client) }

  describe "#call on success" do
    before do
      allow(client).to receive(:price).with("bitcoin", currency: "usd")
        .and_return(price: 50_000.0, currency: "usd", last_updated_at: 1)
    end

    subject(:result) { described_class.new("bitcoin", client: client).call }

    it "returns a successful result carrying the record" do
      expect(result).to be_success
      expect(result.record.symbol).to eq("bitcoin")
    end

    it "persists the latest price" do
      result
      expect(CryptoPrice.find_by(symbol: "bitcoin").price.to_f).to eq(50_000.0)
    end

    it "upserts an existing symbol instead of duplicating it" do
      create(:crypto_price, symbol: "bitcoin", price: 1.0)

      expect { result }.not_to change(CryptoPrice, :count)
      expect(CryptoPrice.find_by(symbol: "bitcoin").price.to_f).to eq(50_000.0)
    end

    it "writes the fresh price through to the cache" do
      result
      expect(PriceCache.read("bitcoin")).to include(symbol: "bitcoin", price: 50_000.0)
    end
  end

  describe "#call on failure (fallback contract)" do
    before do
      allow(client).to receive(:price).and_raise(Coingecko::Client::Error, "boom")
    end

    subject(:result) { described_class.new("bitcoin", client: client).call }

    it "returns a failed result and does not raise" do
      expect(result).not_to be_success
      expect(result.error).to eq("boom")
    end

    it "leaves the last stored price untouched" do
      create(:crypto_price, symbol: "bitcoin", price: 99.0)

      result

      expect(CryptoPrice.find_by(symbol: "bitcoin").price.to_f).to eq(99.0)
    end

    it "does not create a row when none existed" do
      expect { result }.not_to change(CryptoPrice, :count)
    end
  end
end
