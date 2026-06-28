require "rails_helper"

RSpec.describe FetchCryptoPriceJob, type: :job do
  let(:success) { PriceFetcherService::Result.new(success: true) }
  let(:service) { instance_double(PriceFetcherService, call: success) }

  describe "#perform" do
    it "refreshes every default symbol when called with no argument" do
      allow(PriceFetcherService).to receive(:new).and_return(service)

      described_class.perform_now

      expect(PriceFetcherService).to have_received(:new).with("bitcoin")
      expect(PriceFetcherService).to have_received(:new).with("ethereum")
    end

    it "also refreshes any symbol already stored in the DB" do
      create(:crypto_price, symbol: "solana")
      allow(PriceFetcherService).to receive(:new).and_return(service)

      described_class.perform_now

      expect(PriceFetcherService).to have_received(:new).with("solana")
    end

    it "refreshes only the given symbol (downcased) when one is passed" do
      allow(PriceFetcherService).to receive(:new).and_return(service)

      described_class.perform_now("Dogecoin")

      expect(PriceFetcherService).to have_received(:new).with("dogecoin")
      expect(PriceFetcherService).not_to have_received(:new).with("bitcoin")
    end

    it "does not raise when a fetch fails (the service swallows the error)" do
      failing = instance_double(
        PriceFetcherService,
        call: PriceFetcherService::Result.new(success: false, error: "down")
      )
      allow(PriceFetcherService).to receive(:new).and_return(failing)

      expect { described_class.perform_now }.not_to raise_error
    end
  end
end
