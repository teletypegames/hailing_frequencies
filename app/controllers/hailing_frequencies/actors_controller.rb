# frozen_string_literal: true

module HailingFrequencies
  # The documents of the actors.
  class ActorsController < ApplicationController
    resource_description do
      resource_id "hf_actors"
      short "Fediverse actors"
    end

    api :GET, HailingFrequencies.config.path("/actors/:id"), "An actor"
    desc "Public: fediverse servers read the profile and the key of an actor before they follow it or check its signature."
    param :id, :number, required: true, desc: "Actor id"
    returns code: 200, desc: "The actor (application/activity+json)" do
      property :id, String, desc: "Its address"
      property :type, String, desc: "Service, Application, Group, Person or Organization"
      property :preferredUsername, String, desc: "The handle"
      property :name, String, desc: "Its name"
      property :summary, String, desc: "About it, as HTML"
      property :url, String, desc: "Its page in the app"
      property :inbox, String, desc: "Its inbox"
      property :outbox, String, desc: "Its posts"
      property :followers, String, desc: "Its followers collection"
      property :following, String, desc: "Its following collection"
      property :endpoints, Hash, desc: "sharedInbox: the shared inbox"
      property :discoverable, :boolean, desc: "Whether directories may list it"
      property :published, String, desc: "When it was made (ISO 8601)"
      property :publicKey, Hash, desc: "id (<address>#main-key), owner, publicKeyPem: the key its signatures are checked with"
    end
    returns code: 302, desc: "A browser asking for HTML goes to its page"
    error code: 404, desc: "No live, enabled actor of this engine with this id"
    # <tt>GET <mount>/actors/:id</tt>: the actor's document; a browser is
    # sent to its page.
    def show
      actor = find_actor or return
      return redirect_to(actor.url, allow_other_host: true) if wants_html? && actor.url.present?

      render_activity(Documents.actor(actor))
    end
  end
end
