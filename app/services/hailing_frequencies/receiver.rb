# frozen_string_literal: true

module HailingFrequencies
  # Keeps a post that reached +actor+ as a HailingFrequencies::Inbound and
  # hands it to the app (HailingFrequencies::InboundJob): once for each
  # actor, at most Configuration#posts_per_author_per_hour from one author.
  class Receiver
    # A receiver of +object+ (the post, a Hash) by +sender+ (a
    # HailingFrequencies::RemoteActor) for +actor+, answering +item+ (or +nil+).
    def initialize(actor, item, object, sender)
      @actor = actor
      @item = item
      @object = object
      @sender = sender
    end

    # Stores the post and queues the hook. Returns the Inbound, or +nil+ when
    # it was there already or over the limit.
    def store
      return nil if Inbound.exists?(actor_id: @actor.id, object_uri: @object["id"].to_s)
      return nil if over_limit?

      inbound = Inbound.create!(attributes)
      @item&.increment!(:replies_count)
      InboundJob.perform_later("inbound", inbound.id)
      inbound
    rescue ActiveRecord::RecordNotUnique
      nil
    end

    private

    def attributes
      {
        actor: @actor, item: @item, kind: kind, object_uri: @object["id"].to_s, in_reply_to: string(@object["inReplyTo"]),
        author_uri: @sender.uri, author_handle: @sender.handle, author_name: @sender.name, author_url: @sender.url,
        author_icon_url: @sender.icon_url, visibility: visibility, url: link(@object["url"]) || @object["id"].to_s,
        summary: string(@object["summary"]), content: Content.safe(@object["content"]), text: Content.plain(@object["content"]),
        attachments: attachments, published_at: time(@object["published"])
      }
    end

    def kind
      return "group" if @actor.group?
      return "reply" if @item
      return "direct" if visibility == "direct"

      "mention"
    end

    def visibility = @visibility ||= Recipients.new(@object).visibility

    def over_limit?
      Inbound.where(author_uri: @sender.uri).where(created_at: (Time.current - 3600)..).count >=
        HailingFrequencies.config.posts_per_author_per_hour
    end

    def attachments
      Array(@object["attachment"]).select { |entry| entry.is_a?(Hash) }.first(4).map do |entry|
        { "url" => link(entry["url"]), "media_type" => entry["mediaType"].to_s, "name" => entry["name"].to_s }
      end
    end

    def link(value)
      case value
      when String then value
      when Hash then link(value["href"])
      when Array then link(value.find { |entry| entry.is_a?(String) || entry.is_a?(Hash) })
      end
    end

    def string(value) = value.is_a?(String) && !value.empty? ? value : nil

    def time(value)
      Time.iso8601(value.to_s)
    rescue ArgumentError
      Time.current
    end
  end
end
