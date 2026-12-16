# frozen_string_literal: true

require "json"

module HailingFrequencies
  # Puts activities on their way: one HailingFrequencies::Delivery for each
  # inbox (blocked domains left out), each sent by
  # HailingFrequencies::DeliveryJob.
  class Deliverer
    # Queues +activity+ (a Hash) of +actor+ for each of +inboxes+ (URLs, each
    # once). Returns the deliveries.
    def deliver(actor, activity, inboxes)
      body = JSON.generate(activity)
      named = activity.to_h.transform_keys(&:to_s)
      inboxes.compact.uniq.reject { |inbox| inbox.blank? || HailingFrequencies.blocked?(inbox) || local?(inbox) }.map do |inbox|
        Delivery.create!(actor: actor, inbox: inbox, body: body, activity_type: named["type"].to_s[0, 64].presence,
                         activity_uri: named["id"].to_s[0, 512].presence).tap { |delivery| DeliveryJob.perform_later(delivery.id) }
      end
    end

    # Queues +activity+ of +actor+ for its followers and the actors at
    # +uris+ (addresses; their inboxes are looked up).
    def fan_out(actor, activity, uris: [])
      deliver(actor, activity, actor.follower_inboxes + inboxes_of(uris, actor))
    end

    # The inboxes of the remote actors at +uris+; the ones that cannot be
    # read are left out.
    def inboxes_of(uris, signer)
      lookup = RemoteActors.new(signer: signer)
      uris.compact.uniq.reject { |uri| uri == PUBLIC || local?(uri) }.filter_map do |uri|
        lookup.find(uri).delivery_inbox
      rescue Http::Failed => e
        Rails.logger.info("[hailing_frequencies] no inbox for #{uri}: #{e.message}")
        nil
      end
    end

    private

    def local?(url) = !HailingFrequencies.config.local_domain(url).nil?
  end
end
