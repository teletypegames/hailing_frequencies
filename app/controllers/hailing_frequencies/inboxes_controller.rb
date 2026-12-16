# frozen_string_literal: true

module HailingFrequencies
  # The inboxes: an actor's and the shared one. See
  # HailingFrequencies::InboxProcessor.
  class InboxesController < ApplicationController
    # The largest body taken.
    MAX_BODY = 256 * 1024

    # <tt>POST <mount>/actors/:id/inbox</tt>, <tt>POST <mount>/inbox</tt>: 202
    # when taken, else the status of InboxProcessor#receive.
    def create
      return head(:not_found) if params[:id] && !Actor.active.served_here.exists?(id: params[:id])
      return head(:payload_too_large) if request.content_length.to_i > MAX_BODY

      body = request.raw_post.to_s
      headers = %w[signature date digest host content-type].to_h { |name| [ name, request.headers[name].presence ] }.compact
      result = InboxProcessor.new.receive(body: body, headers: headers, method: request.method, path: request.original_fullpath)
      head result.status
    end
  end
end
