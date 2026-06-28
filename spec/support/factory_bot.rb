RSpec.configure do |config|
  # Lets specs call `build`/`create` directly instead of `FactoryBot.create`.
  config.include FactoryBot::Syntax::Methods
end
