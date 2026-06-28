# Stores the most recently fetched price for a single cryptocurrency.
#
# There is exactly one row per symbol — PriceFetcherService upserts it on every
# successful fetch rather than inserting history. Columns (see the migration):
#   symbol   :string  e.g. "bitcoin" (unique, case-insensitive)
#   price    :decimal precision 20, scale 8 — decimal, never float, to avoid
#                     floating-point rounding errors on money
#   currency :string  e.g. "usd"
class CryptoPrice < ApplicationRecord
  # Every symbol is required and unique. case_sensitive: false means "BITCOIN"
  # can't sneak in alongside "bitcoin"; it's backed by a unique DB index for a
  # hard guarantee even under concurrent writes.
  validates :symbol, presence: true, uniqueness: { case_sensitive: false }
  # A price must exist and can't be negative.
  validates :price, presence: true, numericality: { greater_than_or_equal_to: 0 }
  validates :currency, presence: true
end