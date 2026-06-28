require "rails_helper"

RSpec.describe PriceCache do
  let(:payload) do
    { symbol: "bitcoin", price: 104_352.33, currency: "usd", updated_at: "2026-06-28T00:00:00Z" }
  end

  describe ".key" do
    it "namespaces and downcases the symbol" do
      expect(described_class.key("BITCOIN")).to eq("crypto_price:bitcoin")
    end
  end

  describe ".write / .read" do
    it "round-trips a payload" do
      described_class.write("bitcoin", payload)

      expect(described_class.read("bitcoin")).to eq(payload)
    end

    it "is case-insensitive across write and read" do
      described_class.write("BITCOIN", payload)

      expect(described_class.read("bitcoin")).to eq(payload)
    end
  end

  describe ".fetch" do
    it "returns the cached value and skips the block on a hit" do
      described_class.write("bitcoin", payload)

      expect { |probe| described_class.fetch("bitcoin", &probe) }.not_to yield_control
      expect(described_class.fetch("bitcoin") { raise "should not run" }).to eq(payload)
    end

    it "computes, caches, and returns the value on a miss" do
      result = described_class.fetch("bitcoin") { payload }

      expect(result).to eq(payload)
      expect(described_class.read("bitcoin")).to eq(payload)
    end

    it "never memoizes a nil result (so a 404 is not cached)" do
      described_class.fetch("ghost") { nil }

      expect(described_class.read("ghost")).to be_nil
    end
  end
end
