# frozen_string_literal: true

module HailingFrequencies
  # Hands a HailingFrequencies::Inbound to the app: +inbound+ to
  # Configuration#on_inbound when it came, +delete+ to Configuration#on_delete
  # when its author deleted it.
  class InboundJob < ActiveJob::Base
    queue_as :default

    # Calls the hook of +event+ (+inbound+ or +delete+) with the Inbound of
    # the id +inbound_id+.
    def perform(event, inbound_id)
      inbound = Inbound.find_by(id: inbound_id) or return
      hook = event == "delete" ? HailingFrequencies.config.on_delete : HailingFrequencies.config.on_inbound
      hook&.call(inbound)
    end
  end
end
