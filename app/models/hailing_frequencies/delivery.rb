# frozen_string_literal: true

module HailingFrequencies
  # One activity on its way to one inbox (table +hf_deliveries+), sent by
  # HailingFrequencies::DeliveryJob: +pending+ until sent, tried again after
  # each failure with BACKOFF, then +failed+; +gone+ when the inbox answered
  # 404 or 410.
  class Delivery < ApplicationRecord
    # Seconds before each next try.
    BACKOFF = [ 60, 300, 1800, 7200, 21_600, 86_400 ].freeze

    # The states of a delivery.
    STATUSES = %w[pending sent failed gone].freeze

    belongs_to :actor

    validates :inbox, :body, presence: true
    validates :status, inclusion: { in: STATUSES }

    # Marks it sent.
    def sent! = update!(status: "sent", sent_at: Time.current, last_error: nil)

    # Notes the failure +error+ and returns the seconds to wait before the
    # next try, or +nil+ when there is none left (it is +failed+ then).
    def failed!(error)
      wait = BACKOFF[attempts]
      update!(attempts: attempts + 1, last_error: error.to_s[0, 500], status: wait ? "pending" : "failed",
              next_attempt_at: wait && Time.current + wait)
      wait
    end
  end
end
