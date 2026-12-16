# frozen_string_literal: true

module HailingFrequencies
  # The posts of the actors and the activities that carry them.
  class ItemsController < ApplicationController
    resource_description do
      resource_id "hf_items"
      short "Fediverse posts"
    end

    api :GET, HailingFrequencies.config.path("/items/:id"), "A post"
    desc "Public: fediverse servers read a public or unlisted post by its address; followers-only and direct posts are not served."
    param :id, :number, required: true, desc: "Post id"
    returns code: 200, desc: "The object (application/activity+json)" do
      property :id, String, desc: "Its address"
      property :type, String, desc: "Note, Article or another object type"
      property :attributedTo, String, desc: "The actor that posted it"
      property :name, String, desc: "Its title (an Article)"
      property :summary, String, desc: "Its summary or content warning"
      property :content, String, desc: "The post as HTML"
      property :url, String, desc: "Its page in the app"
      property :inReplyTo, String, desc: "The post it answers"
      property :published, String, desc: "When it was posted (ISO 8601)"
      property :to, Array, desc: "Its audience"
      property :cc, Array, desc: "Its other audience"
      property :attachment, Array, desc: "Images"
      property :tag, Array, desc: "Hashtags and mentions"
      property :audience, String, desc: "The group it was posted to"
    end
    returns code: 302, desc: "A browser asking for HTML goes to its page; a boost goes to the post it boosts"
    error code: 404, desc: "No such post, its actor is off, it is not public, or it lives at the app's own address"
    error code: 410, desc: "It was taken back; the body is a Tombstone"
    # <tt>GET <mount>/items/:id</tt>: the post (a Tombstone, 410, once taken
    # back); a browser is sent to its page.
    def show
      item = find_item or return
      return render_activity(Documents.tombstone(item), status: :gone) if item.deleted_at
      return redirect_to(item.url, allow_other_host: true) if wants_html? && item.url.present?
      return redirect_to(item.object_uri, allow_other_host: true) if item.announce?

      render_activity(Documents.object(item))
    end
  end
end
