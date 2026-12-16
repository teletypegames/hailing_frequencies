# frozen_string_literal: true

require "spec_helper"

RSpec.describe "Inbox", type: :request do
  let!(:news) { actor("news") }
  let(:remote) { Fixtures::REMOTE }

  before { stub_remote }

  def follow_activity = { "id" => "#{remote}#f1", "type" => "Follow", "actor" => remote, "object" => news.uri }

  it "accepts a follow and keeps the follower" do
    followed = []
    HailingFrequencies.config.on_follow = ->(follower) { followed << follower.uri }
    signed_post("/fedi/actors/#{news.id}/inbox", follow_activity)
    expect(response).to have_http_status(:accepted)
    expect(news.followers.pluck(:uri, :shared_inbox)).to eq([ [ remote, "https://remote.test/inbox" ] ])
    delivery = HailingFrequencies::Delivery.last
    expect(JSON.parse(delivery.body)).to include("type" => "Accept", "actor" => news.uri)
    expect(delivery.inbox).to eq("#{remote}/inbox")
    expect(followed).to eq([ remote ])
  end

  it "rejects a follow of an actor that is off" do
    news.update!(enabled: false)
    signed_post("/fedi/inbox", follow_activity)
    expect(news.followers).to be_empty
  end

  it "forgets a follower on undo" do
    signed_post("/fedi/inbox", follow_activity)
    signed_post("/fedi/inbox", { "id" => "#{remote}#u", "type" => "Undo", "actor" => remote, "object" => follow_activity })
    expect(news.followers.count).to eq(0)
  end

  it "refuses a wrong signature" do
    other = OpenSSL::PKey::RSA.generate(2048)
    signed_post("/fedi/inbox", follow_activity, key: other)
    expect(response).to have_http_status(:unauthorized)
  end

  it "refuses a blocked domain" do
    HailingFrequencies::Block.create!(scope: "domain", value: "remote.test")
    signed_post("/fedi/inbox", follow_activity)
    expect(response).to have_http_status(:forbidden)
  end

  it "counts likes and boosts of a post, and their undo" do
    item = HailingFrequencies.publish(news, key: "x", content: "<p>x</p>")
    like = { "id" => "#{remote}#l", "type" => "Like", "actor" => remote, "object" => item.uri }
    signed_post("/fedi/inbox", like)
    signed_post("/fedi/inbox", { "id" => "#{remote}#b", "type" => "Announce", "actor" => remote, "object" => item.uri })
    expect(item.reload.slice(:likes_count, :announces_count)).to eq("likes_count" => 1, "announces_count" => 1)
    signed_post("/fedi/inbox", { "id" => "#{remote}#ul", "type" => "Undo", "actor" => remote, "object" => like })
    expect(item.reload.likes_count).to eq(0)
  end

  def note(id, **fields)
    { "id" => "#{remote}/statuses/#{id}", "type" => "Note", "attributedTo" => remote, "content" => "<p>Hello <b>there</b></p>",
      "published" => "2026-12-16T10:00:00Z", "to" => [ HailingFrequencies::PUBLIC ], "cc" => [] }.merge(fields)
  end

  def create(object) = { "id" => "#{object['id']}/activity", "type" => "Create", "actor" => remote, "object" => object }

  it "keeps a reply and hands it to the app" do
    received = []
    HailingFrequencies.config.on_inbound = ->(inbound) { received << inbound }
    item = HailingFrequencies.publish(news, key: "x", content: "<p>x</p>")
    perform_enqueued_jobs(only: HailingFrequencies::InboundJob) do
      signed_post("/fedi/inbox", create(note(1, "inReplyTo" => item.uri)))
    end
    inbound = received.first
    expect(inbound).to have_attributes(kind: "reply", item: item, text: "Hello there", author_handle: "ada@remote.test", visibility: "public")
    expect(item.reload.replies_count).to eq(1)
  end

  it "keeps a mention and a direct message" do
    person = actor("tasi", domain: "bbs.example.org", type: "Person")
    tag = [ { "type" => "Mention", "href" => person.uri } ]
    signed_post("/fedi/inbox", create(note(2, "tag" => tag)))
    signed_post("/fedi/inbox", create(note(3, "to" => [ person.uri ], "tag" => tag)))
    expect(person.inbounds.order(:id).pluck(:kind, :visibility)).to eq([ %w[mention public], %w[direct direct] ])
  end

  it "keeps a post to a group and its thread" do
    group = actor("forum", domain: "bbs.example.org", type: "Group")
    signed_post("/fedi/inbox", create(note(4, "to" => [ group.uri ])))
    signed_post("/fedi/inbox", create(note(5, "inReplyTo" => "#{remote}/statuses/4")))
    expect(group.inbounds.pluck(:kind)).to eq(%w[group group])
  end

  it "takes no more than the limit from one author" do
    HailingFrequencies.config.posts_per_author_per_hour = 2
    person = actor("tasi", domain: "bbs.example.org", type: "Person")
    3.times { |index| signed_post("/fedi/inbox", create(note(10 + index, "to" => [ person.uri ]))) }
    expect(person.inbounds.count).to eq(2)
  end

  it "marks a deleted post and tells the app" do
    deleted = []
    HailingFrequencies.config.on_delete = ->(inbound) { deleted << inbound.object_uri }
    person = actor("tasi", domain: "bbs.example.org", type: "Person")
    signed_post("/fedi/inbox", create(note(20, "to" => [ person.uri ])))
    perform_enqueued_jobs(only: HailingFrequencies::InboundJob) do
      signed_post("/fedi/inbox", { "id" => "#{remote}#d", "type" => "Delete", "actor" => remote, "object" => "#{remote}/statuses/20" })
    end
    expect(person.inbounds.first.deleted_at).to be_present
    expect(deleted).to eq([ "#{remote}/statuses/20" ])
  end

  it "marks an accepted follow" do
    stub_request(:get, "https://remote.test/.well-known/webfinger?resource=acct:ada@remote.test")
      .to_return(status: 200, body: JSON.generate("links" => [ { "rel" => "self", "type" => "application/activity+json", "href" => remote } ]))
    person = actor("tasi", domain: "bbs.example.org", type: "Person")
    following = HailingFrequencies.follow(person, "@ada@remote.test")
    expect(following.state).to eq("pending")
    signed_post("/fedi/inbox", { "id" => "#{remote}#a", "type" => "Accept", "actor" => remote,
                                 "object" => { "id" => following.activity_uri, "type" => "Follow" } })
    expect(following.reload.state).to eq("accepted")
  end
end
