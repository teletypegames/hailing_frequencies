# frozen_string_literal: true

require "erb"
require "ipaddr"
require "json"
require "net/http"
require "resolv"
require "uri"
require_relative "constants"
require_relative "signature"

module HailingFrequencies
  # The requests the engine makes to other servers: signed GETs of actors
  # and posts, signed POSTs to inboxes and WebFinger lookups. Only public
  # http(s) addresses are reached (Configuration#allow_private_hosts lifts
  # that), within Configuration#timeout. A signer is anything with +key_id+
  # and +private_key_pem+ (a HailingFrequencies::Actor). Every call takes a
  # +client+ (Client.default unless given), so another engine can make the
  # same requests with its own settings.
  module Http
    # An answer: the HTTP +status+, the +body+ text and, for JSON, the parsed +json+.
    Response = ::Data.define(:status, :body, :json)

    # How requests are made: the +User-Agent+ (+user_agent+), the open and
    # read +timeout+ in seconds, whether private addresses may be reached
    # (+allow_private_hosts+) and +private_address+, a callable that tells
    # whether an IP address String is not public.
    Client = ::Data.define(:user_agent, :timeout, :allow_private_hosts, :private_address) do
      # The Client of HailingFrequencies.config, with Http.private_address?.
      def self.default
        config = HailingFrequencies.config
        new(user_agent: config.user_agent, timeout: config.timeout, allow_private_hosts: config.allow_private_hosts,
            private_address: Http.method(:private_address?))
      end
    end

    # Raised when an address is not public, or a request fails or answers garbage.
    class Failed < HailingFrequencies::Error; end

    # The address ranges that are not on the public internet.
    PRIVATE_RANGES = %w[0.0.0.0/8 10.0.0.0/8 100.64.0.0/10 127.0.0.0/8 169.254.0.0/16 172.16.0.0/12 192.0.0.0/24
                        192.168.0.0/16 198.18.0.0/15 224.0.0.0/3 ::/128 ::1/128 fc00::/7 fe80::/10 ff00::/8].map { |range| IPAddr.new(range) }.freeze

    module_function

    # Fetches the ActivityPub document at +url+, signed by +signer+ (or
    # unsigned with +nil+). Returns the parsed Hash. Raises Failed for a
    # non-public address, a status other than 2xx or a body that is not a
    # JSON object.
    def get_json(url, signer: nil, client: Client.default)
      response = request(:get, url, signer: signer, accept: ACCEPT_TYPES.join(", "), client: client)
      raise Failed, "GET #{url}: HTTP #{response.status}" unless response.status.between?(200, 299)
      raise Failed, "GET #{url}: not a JSON object" unless response.json.is_a?(Hash)

      response.json
    end

    # Posts the activity +body+ (a JSON String) to the inbox +url+, signed by
    # +signer+. Returns the Response. Raises Failed for a non-public address
    # or a network error.
    def post(url, body, signer:, client: Client.default) = request(:post, url, signer: signer, body: body, accept: CONTENT_TYPE, client: client)

    # Looks up the handle <tt>user@domain</tt> by WebFinger. Returns the
    # address of its ActivityPub actor. Raises Failed when there is none.
    def webfinger(user, domain, client: Client.default)
      resource = "acct:#{user}@#{domain}"
      url = "https://#{domain}/.well-known/webfinger?resource=#{ERB::Util.url_encode(resource)}"
      response = request(:get, url, signer: nil, accept: "application/jrd+json, application/json", client: client)
      raise Failed, "WebFinger #{resource}: HTTP #{response.status}" unless response.status == 200 && response.json.is_a?(Hash)

      link = Array(response.json["links"]).find { |entry| entry["rel"] == "self" && ACCEPT_TYPES.any? { |type| entry["type"].to_s.start_with?(type) } }
      link&.dig("href").presence || raise(Failed, "WebFinger #{resource}: no ActivityPub actor")
    end

    # Whether +url+ is an http(s) address whose host resolves only to public
    # addresses (any when the +client+ allows private hosts).
    def public_url?(url, client: Client.default)
      uri = URI.parse(url.to_s)
      return false unless uri.is_a?(URI::HTTP) && !uri.host.to_s.empty?
      return true if client.allow_private_hosts

      addresses = Resolv.getaddresses(uri.host)
      addresses.any? && addresses.none? { |address| client.private_address.call(address) }
    rescue URI::InvalidURIError, IPAddr::InvalidAddressError
      false
    end

    # Whether the IP address +address+ (a String) is not on the public internet.
    def private_address?(address)
      ip = IPAddr.new(address)
      ip = ip.native if ip.ipv4_mapped?
      PRIVATE_RANGES.any? { |range| range.family == ip.family && range.include?(ip) }
    rescue IPAddr::InvalidAddressError
      true
    end

    # Sends one request and returns its Response. Raises Failed for a
    # non-public address or a network error.
    def request(method, url, signer:, accept:, body: nil, client: Client.default)
      raise Failed, "#{url} is not a public address" unless public_url?(url, client: client)

      uri = URI.parse(url)
      request = method == :post ? Net::HTTP::Post.new(uri) : Net::HTTP::Get.new(uri)
      request["Accept"] = accept
      request["User-Agent"] = client.user_agent
      sign(request, method, url, body, signer)
      request.body = body if body
      answer = Net::HTTP.start(uri.host, uri.port, use_ssl: uri.scheme == "https",
                                                   open_timeout: client.timeout,
                                                   read_timeout: client.timeout) { |http| http.request(request) }
      Response.new(status: answer.code.to_i, body: answer.body.to_s, json: parse(answer.body))
    rescue Net::OpenTimeout, Net::ReadTimeout, SocketError, SystemCallError, OpenSSL::SSL::SSLError, IOError => e
      raise Failed, "#{method.to_s.upcase} #{url}: #{e.class}: #{e.message}"
    end

    # Puts the signature headers of +signer+ on +request+; nothing without a signer.
    def sign(request, method, url, body, signer)
      return if signer.nil?

      Signature.sign(method: method.to_s.upcase, url: url, body: body, key_id: signer.key_id,
                     private_key: signer.private_key_pem).each { |name, value| request[name] = value }
    end

    # Returns the JSON in +text+, or +nil+ when it is not JSON.
    def parse(text)
      JSON.parse(text.to_s)
    rescue JSON::ParserError
      nil
    end
  end
end
