# frozen_string_literal: true

module HailingFrequencies
  # A like or a boost of a post of this server (table +hf_reactions+): its
  # +kind+ (+like+, +announce+), who (+actor_uri+) and the activity's address.
  class Reaction < ApplicationRecord
    # The kinds of reaction.
    KINDS = %w[like announce].freeze

    belongs_to :item

    validates :kind, inclusion: { in: KINDS }
    validates :actor_uri, presence: true
  end
end
