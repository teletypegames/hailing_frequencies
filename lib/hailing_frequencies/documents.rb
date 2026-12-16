# frozen_string_literal: true

require "securerandom"

module HailingFrequencies
  # The ActivityPub documents of the engine: actors, their posts and the
  # activities that carry them, WebFinger and collections. Each returns a
  # Hash ready for JSON.
  module Documents
    # The JSON-LD contexts of every document.
    CONTEXT = [
      "https://www.w3.org/ns/activitystreams",
      "https://w3id.org/security/v1",
      {
        "manuallyApprovesFollowers" => "as:manuallyApprovesFollowers",
        "toot" => "http://joinmastodon.org/ns#",
        "discoverable" => "toot:discoverable",
        "indexable" => "toot:indexable",
        "Hashtag" => "as:Hashtag",
        "sensitive" => "as:sensitive"
      }
    ].freeze

    module_function

    # Returns the document of the HailingFrequencies::Actor +actor+, its public key in it.
    def actor(actor)
      document = {
        "@context" => CONTEXT, "id" => actor.uri, "type" => actor.actor_type,
        "preferredUsername" => actor.handle, "name" => actor.name.presence || actor.handle,
        "summary" => actor.summary.to_s, "url" => actor.url.presence || actor.uri,
        "inbox" => actor.inbox_url, "outbox" => actor.outbox_url,
        "followers" => actor.followers_url, "following" => actor.following_url,
        "endpoints" => { "sharedInbox" => actor.shared_inbox_url },
        "manuallyApprovesFollowers" => false, "discoverable" => actor.discoverable,
        "indexable" => actor.discoverable, "published" => actor.created_at&.utc&.iso8601,
        "publicKey" => { "id" => actor.key_id, "owner" => actor.uri, "publicKeyPem" => actor.public_key }
      }
      document["icon"] = image(actor.icon_url) if actor.icon_url.present?
      document["image"] = image(actor.image_url) if actor.image_url.present?
      document["attributedTo"] = actor.attributed_to if actor.attributed_to.present?
      document.compact
    end

    # Returns the WebFinger JRD of +actor+.
    def webfinger(actor)
      {
        "subject" => "acct:#{actor.handle}@#{actor.domain}",
        "aliases" => [ actor.uri, actor.url.presence ].compact.uniq,
        "links" => [
          { "rel" => "self", "type" => CONTENT_TYPE, "href" => actor.uri },
          ({ "rel" => "http://webfinger.net/rel/profile-page", "type" => "text/html", "href" => actor.url } if actor.url.present?)
        ].compact
      }
    end

    # Returns the object of the HailingFrequencies::Item +item+: its Note,
    # Article or the like, or a Tombstone once it was taken back.
    def object(item)
      return tombstone(item) if item.deleted_at

      to, cc = item.audience
      {
        "@context" => CONTEXT, "id" => item.uri, "type" => item.object_type,
        "attributedTo" => item.actor.uri, "name" => item.name.presence, "summary" => item.summary.presence,
        "content" => item.content.to_s, "url" => item.url.presence || item.uri,
        "inReplyTo" => item.in_reply_to.presence, "published" => item.published_at.utc.iso8601,
        "to" => to, "cc" => cc, "attachment" => item.attachment_documents.presence,
        "tag" => item.tag_documents.presence, "sensitive" => false,
        "audience" => (item.actor.uri if item.actor.actor_type == "Group")
      }.compact
    end

    # Returns the activity that carries +item+: its +Create+, or for a boost
    # its +Announce+.
    def activity(item)
      to, cc = item.audience
      base = { "@context" => CONTEXT, "id" => item.activity_uri, "actor" => item.actor.uri,
               "published" => item.published_at.utc.iso8601, "to" => to, "cc" => cc }
      return base.merge("type" => "Announce", "object" => item.object_uri) if item.announce?

      base.merge("type" => "Create", "object" => object(item).except("@context"))
    end

    # Returns the +Delete+ of +item+.
    def delete(item)
      to, cc = item.audience
      if item.announce?
        return { "@context" => CONTEXT, "id" => "#{item.activity_uri}#undo", "type" => "Undo", "actor" => item.actor.uri,
                 "to" => to, "cc" => cc, "object" => activity(item).except("@context") }
      end

      { "@context" => CONTEXT, "id" => "#{item.uri}#delete", "type" => "Delete", "actor" => item.actor.uri,
        "to" => to, "cc" => cc, "object" => tombstone(item).except("@context") }
    end

    # Returns the +Update+ of the actor +actor+ (a changed profile).
    def update_actor(actor)
      { "@context" => CONTEXT, "id" => "#{actor.uri}#update-#{SecureRandom.hex(8)}", "type" => "Update",
        "actor" => actor.uri, "to" => [ PUBLIC ], "object" => self.actor(actor).except("@context") }
    end

    # Returns the answer of +actor+ to the +Follow+ activity +follow+ (a
    # Hash): +Accept+, or +Reject+ with +type+.
    def answer(actor, follow, type: "Accept")
      { "@context" => CONTEXT, "id" => "#{actor.uri}##{type.downcase}-#{SecureRandom.hex(8)}", "type" => type,
        "actor" => actor.uri, "object" => follow.except("@context") }
    end

    # Returns the +Follow+ of the HailingFrequencies::Following +following+.
    def follow(following)
      { "@context" => CONTEXT, "id" => following.activity_uri, "type" => "Follow",
        "actor" => following.actor.uri, "object" => following.uri }
    end

    # Returns the +Undo+ of the +Follow+ of +following+.
    def unfollow(following)
      { "@context" => CONTEXT, "id" => "#{following.activity_uri}#undo", "type" => "Undo",
        "actor" => following.actor.uri, "object" => follow(following).except("@context") }
    end

    # Returns the +Tombstone+ of +item+.
    def tombstone(item)
      { "@context" => CONTEXT, "id" => item.uri, "type" => "Tombstone", "formerType" => item.object_type,
        "deleted" => (item.deleted_at || Time.current).utc.iso8601 }
    end

    # Returns an +OrderedCollection+ of +total+ items at +id+, with its
    # +first+ page when given.
    def collection(id, total, first: nil)
      { "@context" => CONTEXT, "id" => id, "type" => "OrderedCollection", "totalItems" => total, "first" => first }.compact
    end

    # Returns the +OrderedCollectionPage+ +id+ of the collection +part_of+
    # with +items+ (documents) and the +next+ page when there is one.
    def page(id, part_of, items, next_page: nil)
      { "@context" => CONTEXT, "id" => id, "type" => "OrderedCollectionPage", "partOf" => part_of,
        "orderedItems" => items, "next" => next_page }.compact
    end

    # Returns the +Image+ of an icon or header at +url+.
    def image(url) = { "type" => "Image", "url" => url, "mediaType" => media_type(url) }.compact

    # Returns the media type of the file at +url+ by its extension, or +nil+.
    def media_type(url)
      { ".png" => "image/png", ".jpg" => "image/jpeg", ".jpeg" => "image/jpeg", ".gif" => "image/gif",
        ".webp" => "image/webp", ".svg" => "image/svg+xml" }[File.extname(URI.parse(url.to_s).path.to_s).downcase]
    rescue URI::InvalidURIError
      nil
    end

    # Returns the NodeInfo 2.1 document: Configuration#software, the
    # protocol, the local actors as users.
    def nodeinfo(users:, posts:)
      software = HailingFrequencies.config.software
      { "version" => "2.1", "software" => { "name" => software[:name].to_s, "version" => software[:version].to_s },
        "protocols" => [ "activitypub" ], "services" => { "inbound" => [], "outbound" => [] },
        "openRegistrations" => false, "usage" => { "users" => { "total" => users }, "localPosts" => posts },
        "metadata" => {} }
    end
  end
end
