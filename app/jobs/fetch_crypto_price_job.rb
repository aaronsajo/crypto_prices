# Background job that keeps stored prices fresh.
#
# It runs every minute via sidekiq-cron (see config/schedule.yml). This class is
# intentionally thin: it only decides WHICH symbols to refresh and then delegates
# the real work to PriceFetcherService. Because that service never raises, one
# bad symbol can't stop the others from being refreshed.
#
#   FetchCryptoPriceJob.perform_now            # refresh all tracked symbols
#   FetchCryptoPriceJob.perform_now("bitcoin") # refresh just one
class FetchCryptoPriceJob < ApplicationJob
  queue_as :default

  # Coins we always track, even before anyone has requested them.
  DEFAULT_SYMBOLS = %w[bitcoin ethereum].freeze

  # `symbol` is optional: nil means "refresh everything we track".
  def perform(symbol = nil)
    symbols_to_fetch(symbol).each { |s| fetch(s) }
  end

  private

  # If a specific symbol was given, just that one. Otherwise the default list
  # PLUS every symbol already in the DB — so a coin requested once keeps getting
  # refreshed automatically. `uniq` avoids fetching the same coin twice.
  def symbols_to_fetch(symbol)
    return [symbol.to_s.downcase] if symbol.present?

    (DEFAULT_SYMBOLS + CryptoPrice.pluck(:symbol)).uniq
  end

  # Delegate one symbol to the service and log the outcome.
  def fetch(symbol)
    result = PriceFetcherService.new(symbol).call
    log(symbol, result)
  end

  # Success is logged at info; a failure is a warning (not an error) because it's
  # an expected, handled condition — we simply keep the previous price.
  def log(symbol, result)
    if result.success?
      Rails.logger.info("[FetchCryptoPriceJob] success #{symbol}")
    else
      Rails.logger.warn("[FetchCryptoPriceJob] failure #{symbol}: #{result.error}")
    end
  end
end