# frozen_string_literal: true

module HailingFrequencies
  # An actor of another server, as its document said when it was last
  # fetched (table +hf_remote_actors+): its address, key, inboxes,
  # <tt>user@domain</tt> +handle+, +name+, page and icon. See
  # HailingFrequencies::RemoteActors.
  class RemoteActor < ApplicationRecord
    validates :uri, :key_id, :public_key, :inbox, presence: true
    validates :uri, uniqueness: true

    # The inbox to deliver to: the shared one when it has one.
    def delivery_inbox = shared_inbox.presence || inbox

    # The domain of its address.
    def domain = URI.parse(uri).host.to_s.downcase
  end
end
