# frozen_string_literal: true

require "hailing_frequencies"

module Dummy
  class Application < Rails::Application
    config.load_defaults Rails::VERSION::STRING.to_f
    config.root = File.expand_path("..", __dir__)
    config.eager_load = false
    config.secret_key_base = "test" * 16
    config.hosts.clear
    config.active_job.queue_adapter = :test
    config.cache_store = :memory_store
    config.logger = Logger.new(nil)
    config.active_record.maintain_test_schema = false
  end
end
