# frozen_string_literal: true

module HailingFrequencies
  # NodeInfo: what this server is.
  class NodeinfosController < ApplicationController
    resource_description do
      resource_id "hf_nodeinfos"
      short "Fediverse NodeInfo"
    end

    api :GET, "/.well-known/nodeinfo", "Where the NodeInfo document is"
    desc "Public: fediverse directories and servers ask it to learn what kind of server this is."
    returns code: 200, desc: "JSON" do
      property :links, Array, desc: "rel: the NodeInfo 2.1 schema, href: the document"
    end
    # <tt>GET /.well-known/nodeinfo</tt>: the link to the 2.1 document.
    def index
      base = HailingFrequencies.config.domain?(request.host) ? HailingFrequencies.config.base_url(request.host) : request.base_url
      href = "#{base}#{HailingFrequencies.config.mount_path}/nodeinfo/2.1"
      render json: { "links" => [ { "rel" => "http://nodeinfo.diaspora.software/ns/schema/2.1", "href" => href } ] }
    end

    api :GET, HailingFrequencies.config.path("/nodeinfo/2.1"), "The NodeInfo 2.1 document"
    desc "Public: the software, its version, the protocol and how many people and posts there are."
    returns code: 200, desc: "NodeInfo 2.1 (application/json with the 2.1 profile)" do
      property :version, String, desc: "2.1"
      property :software, Hash, desc: "name, version (HailingFrequencies::Configuration#software)"
      property :protocols, Array, desc: "activitypub"
      property :openRegistrations, :boolean, desc: "Always false"
      property :usage, Hash, desc: "users.total: the live Person actors; localPosts: the live posts"
    end
    # <tt>GET <mount>/nodeinfo/2.1</tt>: the NodeInfo 2.1 document.
    def show
      document = Documents.nodeinfo(users: Actor.active.where(actor_type: "Person").count, posts: Item.live.count)
      render json: document, content_type: 'application/json; profile="http://nodeinfo.diaspora.software/ns/schema/2.1#"'
    end
  end
end
