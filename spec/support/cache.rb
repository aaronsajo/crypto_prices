RSpec.configure do |config|
  # The test cache store is a process-wide singleton, so clear it between
  # examples to keep cache specs independent.
  config.before { Rails.cache.clear }
end
