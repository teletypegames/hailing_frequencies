# frozen_string_literal: true

require "spec_helper"

RSpec.describe HailingFrequencies::Signature do
  let(:key) { Fixtures::REMOTE_KEY }
  let(:body) { '{"type":"Follow"}' }
  let(:headers) do
    described_class.sign(method: "POST", url: "https://example.org/fedi/inbox", body: body, key_id: "k", private_key: key.to_pem)
                   .transform_keys(&:downcase)
  end

  it "verifies what it signed" do
    parsed = described_class.parse(headers["signature"])
    expect(described_class.verify!(method: "POST", path: "/fedi/inbox", headers: headers, body: body, parsed: parsed,
                                   public_key: key.public_key.to_pem)).to be(true)
  end

  it "refuses a changed body" do
    parsed = described_class.parse(headers["signature"])
    expect do
      described_class.verify!(method: "POST", path: "/fedi/inbox", headers: headers, body: "{}", parsed: parsed, public_key: key.public_key.to_pem)
    end.to raise_error(described_class::Invalid, /digest/)
  end

  it "refuses an old date" do
    parsed = described_class.parse(headers["signature"])
    expect do
      described_class.verify!(method: "POST", path: "/fedi/inbox", headers: headers, body: body, parsed: parsed,
                              public_key: key.public_key.to_pem, now: Time.now.utc + 3600)
    end.to raise_error(described_class::Invalid, /Date/)
  end
end
