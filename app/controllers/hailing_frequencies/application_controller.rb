# frozen_string_literal: true

module HailingFrequencies
  # The base of the engine's controllers: ActivityPub JSON, no session, no
  # CSRF token.
  class ApplicationController < ActionController::API
    private

    # Renders +document+ as ActivityPub JSON.
    def render_activity(document, status: :ok)
      response.headers["Access-Control-Allow-Origin"] = "*"
      render json: document, status: status, content_type: CONTENT_TYPE
    end

    # Whether the request asks for a web page rather than a document.
    def wants_html? = request.headers["Accept"].to_s.include?("text/html")

    # The live, enabled actor of the +id+ parameter; renders 404 (and returns
    # +nil+) for none.
    def find_actor
      actor = Actor.active.served_here.find_by(id: params[:id]) or return head(:not_found) && nil
      actor
    end

    # The public or unlisted post of the +id+ parameter whose actor is
    # reachable and that the engine serves (no address of its own); renders 404
    # (and returns +nil+) for none.
    def find_item
      item = Item.find_by(id: params[:id], uri: nil)
      return head(:not_found) && nil if item.nil? || !item.actor.reachable? || item.visibility == "direct" || item.visibility == "followers"

      item
    end
  end
end
