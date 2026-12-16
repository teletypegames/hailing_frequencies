# frozen_string_literal: true

module HailingFrequencies
  # A remote account that follows an actor of this server (table
  # +hf_followers+): its address (+uri+), its +inbox+ and +shared_inbox+, its
  # +domain+.
  class Follower < ApplicationRecord
    belongs_to :actor

    validates :uri, :inbox, :domain, presence: true
    validates :uri, uniqueness: { scope: :actor_id }
  end
end
