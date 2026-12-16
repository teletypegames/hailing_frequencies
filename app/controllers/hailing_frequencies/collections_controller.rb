# frozen_string_literal: true

module HailingFrequencies
  # The followers and following collections of an actor: their sizes only.
  class CollectionsController < ApplicationController
    # <tt>GET <mount>/actors/:id/followers</tt>.
    def followers
      actor = find_actor or return
      render_activity(Documents.collection(actor.followers_url, actor.followers.count))
    end

    # <tt>GET <mount>/actors/:id/following</tt>.
    def following
      actor = find_actor or return
      render_activity(Documents.collection(actor.following_url, actor.followings.where(state: "accepted").count))
    end
  end
end
