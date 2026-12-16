# frozen_string_literal: true

require "spec_helper"

RSpec.describe HailingFrequencies::Publisher do
  let(:news) { actor("news") }

  before do
    news.followers.create!(uri: "https://a.test/u/1", inbox: "https://a.test/u/1/inbox", shared_inbox: "https://a.test/inbox", domain: "a.test")
    news.followers.create!(uri: "https://a.test/u/2", inbox: "https://a.test/u/2/inbox", shared_inbox: "https://a.test/inbox", domain: "a.test")
    news.followers.create!(uri: "https://b.test/u/3", inbox: "https://b.test/u/3/inbox", domain: "b.test")
  end

  it "delivers a post once to each shared inbox, and only once for a key" do
    item = HailingFrequencies.publish(news, key: "k", content: "<p>Hi</p>", url: "https://example.org/k")
    again = HailingFrequencies.publish(news, key: "k", content: "<p>Other</p>")
    expect(again).to eq(item)
    expect(HailingFrequencies::Delivery.pluck(:inbox)).to contain_exactly("https://a.test/inbox", "https://b.test/u/3/inbox")
    activity = JSON.parse(HailingFrequencies::Delivery.first.body)
    expect(activity).to include("type" => "Create", "to" => [ HailingFrequencies::PUBLIC ])
    expect(activity["object"]).to include("content" => "<p>Hi</p>", "url" => "https://example.org/k")
    expect(enqueued_jobs.count { |job| job["job_class"] == "HailingFrequencies::DeliveryJob" }).to eq(2)
  end

  it "keeps a post without delivering it" do
    HailingFrequencies.publish(news, key: "quiet", content: "<p>Hi</p>", deliver: false)
    expect(HailingFrequencies::Delivery.count).to eq(0)
  end

  it "delivers a direct post to the mentioned only" do
    stub_remote
    item = HailingFrequencies.publish(news, key: "dm", content: "<p>psst</p>", visibility: "direct", mentions: [ Fixtures::REMOTE ])
    expect(HailingFrequencies::Delivery.pluck(:inbox)).to eq([ "https://remote.test/inbox" ])
    expect(item.audience).to eq([ [ Fixtures::REMOTE ], [] ])
    expect(item.tags.first).to include("type" => "Mention", "name" => "@ada@remote.test")
  end

  it "boosts and takes a boost back" do
    item = HailingFrequencies.announce(news, "https://c.test/notes/1")
    expect(JSON.parse(HailingFrequencies::Delivery.last.body)).to include("type" => "Announce", "object" => "https://c.test/notes/1")
    HailingFrequencies.retract(item)
    expect(JSON.parse(HailingFrequencies::Delivery.last.body)).to include("type" => "Undo")
  end

  it "takes an actor off" do
    news.retire
    expect(JSON.parse(HailingFrequencies::Delivery.last.body)).to include("type" => "Delete", "object" => news.uri)
    expect(news.reload.reachable?).to be(false)
  end
end
