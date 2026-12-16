# frozen_string_literal: true

module HailingFrequencies
  # The documents of the actors.
  class ActorsController < ApplicationController
    # <tt>GET <mount>/actors/:id</tt>: the actor's document; a browser is
    # sent to its page.
    def show
      actor = find_actor or return
      return redirect_to(actor.url, allow_other_host: true) if wants_html? && actor.url.present?

      render_activity(Documents.actor(actor))
    end
  end
end
