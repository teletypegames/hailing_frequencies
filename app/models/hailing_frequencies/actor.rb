# frozen_string_literal: true

require "openssl"

module HailingFrequencies
  # An actor of this server (table +hf_actors+): <tt>@handle@domain</tt>, of
  # an ActivityStreams +actor_type+ (+Service+, +Application+, +Group+,
  # +Person+, +Organization+), with an RSA key pair (the private key sealed
  # by Configuration#key_sealer), its followers, the accounts it follows,
  # its posts and what reached it. The app ties it to its own record with
  # +owner_ref+ (any unique String, e.g. <tt>account:12</tt>).
  #
  # An actor whose +uri+ is set has an address the app chose (one it had
  # before it moved here, or one under its own routes): the app serves its
  # documents and its WebFinger there, and the engine's own paths answer 404
  # for it; everything else (followers, posts, deliveries, the inbox) works
  # as for any other actor.
  #
  # An actor that is not +enabled+ answers 404 and refuses new followers;
  # #retire takes it off for good (+deleted_at+) and tells its followers.
  class Actor < ApplicationRecord
    # The ActivityStreams types of an actor.
    TYPES = %w[Service Application Group Person Organization].freeze

    # What a handle may be: lowercase letters, digits, <tt>_ . -</tt>.
    HANDLE = /\A[a-z0-9_][a-z0-9_.-]{0,62}\z/

    # The size of the RSA keys.
    KEY_BITS = 2048

    has_many :followers, dependent: :delete_all
    has_many :followings, dependent: :delete_all
    has_many :items, dependent: :destroy
    has_many :inbounds, dependent: :destroy
    has_many :deliveries, dependent: :delete_all

    validates :domain, presence: true
    validates :handle, format: { with: HANDLE }, uniqueness: { scope: :domain }
    validates :actor_type, inclusion: { in: TYPES }
    validates :owner_ref, uniqueness: true, allow_nil: true
    validates :uri, uniqueness: true, allow_nil: true
    validate :domain_is_configured

    before_validation { self.handle = handle.to_s.downcase.strip.presence; self.domain = domain.to_s.downcase.strip.presence; self[:uri] = self[:uri].presence }
    before_validation :generate_keys, on: :create

    scope :live, -> { where(deleted_at: nil) }
    scope :active, -> { live.where(enabled: true) }
    scope :served_here, -> { where(uri: nil) }

    # The attributes an admin screen may filter and sort by (Ransack).
    def self.ransackable_attributes(_auth = nil) = %w[id domain handle actor_type owner_ref enabled created_at]

    # The associations an admin screen may filter by (Ransack): none.
    def self.ransackable_associations(_auth = nil) = []

    # The actor of <tt>@handle@domain</tt> that is live, or +nil+.
    def self.at(handle, domain) = live.find_by(handle: handle.to_s.downcase, domain: domain.to_s.downcase)

    # The live actor whose address is +uri+ (its own one or the engine's),
    # or +nil+.
    def self.at_uri(uri)
      address = uri.to_s.sub(/[#?].*\z/, "")
      return nil if address.empty?

      own = live.find_by(uri: address) and return own
      domain = HailingFrequencies.config.local_domain(address) or return nil
      id = address[%r{/actors/(\d+)\z}, 1]
      id && live.served_here.find_by(id: id.to_i, domain: domain)
    end

    # The address of the actor: its own +uri+, else the one under the
    # engine's mount path.
    def uri = super.presence || path_url("/actors/#{id}")

    # Whether the app serves it at an address of its own (+uri+ is set).
    def own_address? = self[:uri].present?

    # The address of its public key.
    def key_id = "#{uri}#main-key"

    # Its inbox.
    def inbox_url = "#{uri}/inbox"

    # Its outbox.
    def outbox_url = "#{uri}/outbox"

    # The collection of its followers.
    def followers_url = "#{uri}/followers"

    # The collection of the accounts it follows.
    def following_url = "#{uri}/following"

    # The shared inbox of its domain.
    def shared_inbox_url = path_url("/inbox")

    # <tt>handle@domain</tt>.
    def acct = "#{handle}@#{domain}"

    # The PEM of its private key, or +nil+ when it does not open.
    def private_key_pem = HailingFrequencies.config.key_sealer.open(private_key)

    # Whether it is a group (FEP-1b12: it boosts what is posted to it).
    def group? = actor_type == "Group"

    # Whether it may be followed and found.
    def reachable? = enabled && deleted_at.nil?

    # The inboxes of its followers, a shared inbox once for all the followers on it.
    def follower_inboxes = followers.pluck(:shared_inbox, :inbox).map { |shared, own| shared.presence || own }.uniq

    # Takes the actor off: no longer found or followed, its followers told.
    # Returns +self+.
    def retire
      Publisher.new.retire(self)
      self
    end

    private

    def path_url(path) = HailingFrequencies.config.url(domain, path)

    def generate_keys
      return if public_key.present? && private_key.present?

      key = OpenSSL::PKey::RSA.generate(KEY_BITS)
      self.public_key = key.public_key.to_pem
      self.private_key = HailingFrequencies.config.key_sealer.seal(key.to_pem)
    end

    def domain_is_configured
      errors.add(:domain, "is not one of the configured domains") if domain && !HailingFrequencies.config.domain?(domain)
    end
  end
end
