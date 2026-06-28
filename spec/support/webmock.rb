require "webmock/rspec"

# Never let a spec hit the real network. CoinGecko (and everything else) must be
# stubbed; localhost stays open for the test server used by request specs.
WebMock.disable_net_connect!(allow_localhost: true)
