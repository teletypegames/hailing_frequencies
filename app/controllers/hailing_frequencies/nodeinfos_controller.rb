# frozen_string_literal: true

module HailingFrequencies
  # NodeInfo: what this server is.
  class NodeinfosController < ApplicationController
    # <tt>GET /.well-known/nodeinfo</tt>: the link to the 2.1 document.
    def index
      base = HailingFrequencies.config.domain?(request.host) ? HailingFrequencies.config.base_url(request.host) : request.base_url
      href = "#{base}#{HailingFrequencies.config.mount_path}/nodeinfo/2.1"
      render json: { "links" => [ { "rel" => "http://nodeinfo.diaspora.software/ns/schema/2.1", "href" => href } ] }
    end

    # <tt>GET <mount>/nodeinfo/2.1</tt>: the NodeInfo 2.1 document.
    def show
      document = Documents.nodeinfo(users: Actor.active.where(actor_type: "Person").count, posts: Item.live.count)
      render json: document, content_type: 'application/json; profile="http://nodeinfo.diaspora.software/ns/schema/2.1#"'
    end
  end
end
