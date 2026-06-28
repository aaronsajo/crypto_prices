class CreateCryptoPrices < ActiveRecord::Migration[8.0]
  def change
    create_table :crypto_prices do |t|
      t.string  :symbol,   null: false
      t.decimal :price,    null: false, precision: 20, scale: 8
      t.string  :currency, null: false, default: "usd"

      t.timestamps
    end

    add_index :crypto_prices, :symbol, unique: true
  end
end