# frozen_string_literal: true

module HailingFrequencies
  # The +Create+ or +Announce+ that brought a post.
  class ActivitiesController < ApplicationController
    resource_description do
      resource_id "hf_activities"
      short "Fediverse activities"
    end

    api :GET, HailingFrequencies.config.path("/items/:id/activity"), "The Create or Announce of a post"
    desc "Public: the activity that brought a post, by its address."
    param :id, :number, required: true, desc: "Post id"
    returns code: 200, desc: "The activity (application/activity+json)" do
      property :id, String, desc: "Its address"
      property :type, String, desc: "Create, or Announce for a boost"
      property :actor, String, desc: "The actor"
      property :published, String, desc: "When (ISO 8601)"
      property :to, Array, desc: "Its audience"
      property :cc, Array, desc: "Its other audience"
      property :object, String, desc: "The post (Create: the object as GET /items/:id gives it; Announce: the boosted post's address)"
    end
    error code: 404, desc: "No such post, its actor is off, it is not public, or it lives at the app's own address"
    error code: 410, desc: "It was taken back"
    # <tt>GET <mount>/items/:id/activity</tt>: its +Create+ or +Announce+.
    def show
      item = find_item or return
      return head(:gone) if item.deleted_at

      render_activity(Documents.activity(item))
    end
  end
end
