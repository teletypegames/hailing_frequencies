# frozen_string_literal: true

require "securerandom"

module HailingFrequencies
  # A remote account an actor of this server follows (table
  # +hf_followings+): its address (+uri+), +handle+ and +inbox+, and the
  # +state+ of the follow: +pending+ until the other server answers, then
  # +accepted+ or +rejected+. The +token+ names the +Follow+ activity;
  # +last_error+ says why the follow or reading the account failed.
  class Following < ApplicationRecord
    # The states of a follow.
    STATES = %w[pending accepted rejected].freeze

    belongs_to :actor

    validates :uri, :inbox, presence: true
    validates :uri, uniqueness: { scope: :actor_id }
    validates :state, inclusion: { in: STATES }

    before_validation(on: :create) { self.token ||= SecureRandom.hex(12) }

    # The address of its +Follow+ activity.
    def activity_uri = "#{actor.uri}#follow-#{token}"
  end
end
