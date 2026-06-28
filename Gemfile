source "https://rubygems.org"

ruby "3.3.6"

gem "rails", "~> 8.0.0"

# Database (sqlite for the take-home; swap for pg in production)
gem "sqlite3", ">= 2.1"

# Web server
gem "puma", ">= 6.0"

# HTTP client for the CoinGecko API
gem "httparty"

# Background processing + scheduling
gem "sidekiq"
gem "sidekiq-cron"

# Redis powers both Sidekiq and the Rails cache store
gem "redis", ">= 5.0"

# Boot speed
gem "bootsnap", require: false

group :development, :test do
  gem "rspec-rails"
  gem "factory_bot_rails"
  gem "faker"
  gem "debug", platforms: %i[mri], require: "debug/prelude"
end

group :test do
  gem "shoulda-matchers"
  gem "webmock"
  gem "database_cleaner-active_record"
  gem "simplecov", require: false
end