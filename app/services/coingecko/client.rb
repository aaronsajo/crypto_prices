require "httparty"

module Coingecko
  # Thin wrapper around the CoinGecko REST API.
  #
  # This class has ONE job: talk HTTP to CoinGecko, turn any failure into a
  # single domain error (Coingecko::Client::Error), and return a plain Ruby
  # Hash. It deliberately knows nothing about our database or cache so it can be
  # reused and tested in isolation. The rest of the app (the service, the job)
  # builds on top of this boundary.
  #
  # `include HTTParty` mixes in HTTP helpers like `.get`; `base_uri` sets the
  # host so each request only needs the path (e.g. "/simple/price").
  class Client
    include HTTParty
    base_uri "https://api.coingecko.com/api/v3"

    DEFAULT_TIMEOUT = 5 # seconds — fail fast rather than hang a request/job

    # The low-level networking exceptions HTTParty can raise. We catch this whole
    # list in one place (fetch_price) and re-raise it as our own Error, so the
    # rest of the codebase never has to know about Net::* or socket errors.
    NETWORK_ERRORS = [
      Net::OpenTimeout, Net::ReadTimeout, SocketError, Errno::ECONNREFUSED,
      HTTParty::Error
    ].freeze

    # One error type for every failure mode (timeout, non-2xx, bad JSON, unknown
    # symbol). Callers rescue this single class instead of a long list.
    class Error < StandardError; end

    # The API key defaults to the app-wide key (see .default_api_key) but can be
    # injected in tests, e.g. Coingecko::Client.new(api_key: "test-key").
    def initialize(api_key: self.class.default_api_key)
      @api_key = api_key
    end

    # Fetch the current price for one coin.
    #
    # @param symbol   [String] CoinGecko coin id, e.g. "bitcoin"
    # @param currency [String] fiat currency, e.g. "usd"
    # @return [Hash]   e.g. { price: 104352.33, currency: "usd", last_updated_at: 1719... }
    # @raise [Coingecko::Client::Error] on any failure
    def price(symbol, currency: "usd")
      response = fetch_price(symbol, currency)
      parse(response, symbol, currency)
    end

    # Resolve the API key once, preferring the environment (12-factor config) and
    # falling back to encrypted Rails credentials. Either way the key never has
    # to be hard-coded in source.
    def self.default_api_key
      ENV["COINGECKO_API_KEY"].presence ||
        Rails.application.credentials.dig(:coingecko, :api_key)
    end

    private

    # Make the actual HTTP call. CoinGecko demo keys are sent as a header, not a
    # query param. Any network-level failure is converted into our domain Error.
    def fetch_price(symbol, currency)
      self.class.get(
        "/simple/price",
        query: { ids: symbol, vs_currencies: currency, include_last_updated_at: true },
        headers: { "x-cg-demo-api-key" => @api_key.to_s },
        timeout: DEFAULT_TIMEOUT
      )
    rescue *NETWORK_ERRORS => e
      raise Error, "network error: #{e.class} #{e.message}"
    end

    # Turn the raw HTTP response into our Hash, raising a clear Error at each
    # thing that can go wrong: a non-2xx status, unparseable JSON, or a body that
    # doesn't actually contain the coin we asked for (CoinGecko returns 200 with
    # an empty object for an unknown id).
    def parse(response, symbol, currency)
      raise Error, "unexpected status #{response.code}" unless response.success?

      body = JSON.parse(response.body)
      # `a or raise` reads as "use a, but if it's nil/false, raise instead".
      coin = body[symbol] or raise Error, "no data for symbol '#{symbol}'"
      build(coin, currency)
    rescue JSON::ParserError => e
      raise Error, "invalid JSON: #{e.message}"
    end

    # Pull the requested currency's price out of the coin payload and shape the
    # final hash. Raises if the coin exists but not in the currency we asked for.
    def build(coin, currency)
      value = coin[currency] or raise Error, "no '#{currency}' price in response"
      { price: value, currency: currency, last_updated_at: coin["last_updated_at"] }
    end
  end
end