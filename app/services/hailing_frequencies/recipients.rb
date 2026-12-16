# frozen_string_literal: true

module HailingFrequencies
  # The actors of this server a post that came in reaches, each with the
  # post of theirs it answers (or +nil+): the actors it is addressed to
  # (+to+, +cc+, +audience+), the ones it mentions, the author of the post it
  # answers, and a group whose thread it continues.
  #
  #   HailingFrequencies::Recipients.new(object, activity).each { |actor, item| … }
  class Recipients
    include Enumerable

    # The recipients of +object+ (a post, a Hash) that came in +activity+.
    def initialize(object, activity = {})
      @object = object
      @activity = activity
    end

    # Yields each reached Actor once, with the Item it answers or +nil+.
    def each(&)
      found = {}
      replied = Item.live.at_uri(@object["inReplyTo"].to_s) if @object["inReplyTo"].is_a?(String)
      found[replied.actor] = replied if replied&.actor&.reachable?
      addressed.each { |actor| found[actor] ||= nil }
      threaded_groups.each { |actor| found[actor] ||= nil }
      found.each(&)
    end

    # The visibility of the post: +public+, +unlisted+, +followers+ or +direct+.
    def visibility
      to = list(@object["to"])
      cc = list(@object["cc"])
      return "public" if to.include?(PUBLIC) || to.include?("as:Public") || to.include?("Public")
      return "unlisted" if cc.include?(PUBLIC) || cc.include?("as:Public") || cc.include?("Public")

      (to + cc).any? { |uri| uri.end_with?("/followers") } ? "followers" : "direct"
    end

    private

    def addressed
      uris = %w[to cc bto audience].flat_map { |field| list(@object[field]) + list(@activity[field]) }
      uris += Array(@object["tag"]).select { |tag| tag.is_a?(Hash) && tag["type"] == "Mention" }.map { |tag| tag["href"].to_s }
      uris.uniq.filter_map { |uri| Actor.at_uri(uri) }.select(&:reachable?)
    end

    def threaded_groups
      parent = @object["inReplyTo"]
      return [] unless parent.is_a?(String)

      Actor.active.where(id: Inbound.where(object_uri: parent, kind: "group").select(:actor_id)).to_a
    end

    def list(value)
      Array(value).filter_map { |entry| entry.is_a?(Hash) ? entry["id"] : entry }.map(&:to_s)
    end
  end
end
