# frozen_string_literal: true

module HailingFrequencies
  # The mountable engine: the models, controllers, jobs and services under
  # +app/+, the routes of the mount path (config/routes.rb) and the tables
  # (<tt>bin/rails hailing_frequencies:install:migrations</tt>).
  class Engine < ::Rails::Engine
    isolate_namespace HailingFrequencies
  end
end
