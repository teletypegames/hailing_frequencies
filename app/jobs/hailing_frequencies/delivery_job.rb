# frozen_string_literal: true

module HailingFrequencies
  # Sends one HailingFrequencies::Delivery: a signed POST to its inbox. A
  # 2xx answer marks it sent, 404 and 410 gone, anything else (or a network
  # error) is tried again after Delivery::BACKOFF.
  #
  # Each try is told as the <tt>deliver.hailing_frequencies</tt>
  # notification (ActiveSupport::Notifications) with the +delivery+ in its
  # payload, so an app can log or count them.
  class DeliveryJob < ActiveJob::Base
    queue_as :default

    # Sends the delivery with the id +delivery_id+ (once it is pending).
    def perform(delivery_id)
      delivery = Delivery.find_by(id: delivery_id, status: "pending") or return
      ActiveSupport::Notifications.instrument("deliver.hailing_frequencies", delivery: delivery) { attempt(delivery) }
    end

    private

    def attempt(delivery)
      return delivery.update!(status: "failed", last_error: "the actor is gone") if delivery.actor.deleted_at && !retiring?(delivery)

      answer = Http.post(delivery.inbox, delivery.body, signer: delivery.actor)
      return delivery.sent!(answer.status) if answer.status.between?(200, 299)
      return delivery.update!(status: "gone", last_error: "HTTP #{answer.status}", http_status: answer.status) if [ 404, 410 ].include?(answer.status)

      retry_later(delivery, "HTTP #{answer.status}", answer.status)
    rescue Http::Failed => e
      retry_later(delivery, e.message)
    end

    def retiring?(delivery) = delivery.body.include?(%("type":"Delete")) && delivery.body.include?(%("object":"#{delivery.actor.uri}"))

    def retry_later(delivery, error, http_status = nil)
      wait = delivery.failed!(error, http_status)
      self.class.set(wait: wait).perform_later(delivery.id) if wait
    end
  end
end
