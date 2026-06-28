# Sidekiq runs our background jobs, and sidekiq-cron adds scheduled (recurring)
# jobs on top of it. Both the web app (the "client", which enqueues jobs) and the
# worker (the "server", which runs them) need to know how to reach Redis, which
# is where the job queue lives.
require "sidekiq"
require "sidekiq-cron"

REDIS_URL = ENV.fetch("REDIS_URL", "redis://localhost:6379/0")

# Configuration for the worker process (started with `bundle exec sidekiq`).
Sidekiq.configure_server do |config|
  config.redis = { url: REDIS_URL }

  # Register the cron schedule once, when the worker boots. We do this on the
  # server only (not the client) so the schedule is owned in one place. The
  # schedule itself lives in config/schedule.yml.
  config.on(:startup) do
    schedule_file = Rails.root.join("config/schedule.yml")
    if File.exist?(schedule_file)
      Sidekiq::Cron::Job.load_from_hash!(YAML.load_file(schedule_file))
    end
  end
end

# Configuration for the web/app process, which only enqueues jobs.
Sidekiq.configure_client do |config|
  config.redis = { url: REDIS_URL }
end