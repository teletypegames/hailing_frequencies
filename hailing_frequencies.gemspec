require_relative "lib/hailing_frequencies/version"

Gem::Specification.new do |spec|
  spec.name        = "hailing_frequencies"
  spec.version     = HailingFrequencies::VERSION
  spec.authors     = [ "Teletype Games" ]
  spec.summary     = "ActivityPub actors for a Rails app: publish, follow, receive"
  spec.description = "A mountable Rails engine that gives an app's own actors (services, groups, people) a place " \
                     "on the fediverse: WebFinger, actor documents, outboxes, signed inboxes, a delivery queue " \
                     "with retries, followers, reactions and the posts that reach the actors, handed to the app."
  spec.license     = "MIT"
  spec.homepage    = "https://teletypegames.org"

  spec.required_ruby_version = ">= 3.2"

  spec.metadata["allowed_push_host"] = "https://git.teletypegames.org/api/packages/engines/rubygems"
  spec.metadata["source_code_uri"]   = "https://git.teletypegames.org/engines/hailing_frequencies"
  spec.metadata["documentation_uri"] = "https://wiki.teletypegames.org/rdoc/hailing_frequencies/latest/"

  spec.files = Dir["lib/**/*", "app/**/*", "config/**/*", "db/**/*", "README.md", "LICENSE"]

  spec.add_dependency "apipie-rails", ">= 1.4"
  spec.add_dependency "rails", ">= 7.1"
end
