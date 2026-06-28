Rails.application.routes.draw do
  # symbol is constrained to letters/digits/dashes so "/prices/btc-usd" works
  # and odd paths don't reach the controller.
  get "/prices/:symbol", to: "prices#show", constraints: { symbol: /[a-zA-Z0-9\-]+/ }

  # Sidekiq Web UI (optional, handy in development)
  # require "sidekiq/web"
  # mount Sidekiq::Web => "/sidekiq"
end