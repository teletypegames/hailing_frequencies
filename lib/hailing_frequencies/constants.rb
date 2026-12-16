# frozen_string_literal: true

module HailingFrequencies
  # The base of the gem's own errors.
  class Error < StandardError; end

  # The media type of ActivityPub documents.
  CONTENT_TYPE = "application/activity+json"

  # The media types a request for an ActivityPub document may accept.
  ACCEPT_TYPES = [ CONTENT_TYPE, "application/ld+json" ].freeze

  # The ActivityStreams public collection.
  PUBLIC = "https://www.w3.org/ns/activitystreams#Public"

  # Returns +hf_+, the prefix of the engine's tables (defined before the
  # engine, which would set its own otherwise).
  def self.table_name_prefix = "hf_"
end
