# frozen_string_literal: true

module HailingFrequencies
  # The following collection of an actor: its size only.
  class FollowingsController < ApplicationController
    resource_description do
      resource_id "hf_followings"
      short "Fediverse collections"
    end

    api :GET, HailingFrequencies.config.path("/actors/:id/following"), "How many an actor follows"
    desc "Public: the size of the collection the actor document names; its members are not listed."
    param :id, :number, required: true, desc: "Actor id"
    returns code: 200, desc: "OrderedCollection (application/activity+json)" do
      property :id, String, desc: "Its address"
      property :type, String, desc: "OrderedCollection"
      property :totalItems, Integer, desc: "How many accounts it follows (accepted)"
    end
    error code: 404, desc: "No live, enabled actor of this engine with this id"
    # <tt>GET <mount>/actors/:id/following</tt>.
    def show
      actor = find_actor or return
      render_activity(Documents.collection(actor.following_url, actor.followings.where(state: "accepted").count))
    end
  end
end
