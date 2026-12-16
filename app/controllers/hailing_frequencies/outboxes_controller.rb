# frozen_string_literal: true

module HailingFrequencies
  # The outbox of an actor: its public posts, newest first, in pages.
  class OutboxesController < ApplicationController
    resource_description do
      resource_id "hf_outboxes"
      short "Fediverse outboxes"
    end

    # How many activities a page holds.
    PAGE_SIZE = 20

    api :GET, HailingFrequencies.config.path("/actors/:id/outbox"), "The posts of an actor"
    desc "Public: the public posts of an actor, newest first, #{PAGE_SIZE} a page."
    param :id, :number, required: true, desc: "Actor id"
    param :page, :number, required: false, desc: "Page from 1; without it the collection"
    returns code: 200, desc: "OrderedCollection, or with page an OrderedCollectionPage (application/activity+json)" do
      property :id, String, desc: "Its address"
      property :type, String, desc: "OrderedCollection or OrderedCollectionPage"
      property :totalItems, Integer, desc: "How many posts (the collection)"
      property :first, String, desc: "The first page (the collection)"
      property :partOf, String, desc: "The collection (a page)"
      property :orderedItems, Array, desc: "Create and Announce activities, newest first (a page)"
      property :next, String, desc: "The next page, when there is one (a page)"
    end
    error code: 404, desc: "No live, enabled actor of this engine with this id"
    # <tt>GET <mount>/actors/:id/outbox</tt>: the collection; with
    # <tt>?page=N</tt> its N-th page.
    def show
      actor = find_actor or return
      items = actor.items.listed.order(published_at: :desc, id: :desc)
      return render_activity(Documents.collection(actor.outbox_url, items.count, first: "#{actor.outbox_url}?page=1")) if params[:page].blank?

      page = [ params[:page].to_i, 1 ].max
      slice = items.offset((page - 1) * PAGE_SIZE).limit(PAGE_SIZE + 1).to_a
      next_page = "#{actor.outbox_url}?page=#{page + 1}" if slice.size > PAGE_SIZE
      activities = slice.first(PAGE_SIZE).map { |item| Documents.activity(item).except("@context") }
      render_activity(Documents.page("#{actor.outbox_url}?page=#{page}", actor.outbox_url, activities, next_page: next_page))
    end
  end
end
