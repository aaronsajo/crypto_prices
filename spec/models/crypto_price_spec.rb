require "rails_helper"

RSpec.describe CryptoPrice, type: :model do
  subject { build(:crypto_price) }

  it { is_expected.to validate_presence_of(:symbol) }
  it { is_expected.to validate_presence_of(:currency) }
  it { is_expected.to validate_presence_of(:price) }
  it { is_expected.to validate_numericality_of(:price).is_greater_than_or_equal_to(0) }

  it "rejects a negative price" do
    expect(build(:crypto_price, price: -1)).to be_invalid
  end

  it "enforces case-insensitive uniqueness of the symbol" do
    create(:crypto_price, symbol: "bitcoin")
    duplicate = build(:crypto_price, symbol: "BITCOIN")

    expect(duplicate).to be_invalid
    expect(duplicate.errors[:symbol]).to be_present
  end
end
