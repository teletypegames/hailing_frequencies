# frozen_string_literal: true

require "spec_helper"

RSpec.describe "Discovery", type: :request do
  let!(:news) { actor("news") }

  it "answers WebFinger for an actor" do
    get "/.well-known/webfinger", params: { resource: "acct:news@example.org" }
    expect(response).to have_http_status(:ok)
    expect(json["links"].first["href"]).to eq("https://example.org/fedi/actors/#{news.id}")
  end

  it "asks the fallback for an unknown handle" do
    HailingFrequencies.config.webfinger_fallback = ->(resource, _host) { resource == "acct:game@example.org" ? { "subject" => resource } : nil }
    get "/.well-known/webfinger", params: { resource: "acct:game@example.org" }
    expect(json).to eq("subject" => "acct:game@example.org")
    get "/.well-known/webfinger", params: { resource: "acct:nobody@example.org" }
    expect(response).to have_http_status(:not_found)
  end

  it "keeps a handle on its own domain" do
    get "/.well-known/webfinger", params: { resource: "acct:news@bbs.example.org" }
    expect(response).to have_http_status(:not_found)
  end

  it "serves the actor document with its key" do
    get "/fedi/actors/#{news.id}", headers: { "Accept" => "application/activity+json" }
    document = json
    expect(response.media_type).to eq("application/activity+json")
    expect(document).to include("type" => "Service", "preferredUsername" => "news", "inbox" => "https://example.org/fedi/actors/#{news.id}/inbox")
    expect(document.dig("publicKey", "publicKeyPem")).to eq(news.public_key)
    expect(news.private_key_pem).to include("PRIVATE KEY")
  end

  it "answers 404 for an actor that is off" do
    news.update!(enabled: false)
    get "/fedi/actors/#{news.id}"
    expect(response).to have_http_status(:not_found)
  end

  it "pages the outbox" do
    3.times { |index| HailingFrequencies.publish(news, key: "p#{index}", content: "<p>#{index}</p>") }
    get "/fedi/actors/#{news.id}/outbox"
    expect(json["totalItems"]).to eq(3)
    get "/fedi/actors/#{news.id}/outbox", params: { page: 1 }
    expect(json["orderedItems"].map { |activity| activity["object"]["content"] }).to eq(%w[<p>2</p> <p>1</p> <p>0</p>])
  end

  it "serves a post and a tombstone once it is taken back" do
    item = HailingFrequencies.publish(news, key: "a", content: "<p>Hello</p>", object_type: "Article", name: "Hello")
    get "/fedi/items/#{item.id}"
    expect(json).to include("type" => "Article", "name" => "Hello", "attributedTo" => news.uri)
    HailingFrequencies.retract(item)
    get "/fedi/items/#{item.id}"
    expect(response).to have_http_status(:gone)
    expect(json["type"]).to eq("Tombstone")
  end

  it "answers NodeInfo" do
    get "/.well-known/nodeinfo"
    expect(json["links"].first["href"]).to end_with("/fedi/nodeinfo/2.1")
    get "/fedi/nodeinfo/2.1"
    expect(json["protocols"]).to eq([ "activitypub" ])
  end
end
