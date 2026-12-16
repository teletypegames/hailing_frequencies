# frozen_string_literal: true

module HailingFrequencies
  # The actors of other servers: fetched (signed, by an actor of this
  # server) and kept as HailingFrequencies::RemoteActor for a day, found by
  # address, by key or by <tt>user@domain</tt>.
  class RemoteActors
    # How long a fetched actor is trusted before it is fetched again.
    FRESH_FOR = 24 * 3600

    # A lookup signing its requests as +signer+ (default: any live actor of
    # this server, as some servers refuse unsigned fetches).
    def initialize(signer: nil)
      @signer = signer
    end

    # The RemoteActor at +uri+, fetched when unknown, stale or +refresh+.
    # Raises HailingFrequencies::Http::Failed when it cannot be read.
    def find(uri, refresh: false)
      known = RemoteActor.find_by(uri: uri.to_s)
      return known if known && !refresh && known.fetched_at > Time.current - FRESH_FOR

      store(Http.get_json(uri.to_s, signer: signer))
    end

    # The RemoteActor whose key is +key_id+: the one that has it, else the
    # actor of the key's address (fetched). Raises Http::Failed.
    def for_key(key_id, refresh: false)
      known = RemoteActor.find_by(key_id: key_id.to_s)
      return find(known.uri, refresh: refresh) if known

      document = Http.get_json(key_id.to_s, signer: signer)
      owner = document["owner"].presence || document.dig("publicKey", "owner")
      document = Http.get_json(owner, signer: signer) if owner.present? && document["inbox"].blank?
      store(document)
    end

    # The RemoteActor of <tt>user@domain</tt> (a leading <tt>@</tt> is
    # dropped) or of an address. Raises Http::Failed when there is none.
    def resolve(handle)
      text = handle.to_s.strip.delete_prefix("@")
      return find(text) if text.match?(%r{\Ahttps?://}i)

      user, domain = text.split("@", 2)
      raise Http::Failed, "#{handle} is not user@domain" if user.blank? || domain.blank?

      known = RemoteActor.find_by(handle: "#{user}@#{domain}".downcase)
      return find(known.uri) if known

      find(Http.webfinger(user, domain.downcase))
    end

    # Forgets the actor at +uri+.
    def forget(uri) = RemoteActor.where(uri: uri.to_s).delete_all

    private

    def signer = @signer ||= Actor.active.first

    def store(document)
      raise Http::Failed, "not an actor" unless document["id"].is_a?(String) && document["inbox"].is_a?(String)

      key = document["publicKey"].is_a?(Array) ? document["publicKey"].first : document["publicKey"]
      raise Http::Failed, "#{document['id']} has no public key" unless key.is_a?(Hash) && key["publicKeyPem"].present?

      record = RemoteActor.find_or_initialize_by(uri: document["id"])
      record.update!(key_id: key["id"].presence || "#{document['id']}#main-key", public_key: key["publicKeyPem"],
                     inbox: document["inbox"], shared_inbox: document.dig("endpoints", "sharedInbox").presence,
                     handle: handle_of(document), name: document["name"].to_s[0, 255].presence,
                     url: url_of(document["url"]), icon_url: url_of(document["icon"]), actor_type: document["type"].to_s,
                     fetched_at: Time.current)
      record
    end

    def handle_of(document)
      user = document["preferredUsername"].to_s
      host = URI.parse(document["id"]).host.to_s
      user.empty? || host.empty? ? nil : "#{user}@#{host}".downcase
    rescue URI::InvalidURIError
      nil
    end

    def url_of(value)
      case value
      when String then value
      when Hash then url_of(value["href"] || value["url"])
      when Array then url_of(value.first)
      end
    end
  end
end
