# frozen_string_literal: true

module HailingFrequencies
  # What an actor of this server says: its posts, boosts and profile
  # changes, delivered by HailingFrequencies::Deliverer.
  class Publisher
    # Posts an object as +actor+ and delivers it. With a +key+ that the actor
    # used already, nothing new happens and the first post is returned.
    #
    # [key]          the app's name for the post, unique for the actor
    # [content]      its HTML (see HailingFrequencies::Content.html)
    # [object_type]  +Note+ (the default), +Article+, +Page+ …
    # [name]         its title (an Article's)
    # [summary]      its summary (a content warning on Mastodon for a Note)
    # [url]          its page
    # [in_reply_to]  the address of the post it answers
    # [visibility]   see HailingFrequencies::Item (default +public+)
    # [mentions]     <tt>user@domain</tt> handles or addresses of actors it
    #                names; they get it too (unknown ones are left out)
    # [hashtags]     hashtag words (without <tt>#</tt>)
    # [attachments]  Hashes with +url+, +media_type+ and +name+ (the alt text)
    # [published_at] when it was written (default now)
    # [deliver]      +false+ keeps it in the outbox only
    #
    # Returns the HailingFrequencies::Item.
    def publish(actor, key:, content:, object_type: "Note", name: nil, summary: nil, url: nil, in_reply_to: nil,
                visibility: "public", mentions: [], hashtags: [], attachments: [], published_at: Time.current, deliver: true)
      existing = actor.items.find_by(key: key.to_s) and return existing

      mentioned = resolve(mentions, actor)
      item = actor.items.create!(key: key.to_s, content: content, object_type: object_type, name: name, summary: summary,
                                 url: url, in_reply_to: in_reply_to, visibility: visibility.to_s, published_at: published_at,
                                 recipients: mentioned.map(&:uri), attachments: attachments, delivered: deliver,
                                 tags: mention_tags(mentioned) + hashtag_tags(hashtags))
      fan_out(item, extra: [ author_of(in_reply_to) ]) if deliver
      item
    end

    # Boosts the post at +object_uri+ as +actor+ (once for a +key+, by default
    # the address) and delivers the boost to the followers and the post's author.
    def announce(actor, object_uri, key: object_uri, deliver: true, author_uri: nil)
      existing = actor.items.find_by(key: key.to_s) and return existing

      item = actor.items.create!(key: key.to_s, object_uri: object_uri, object_type: "Announce", visibility: "public",
                                 published_at: Time.current, recipients: [ author_uri ].compact)
      fan_out(item) if deliver
      item
    end

    # Takes +item+ back: a +Delete+ (an +Undo+ for a boost) to everyone who
    # got it. Returns +item+.
    def retract(item)
      return item if item.deleted_at

      item.update!(deleted_at: Time.current)
      Deliverer.new.fan_out(item.actor, Documents.delete(item), uris: Array(item.recipients))
      item
    end

    # Tells the followers of +actor+ that its profile changed.
    def update_actor(actor) = Deliverer.new.fan_out(actor, Documents.update_actor(actor))

    # Takes +actor+ off: a +Delete+ of the actor to its followers, then
    # +enabled+ off and +deleted_at+ set.
    def retire(actor)
      activity = { "@context" => Documents::CONTEXT, "id" => "#{actor.uri}#delete", "type" => "Delete",
                   "actor" => actor.uri, "to" => [ PUBLIC ], "object" => actor.uri }
      Deliverer.new.fan_out(actor, activity)
      actor.update!(enabled: false, deleted_at: Time.current)
    end

    private

    def fan_out(item, extra: [])
      uris = Array(item.recipients) + extra.compact
      if item.visibility == "direct"
        Deliverer.new.deliver(item.actor, Documents.activity(item), Deliverer.new.inboxes_of(uris, item.actor))
      else
        Deliverer.new.fan_out(item.actor, Documents.activity(item), uris: uris)
      end
    end

    def resolve(mentions, actor)
      lookup = RemoteActors.new(signer: actor)
      Array(mentions).filter_map do |mention|
        lookup.resolve(mention)
      rescue Http::Failed => e
        Rails.logger.info("[hailing_frequencies] mention #{mention} left out: #{e.message}")
        nil
      end
    end

    def author_of(uri)
      return nil if uri.blank?

      Inbound.find_by(object_uri: uri)&.author_uri
    end

    def mention_tags(actors) = actors.map { |remote| { "type" => "Mention", "href" => remote.uri, "name" => "@#{remote.handle}" } }

    def hashtag_tags(words)
      Array(words).filter_map do |word|
        tag = word.to_s.delete_prefix("#")
        next nil if tag.empty?

        { "type" => "Hashtag", "name" => "##{tag}", "href" => Content.hashtag_href(tag) }.compact
      end
    end
  end
end
