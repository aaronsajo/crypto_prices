RSpec.configure do |config|
  # Use the in-memory test adapter so jobs don't touch Redis/Sidekiq and specs
  # can assert on enqueued jobs when needed.
  config.before(:suite) { ActiveJob::Base.queue_adapter = :test }

  # `perform_enqueued_jobs`, `have_enqueued_job`, etc.
  config.include ActiveJob::TestHelper
end
