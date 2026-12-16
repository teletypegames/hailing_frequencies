# frozen_string_literal: true

module HailingFrequencies
  # Forgets the deliveries that are done (+sent+, +failed+, +gone+) and
  # older than KEEP. Run it daily (a recurring job of the host).
  class PruneJob < ActiveJob::Base
    queue_as :default

    # How long a done delivery is kept.
    KEEP = 14 * 86_400

    # Deletes the done deliveries older than KEEP. Returns how many.
    def perform = Delivery.where(status: %w[sent failed gone]).where(updated_at: ...(Time.current - KEEP)).delete_all
  end
end
