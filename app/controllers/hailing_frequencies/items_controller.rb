# frozen_string_literal: true

module HailingFrequencies
  # The posts of the actors and the activities that carry them.
  class ItemsController < ApplicationController
    # <tt>GET <mount>/items/:id</tt>: the post (a Tombstone, 410, once taken
    # back); a browser is sent to its page.
    def show
      item = find_item or return
      return render_activity(Documents.tombstone(item), status: :gone) if item.deleted_at
      return redirect_to(item.url, allow_other_host: true) if wants_html? && item.url.present?
      return redirect_to(item.object_uri, allow_other_host: true) if item.announce?

      render_activity(Documents.object(item))
    end

    # <tt>GET <mount>/items/:id/activity</tt>: its +Create+ or +Announce+.
    def activity
      item = find_item or return
      return head(:gone) if item.deleted_at

      render_activity(Documents.activity(item))
    end

    private

    def find_item
      item = Item.find_by(id: params[:id], uri: nil)
      return head(:not_found) && nil if item.nil? || !item.actor.reachable? || item.visibility == "direct" || item.visibility == "followers"

      item
    end
  end
end
