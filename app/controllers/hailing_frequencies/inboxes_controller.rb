# frozen_string_literal: true

module HailingFrequencies
  # The inboxes: an actor's and the shared one. See
  # HailingFrequencies::InboxProcessor.
  class InboxesController < ApplicationController
    resource_description do
      resource_id "hf_inboxes"
      short "Fediverse inboxes"
    end

    # The largest body taken.
    MAX_BODY = 256 * 1024

    api :POST, HailingFrequencies.config.path("/inbox"), "Send an activity (shared inbox)"
    api :POST, HailingFrequencies.config.path("/actors/:id/inbox"), "Send an activity to an actor"
    desc "Public, signed: fediverse servers deliver follows, replies, mentions, likes, boosts and deletes here. " \
         "Every request carries an HTTP signature (draft-cavage) checked against the sender's key."
    param :id, :number, required: false, desc: "Actor id (the actor's own inbox)"
    returns code: 202, desc: "Taken; the body is empty"
    error code: 400, desc: "Not an activity, or not JSON"
    error code: 401, desc: "No signature, or it does not match the sender's key"
    error code: 403, desc: "The sender or its domain is blocked"
    error code: 404, desc: "No live, enabled actor of this engine with this id"
    error code: 413, desc: "The body is over 256 KiB"
    error code: 429, desc: "The sender's domain is over the inbox limit"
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
