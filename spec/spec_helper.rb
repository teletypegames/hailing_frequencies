# frozen_string_literal: true

ENV["RAILS_ENV"] ||= "test"

require_relative "dummy/config/environment"
require "rspec/rails"
require "webmock/rspec"

ActiveRecord::Migration.suppress_messages do
  load File.expand_path("../db/migrate/20261216090000_create_hailing_frequencies_tables.rb", __dir__)
  CreateHailingFrequenciesTables.new.migrate(:up)
end

Dir[File.join(__dir__, "support", "*.rb")].each { |file| require file }

RSpec.configure do |config|
  config.use_transactional_fixtures = true
  config.include ActiveJob::TestHelper
  config.include Fixtures
  config.before do
    HailingFrequencies.reset_config!
    HailingFrequencies.configure do |hf|
      hf.domains = { "example.org" => "https://example.org", "bbs.example.org" => "https://bbs.example.org" }
      hf.key_sealer = HailingFrequencies::KeySealer.new("spec")
    end
    Rails.cache.clear
    WebMock.disable_net_connect!
    allow(Resolv).to receive(:getaddresses).and_return([ "93.184.216.34" ])
  end
end
