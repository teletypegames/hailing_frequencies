# frozen_string_literal: true

require "spec_helper"

RSpec.describe "Actors and posts at an address of the app's own", type: :request do
  let(:address) { "https://example.org/ap/actors/7" }
  let!(:game) { HailingFrequencies::Actor.create!(handle: "game", domain: "example.org", uri: address) }
  let!(:post_item) { HailingFrequencies.publish(game, key: "release:1", content: "<p>1.0</p>", deliver: false).tap { |item| item.update!(uri: "https://example.org/ap/notes/3") } }

  it "uses the own address for the actor, its key, its inbox and its posts" do
    expect(game.uri).to eq(address)
    expect(game.key_id).to eq("#{address}#main-key")
    expect(game.inbox_url).to eq("#{address}/inbox")
    expect(game.own_address?).to be(true)
    expect(post_item.uri).to eq("https://example.org/ap/notes/3")
    expect(post_item.activity_uri).to eq("https://example.org/ap/notes/3/activity")
    expect(post_item.delivered).to be(false)
  end

  it "finds them by the own address" do
    expect(HailingFrequencies::Actor.at_uri("#{address}#main-key")).to eq(game)
    expect(HailingFrequencies::Item.at_uri("https://example.org/ap/notes/3")).to eq(post_item)
    expect(HailingFrequencies::Item.at_uri("https://example.org/ap/notes/3/activity")).to eq(post_item)
  end

  it "leaves them out of the engine's own paths" do
    expect(HailingFrequencies::Actor.at_uri("https://example.org/fedi/actors/#{game.id}")).to be_nil
    expect(HailingFrequencies::Item.at_uri("https://example.org/fedi/items/#{post_item.id}")).to be_nil

    get "/fedi/actors/#{game.id}"
    expect(response).to have_http_status(:not_found)
    get "/fedi/actors/#{game.id}/outbox"
    expect(response).to have_http_status(:not_found)
    get "/fedi/items/#{post_item.id}"
    expect(response).to have_http_status(:not_found)
  end

  it "lets the app answer WebFinger for them" do
    HailingFrequencies.config.webfinger_fallback = ->(resource, _host) { { "subject" => resource, "app" => true } }
    get "/.well-known/webfinger", params: { resource: "acct:game@example.org" }
    expect(json).to eq("subject" => "acct:game@example.org", "app" => true)
    get "/.well-known/webfinger", params: { resource: address }
    expect(json["app"]).to be(true)
  end

  it "takes a follow and a like sent to them" do
    stub_remote
    stub_request(:post, "https://remote.test/inbox").to_return(status: 202)

    signed_post("/fedi/inbox", { "id" => "#{Fixtures::REMOTE}#follow", "type" => "Follow", "actor" => Fixtures::REMOTE, "object" => address })
    expect(response).to have_http_status(:accepted)
    expect(game.followers.pluck(:uri)).to eq([ Fixtures::REMOTE ])

    signed_post("/fedi/inbox", { "id" => "#{Fixtures::REMOTE}#like", "type" => "Like", "actor" => Fixtures::REMOTE,
                                 "object" => "https://example.org/ap/notes/3" })
    expect(post_item.reload.likes_count).to eq(1)
  end
end

RSpec.describe HailingFrequencies::DeliveryJob do
  include Fixtures

  let(:news) { actor("news") }

  it "names the activity, keeps the answer's status and tells each try" do
    stub_request(:post, "https://remote.test/inbox").to_return(status: 500)
    delivery = HailingFrequencies::Deliverer.new.deliver(news, { "id" => "https://example.org/x", "type" => "Create" }, [ "https://remote.test/inbox" ]).first
    told = []
    callback = ->(*, payload) { told << payload[:delivery].id }

    ActiveSupport::Notifications.subscribed(callback, "deliver.hailing_frequencies") { described_class.perform_now(delivery.id) }

    expect(told).to eq([ delivery.id ])
    expect(delivery.reload).to have_attributes(activity_type: "Create", activity_uri: "https://example.org/x", http_status: 500, status: "pending")
  end
end

RSpec.describe HailingFrequencies::Inbound do
  include Fixtures

  it "keeps a post of a followed account with the app's key and data" do
    inbound = described_class.create!(actor: actor("catalog"), kind: "feed", object_uri: "https://remote.test/notes/1",
                                      author_uri: Fixtures::REMOTE, key: "ariadne", data: { "version" => "1.0" })
    expect(inbound.reload.data).to eq("version" => "1.0")
  end
end
