FactoryBot.define do
  factory :crypto_price do
    sequence(:symbol) { |n| "coin#{n}" }
    price { 104_352.33 }
    currency { "usd" }

    trait :bitcoin do
      symbol { "bitcoin" }
      price { 104_352.33 }
    end
  end
end
