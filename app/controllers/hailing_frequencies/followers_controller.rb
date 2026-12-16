# frozen_string_literal: true

module HailingFrequencies
  # The followers collection of an actor: its size only.
  class FollowersController < ApplicationController
    resource_description do
      resource_id "hf_followers"
      short "Fediverse collections"
    end

    api :GET, HailingFrequencies.config.path("/actors/:id/followers"), "How many follow an actor"
    desc "Public: the size of the collection the actor document names; its members are not listed."
    param :id, :number, required: true, desc: "Actor id"
    returns code: 200, desc: "OrderedCollection (application/activity+json)" do
      property :id, String, desc: "Its address"
      property :type, String, desc: "OrderedCollection"
      property :totalItems, Integer, desc: "How many follow it"
    end
    error code: 404, desc: "No live, enabled actor of this engine with this id"
    # <tt>GET <mount>/actors/:id/followers</tt>.
    def show
      actor = find_actor or return
      render_activity(Documents.collection(actor.followers_url, actor.followers.count))
    end
  end
end
