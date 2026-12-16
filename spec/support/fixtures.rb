# frozen_string_literal: true

require "openssl"

module Fixtures
  REMOTE_KEY = OpenSSL::PKey::RSA.generate(2048)
  REMOTE = "https://remote.test/users/ada"

  def actor(handle = "news", domain: "example.org", type: "Service")
    HailingFrequencies::Actor.create!(handle: handle, domain: domain, actor_type: type, name: handle.capitalize)
  end

  def remote_document(uri = REMOTE, key: REMOTE_KEY, user: "ada")
    {
      "id" => uri, "type" => "Person", "preferredUsername" => user, "name" => user.capitalize,
      "inbox" => "#{uri}/inbox", "endpoints" => { "sharedInbox" => "https://remote.test/inbox" },
      "url" => "https://remote.test/@#{user}",
      "publicKey" => { "id" => "#{uri}#main-key", "owner" => uri, "publicKeyPem" => key.public_key.to_pem }
    }
  end

  def stub_remote(uri = REMOTE, **options)
    stub_request(:get, uri).to_return(status: 200, body: JSON.generate(remote_document(uri, **options)),
                                      headers: { "Content-Type" => "application/activity+json" })
  end

  def json = JSON.parse(response.body)

  def signed_post(path, activity, key: REMOTE_KEY, key_id: "#{REMOTE}#main-key")
    body = JSON.generate(activity)
    headers = HailingFrequencies::Signature.sign(method: "POST", url: "https://example.org#{path}", body: body,
                                                 key_id: key_id, private_key: key.to_pem)
    post path, params: body, headers: headers.merge("Host" => "example.org", "CONTENT_TYPE" => "application/activity+json")
  end
end
