# frozen_string_literal: true

require "json"

module HailingFrequencies
  # Takes the activities other servers send to the inboxes: checks the HTTP
  # signature against the sender's key, then handles
  #
  # [Follow]            answered with +Accept+ (+Reject+ for an actor that is off), the follower kept
  # [Undo]              of a follow, a like or a boost
  # [Like, Announce]    of our posts: counted
  # [Create]            a post that reaches our actors (a reply, a mention, a
  #                     message, a post to a group): a HailingFrequencies::Inbound
  #                     for each, handed to Configuration#on_inbound
  # [Update]            of such a post: its text renewed
  # [Delete]            of such a post (Configuration#on_delete), or of an account: all of it forgotten
  # [Accept, Reject]    of our follows
  #
  # Anything else is dropped.
  class InboxProcessor
    # What #receive decided: the HTTP +status+ (a Symbol) and a +message+.
    Result = ::Data.define(:status, :message)

    # Handles one inbox request: the raw +body+, the +headers+ (lowercase
    # names), the HTTP +method+ and the +path+ with its query. Returns a
    # Result: +:accepted+ when taken (or knowingly dropped), +:bad_request+,
    # +:unauthorized+ (a missing or wrong signature), +:forbidden+ (blocked)
    # or +:too_many_requests+.
    def receive(body:, headers:, method:, path:)
      activity = parse(body)
      return Result.new(status: :bad_request, message: "not an activity") if activity.nil?

      actor_uri = id_of(activity["actor"])
      domain = Block.host(actor_uri.to_s)
      return Result.new(status: :bad_request, message: "no actor") if domain.nil?
      return Result.new(status: :forbidden, message: "blocked") if HailingFrequencies.blocked?(actor_uri)
      return Result.new(status: :too_many_requests, message: "slow down") if over_limit?(domain)

      sender = authenticate(activity, actor_uri, body: body, headers: headers, method: method, path: path)
      return Result.new(status: :accepted, message: "gone") if sender == :gone
      return Result.new(status: :unauthorized, message: sender) if sender.is_a?(String)

      handle(activity, sender)
      Result.new(status: :accepted, message: "ok")
    end

    private

    def parse(body)
      json = JSON.parse(body.to_s)
      json.is_a?(Hash) && json["type"].is_a?(String) ? json : nil
    rescue JSON::ParserError
      nil
    end

    def id_of(value)
      case value
      when String then value
      when Hash then value["id"].is_a?(String) ? value["id"] : nil
      end
    end

    def over_limit?(domain)
      key = "hailing_frequencies/inbox/#{domain}/#{Time.current.to_i / 60}"
      count = Rails.cache.increment(key, 1, expires_in: 2.minutes)
      count.nil? ? false : count > HailingFrequencies.config.inbox_requests_per_minute
    end

    def authenticate(activity, actor_uri, body:, headers:, method:, path:)
      parsed = Signature.parse(headers["signature"])
      remote = remote_actors.for_key(parsed.key_id)
      return "the key does not belong to the actor" unless remote.uri == actor_uri

      verify(remote, parsed, body: body, headers: headers, method: method, path: path)
    rescue Signature::Invalid => e
      e.message
    rescue Http::Failed => e
      self_delete?(activity, actor_uri) ? purge(actor_uri) && :gone : "the key could not be read: #{e.message}"
    end

    def verify(remote, parsed, body:, headers:, method:, path:)
      check = ->(actor) { Signature.verify!(method: method, path: path, headers: headers, body: body, parsed: parsed, public_key: actor.public_key.to_s) }
      check.call(remote)
      remote
    rescue Signature::Invalid
      fresh = remote_actors.for_key(parsed.key_id, refresh: true)
      check.call(fresh)
      fresh
    end

    def self_delete?(activity, actor_uri) = activity["type"] == "Delete" && id_of(activity["object"]) == actor_uri

    def handle(activity, sender)
      case activity["type"]
      when "Follow" then follow(activity, sender)
      when "Undo" then undo(activity, sender)
      when "Like" then react(activity, sender, "like")
      when "Announce" then react(activity, sender, "announce")
      when "Create" then create(activity, sender)
      when "Update" then update(activity["object"], sender)
      when "Delete" then delete(activity, sender)
      when "Accept", "Reject" then answered(activity, sender, activity["type"] == "Accept")
      end
    end

    def follow(activity, sender)
      target = Actor.at_uri(id_of(activity["object"]))
      return if target.nil?
      return Deliverer.new.deliver(target, Documents.answer(target, activity, type: "Reject"), [ sender.inbox ]) unless target.reachable?

      follower = target.followers.find_or_initialize_by(uri: sender.uri)
      fresh = follower.new_record?
      follower.update!(inbox: sender.inbox, shared_inbox: sender.shared_inbox, domain: sender.domain)
      Deliverer.new.deliver(target, Documents.answer(target, activity), [ sender.inbox ])
      HailingFrequencies.config.on_follow&.call(follower) if fresh
    rescue ActiveRecord::RecordNotUnique
      nil
    end

    def undo(activity, sender)
      inner = activity["object"]
      case inner.is_a?(Hash) ? inner["type"] : nil
      when "Follow"
        target = Actor.at_uri(id_of(inner["object"]))
        target&.followers&.where(uri: sender.uri)&.delete_all
      when "Like", "Announce"
        unreact(inner, sender)
      else
        Reaction.where(activity_uri: id_of(inner).to_s, actor_uri: sender.uri).find_each { |reaction| drop_reaction(reaction) }
      end
    end

    def react(activity, sender, kind)
      item = Item.at_uri(id_of(activity["object"]))
      return if item.nil?

      item.reactions.create!(kind: kind, actor_uri: sender.uri, activity_uri: activity["id"].to_s[0, 512])
      item.recount!
    rescue ActiveRecord::RecordNotUnique, ActiveRecord::RecordInvalid
      nil
    end

    def unreact(inner, sender)
      item = Item.at_uri(id_of(inner["object"]))
      kind = inner["type"] == "Like" ? "like" : "announce"
      scope = item ? item.reactions.where(kind: kind) : Reaction.where(activity_uri: inner["id"].to_s)
      scope.where(actor_uri: sender.uri).find_each { |reaction| drop_reaction(reaction) }
    end

    def drop_reaction(reaction)
      reaction.delete
      reaction.item.recount!
    end

    def create(activity, sender)
      object = activity["object"]
      object = fetch(object, sender) if object.is_a?(String)
      return unless object.is_a?(Hash) && %w[Note Article Page Question].include?(object["type"])
      return unless id_of(object["attributedTo"]).nil? || id_of(object["attributedTo"]) == sender.uri

      Recipients.new(object, activity).each do |actor, item|
        Receiver.new(actor, item, object, sender).store
      end
    end

    def fetch(uri, sender)
      return nil if Block.host(uri) != sender.domain

      Http.get_json(uri, signer: Actor.active.first)
    rescue Http::Failed
      nil
    end

    def update(object, sender)
      return unless object.is_a?(Hash)
      return remote_actors.find(sender.uri, refresh: true) if object["id"] == sender.uri

      Inbound.where(object_uri: object["id"].to_s, author_uri: sender.uri).find_each do |inbound|
        inbound.update!(content: Content.safe(object["content"]), text: Content.plain(object["content"]),
                        summary: object["summary"].to_s.presence)
      end
    end

    def delete(activity, sender)
      uri = id_of(activity["object"])
      return purge(sender.uri) if uri == sender.uri

      Inbound.where(object_uri: uri.to_s, author_uri: sender.uri, deleted_at: nil).find_each do |inbound|
        inbound.update!(deleted_at: Time.current)
        InboundJob.perform_later("delete", inbound.id)
      end
    end

    def answered(activity, sender, accepted)
      inner = activity["object"]
      token_uri = id_of(inner).to_s
      scope = Following.where(uri: sender.uri)
      following = scope.find { |candidate| candidate.activity_uri == token_uri } || scope.find_by(state: "pending")
      following&.update!(state: accepted ? "accepted" : "rejected")
    end

    def purge(actor_uri)
      Follower.where(uri: actor_uri).delete_all
      Following.where(uri: actor_uri).delete_all
      Reaction.where(actor_uri: actor_uri).find_each { |reaction| drop_reaction(reaction) }
      Inbound.where(author_uri: actor_uri, deleted_at: nil).find_each do |inbound|
        inbound.update!(deleted_at: Time.current)
        InboundJob.perform_later("delete", inbound.id)
      end
      remote_actors.forget(actor_uri)
      true
    end

    def remote_actors = @remote_actors ||= RemoteActors.new
  end
end
