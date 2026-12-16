# frozen_string_literal: true

module HailingFrequencies
  # The outbox of an actor: its public posts, newest first, in pages.
  class OutboxesController < ApplicationController
    # How many activities a page holds.
    PAGE_SIZE = 20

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
