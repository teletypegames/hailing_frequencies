# frozen_string_literal: true

module HailingFrequencies
  # The accounts an actor of this server follows, and its followers.
  class Follows
    # Follows +handle+ (<tt>user@domain</tt> or an address) as +actor+: a
    # +Follow+ to its inbox, a HailingFrequencies::Following that stays
    # +pending+ until the answer. Raises HailingFrequencies::Http::Failed
    # when the account cannot be found. Returns the Following.
    def follow(actor, handle)
      remote = RemoteActors.new(signer: actor).resolve(handle)
      raise Http::Failed, "#{remote.uri} is blocked" if HailingFrequencies.blocked?(remote.uri)

      following = actor.followings.find_or_initialize_by(uri: remote.uri)
      following.update!(handle: remote.handle, inbox: remote.inbox, state: "pending")
      Deliverer.new.deliver(actor, Documents.follow(following), [ remote.inbox ])
      following
    end

    # Stops following the account at +uri+ as +actor+: an +Undo+ of the
    # +Follow+. Returns +true+, or +false+ when it was not followed.
    def unfollow(actor, uri)
      following = actor.followings.find_by(uri: uri.to_s) or return false

      Deliverer.new.deliver(actor, Documents.unfollow(following), [ following.inbox ])
      following.destroy!
      true
    end

    # Removes the follower at +uri+ of +actor+ and tells its server with a
    # +Reject+ of its follow. Returns +true+, or +false+ when it did not follow.
    def remove_follower(actor, uri)
      follower = actor.followers.find_by(uri: uri.to_s) or return false

      follow = { "id" => "#{uri}#follow", "type" => "Follow", "actor" => uri, "object" => actor.uri }
      Deliverer.new.deliver(actor, Documents.answer(actor, follow, type: "Reject"), [ follower.inbox ])
      follower.destroy!
      true
    end
  end
end
