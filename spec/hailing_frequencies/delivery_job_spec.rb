# frozen_string_literal: true

require "spec_helper"

RSpec.describe HailingFrequencies::DeliveryJob do
  let(:news) { actor("news") }
  let(:delivery) { HailingFrequencies::Delivery.create!(actor: news, inbox: "https://a.test/inbox", body: "{}") }

  it "sends a signed request" do
    stub_request(:post, "https://a.test/inbox").with { |request| request.headers["Signature"].include?(news.key_id) }.to_return(status: 202)
    described_class.perform_now(delivery.id)
    expect(delivery.reload.status).to eq("sent")
  end

  it "tries again later after a failure" do
    stub_request(:post, "https://a.test/inbox").to_return(status: 503)
    described_class.perform_now(delivery.id)
    expect(delivery.reload).to have_attributes(status: "pending", attempts: 1, last_error: "HTTP 503")
    expect(enqueued_jobs.last["scheduled_at"]).to be_present
  end

  it "gives up on a gone inbox" do
    stub_request(:post, "https://a.test/inbox").to_return(status: 410)
    described_class.perform_now(delivery.id)
    expect(delivery.reload.status).to eq("gone")
  end

  it "fails after the last try" do
    stub_request(:post, "https://a.test/inbox").to_return(status: 500)
    delivery.update!(attempts: HailingFrequencies::Delivery::BACKOFF.size)
    described_class.perform_now(delivery.id)
    expect(delivery.reload.status).to eq("failed")
  end

  it "never reaches a private address" do
    allow(Resolv).to receive(:getaddresses).and_return([ "10.0.0.5" ])
    described_class.perform_now(delivery.id)
    expect(delivery.reload.last_error).to include("not a public address")
  end
end

RSpec.describe HailingFrequencies::PruneJob do
  it "forgets old deliveries that are done" do
    news = actor("news")
    old = HailingFrequencies::Delivery.create!(actor: news, inbox: "https://a.test/inbox", body: "{}", status: "sent", updated_at: 20.days.ago)
    waiting = HailingFrequencies::Delivery.create!(actor: news, inbox: "https://a.test/inbox", body: "{}", updated_at: 20.days.ago)
    fresh = HailingFrequencies::Delivery.create!(actor: news, inbox: "https://a.test/inbox", body: "{}", status: "gone")
    expect(described_class.perform_now).to eq(1)
    expect(HailingFrequencies::Delivery.pluck(:id)).to contain_exactly(waiting.id, fresh.id)
    expect(old).to be_present
  end
end
