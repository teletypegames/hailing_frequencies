# frozen_string_literal: true

module HailingFrequencies
  # A post of another server that reached an actor of this one (table
  # +hf_inbounds+), kept once for each actor it reached:
  #
  # [kind]        +reply+ (to a post of the actor, +item+ then), +group+ (a
  #               post to a group actor), +direct+ (a message to the actor
  #               only), +mention+, or +feed+ (a post of an account the
  #               actor follows, kept by the app itself)
  # [object_uri]  the post's address; +url+ its page
  # [author_*]    who wrote it: address, <tt>user@domain</tt>, name, page, icon
  # [content]     its HTML made safe (Content.safe); +text+ the plain text
  # [visibility]  +public+, +unlisted+, +followers+ or +direct+
  # [key]         the app's own name for the post, to find it by (optional)
  # [data]        what the app read from the post besides the fields above
  #
  # Its author deleting it sets +deleted_at+; the app hides it with +hidden_at+.
  class Inbound < ApplicationRecord
    # The kinds of inbound post.
    KINDS = %w[reply group direct mention feed].freeze

    belongs_to :actor
    belongs_to :item, optional: true

    validates :kind, inclusion: { in: KINDS }
    validates :object_uri, presence: true, uniqueness: { scope: :actor_id }
    validates :author_uri, presence: true

    scope :visible, -> { where(deleted_at: nil, hidden_at: nil) }

    # The attributes an admin screen may filter and sort by (Ransack).
    def self.ransackable_attributes(_auth = nil) = %w[id kind author_handle author_uri visibility published_at created_at]

    # The associations an admin screen may filter by (Ransack): none.
    def self.ransackable_associations(_auth = nil) = []

    # The name to show for the author: the handle, else the address.
    def author = author_handle.presence || author_uri
  end
end
