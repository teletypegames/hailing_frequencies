# frozen_string_literal: true

require "rails"
require "active_record/railtie"
require "action_controller/railtie"
require "active_job/railtie"
require "apipie-rails"

require "hailing_frequencies/version"
require "hailing_frequencies/constants"
require "hailing_frequencies/configuration"
require "hailing_frequencies/key_sealer"
require "hailing_frequencies/signature"
require "hailing_frequencies/http"
require "hailing_frequencies/content"
require "hailing_frequencies/documents"
require "hailing_frequencies/engine"

# HailingFrequencies gives a Rails app's own actors a place on the fediverse
# (ActivityPub): a news service, a group a forum keeps, the people of a
# community. The app makes the actors (HailingFrequencies::Actor) and says what
# they post; the engine answers WebFinger and the actor documents, keeps the
# followers, signs and delivers the activities with retries, and takes what
# other servers send to the actors' inboxes: follows, likes and boosts of their
# posts are counted, the posts that reach an actor (a reply, a mention, a
# message, a post to a group) are kept as HailingFrequencies::Inbound and
# handed to the app.
#
#   HailingFrequencies.configure do |config|
#     config.domains = { "example.org" => "https://example.org" }
#     config.on_inbound = ->(inbound) { Comments.from_fediverse(inbound) }
#   end
#
#   news = HailingFrequencies::Actor.find_or_create_by!(domain: "example.org", handle: "news") do |actor|
#     actor.actor_type = "Service"
#     actor.name = "Example news"
#   end
#   HailingFrequencies.publish(news, key: "post-42", content: "<p>Hello, fediverse!</p>", url: "https://example.org/42")
#
# The routes: mount HailingFrequencies::Engine at Configuration#mount_path and
# draw the well-known ones with ::draw_well_known.
module HailingFrequencies
  class << self
    # Returns the process-wide HailingFrequencies::Configuration.
    def config = @config ||= Configuration.new

    # Yields the HailingFrequencies::Configuration to change it. Returns the
    # block's value.
    def configure = yield(config)

    # Puts the configuration back to its defaults (for tests).
    def reset_config! = @config = nil

    # Draws the routes that live outside the mount path into the host's
    # +mapper+: <tt>/.well-known/webfinger</tt>, <tt>/.well-known/nodeinfo</tt>
    # and the NodeInfo document. +constraints+ limits them (a host
    # constraint, when another engine answers WebFinger on another domain);
    # <tt>nodeinfo: false</tt> leaves NodeInfo to another engine.
    #
    #   Rails.application.routes.draw do
    #     HailingFrequencies.draw_well_known(self)
    #     mount HailingFrequencies::Engine => "/fedi"
    #   end
    def draw_well_known(mapper, constraints: {}, nodeinfo: true)
      mapper.scope module: "hailing_frequencies", constraints: constraints, format: false do
        mapper.get ".well-known/webfinger", to: "webfingers#show"
        next unless nodeinfo

        mapper.get ".well-known/nodeinfo", to: "nodeinfos#index"
        mapper.get "#{config.mount_path.delete_prefix('/')}/nodeinfo/2.1", to: "nodeinfos#show"
      end
    end

    # Posts an object as +actor+ (see HailingFrequencies::Publisher#publish).
    # Returns the HailingFrequencies::Item.
    def publish(actor, **options) = Publisher.new.publish(actor, **options)

    # Boosts the object at +object_uri+ as +actor+ (see
    # HailingFrequencies::Publisher#announce). Returns the HailingFrequencies::Item.
    def announce(actor, object_uri, **options) = Publisher.new.announce(actor, object_uri, **options)

    # Takes the post +item+ back (see HailingFrequencies::Publisher#retract).
    def retract(item) = Publisher.new.retract(item)

    # Tells the followers of +actor+ that its profile changed (see
    # HailingFrequencies::Publisher#update_actor).
    def update_actor(actor) = Publisher.new.update_actor(actor)

    # Follows the account +handle+ (<tt>user@domain</tt>) or actor address as
    # +actor+ (see HailingFrequencies::Follows#follow). Returns the
    # HailingFrequencies::Following.
    def follow(actor, handle) = Follows.new.follow(actor, handle)

    # Stops following the remote actor at +uri+ as +actor+ (see
    # HailingFrequencies::Follows#unfollow).
    def unfollow(actor, uri) = Follows.new.unfollow(actor, uri)

    # Removes the follower at +uri+ from +actor+'s followers and tells its
    # server (see HailingFrequencies::Follows#remove_follower).
    def remove_follower(actor, uri) = Follows.new.remove_follower(actor, uri)

    # Whether +value+ (a domain or an actor address) is blocked: by
    # Configuration#blocked_domains or a HailingFrequencies::Block of the
    # domain (or a parent domain of it) or the address.
    def blocked?(value) = Block.blocks?(value)
  end
end
