# frozen_string_literal: true

module HailingFrequencies
  # WebFinger: how a fediverse server finds the actor of <tt>@handle@domain</tt>.
  class WebfingersController < ApplicationController
    # <tt>GET /.well-known/webfinger?resource=acct:handle@domain</tt> (or the
    # actor's address): its JRD; else Configuration#webfinger_fallback; else 404.
    def show
      actor = lookup(params[:resource].to_s)
      document = actor ? Documents.webfinger(actor) : HailingFrequencies.config.webfinger_fallback&.call(params[:resource].to_s, request.host)
      return head(:not_found) if document.nil?

      response.headers["Access-Control-Allow-Origin"] = "*"
      render json: document, content_type: "application/jrd+json"
    end

    private

    def lookup(resource)
      return Actor.at_uri(resource)&.then { |actor| actor.enabled ? actor : nil } if resource.match?(%r{\Ahttps?://}i)

      handle, domain = resource.delete_prefix("acct:").delete_prefix("@").split("@", 2)
      return nil if handle.blank? || domain.blank?

      Actor.active.find_by(handle: handle.downcase, domain: domain.downcase)
    end
  end
end
