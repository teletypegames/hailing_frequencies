# frozen_string_literal: true

require "spec_helper"

RSpec.describe HailingFrequencies::Http do
  let(:client) do
    described_class::Client.new(user_agent: "Other/1.0", timeout: 3, allow_private_hosts: false,
                                private_address: ->(address) { address.start_with?("203.0.113.") })
  end

  before { allow(Resolv).to receive(:getaddresses).and_return([ "198.51.100.7" ]) }

  it "makes a request with the settings of the client it is given" do
    stub = stub_request(:get, "https://social.example/users/a").with(headers: { "User-Agent" => "Other/1.0" })
                                                              .to_return(status: 200, body: { id: "a" }.to_json)

    expect(described_class.get_json("https://social.example/users/a", client: client)).to eq("id" => "a")
    expect(stub).to have_been_requested
  end

  it "asks the client which addresses are private" do
    allow(Resolv).to receive(:getaddresses).and_return([ "203.0.113.9" ])

    expect { described_class.get_json("https://social.example/users/a", client: client) }
      .to raise_error(described_class::Failed, /not a public address/)
  end

  it "takes the configuration's settings when no client is given" do
    client = described_class::Client.default

    expect(client.user_agent).to eq(HailingFrequencies.config.user_agent)
    expect(client.private_address.call("10.1.2.3")).to be(true)
  end
end
