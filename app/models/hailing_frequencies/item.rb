# frozen_string_literal: true

module HailingFrequencies
  # A post of an actor of this server (table +hf_items+): a +Note+, an
  # +Article+ or another object it wrote, or (with +object_uri+) a boost of
  # someone's post. The app names it with +key+ (unique for the actor), so
  # publishing the same thing twice is one post.
  #
  # [visibility]  +public+ (to everyone), +unlisted+ (to the followers, the
  #               public in cc), +followers+ (the followers only) or +direct+
  #               (the +recipients+ only)
  # [recipients]  the addresses of the mentioned or addressed actors
  # [tags]        Hashes of the +tag+ documents: hashtags and mentions
  # [attachments] Hashes with +url+, +media_type+ and +name+ (the alt text)
  class Item < ApplicationRecord
    # The visibilities of a post.
    VISIBILITIES = %w[public unlisted followers direct].freeze

    belongs_to :actor
    has_many :reactions, dependent: :delete_all
    has_many :inbounds, dependent: :nullify

    validates :key, presence: true, uniqueness: { scope: :actor_id }
    validates :visibility, inclusion: { in: VISIBILITIES }
    validates :published_at, presence: true

    scope :live, -> { where(deleted_at: nil) }
    scope :listed, -> { live.where(visibility: %w[public unlisted]) }

    # The live post whose address is +uri+, or +nil+.
    def self.at_uri(uri)
      HailingFrequencies.config.local_domain(uri) or return nil
      id = uri.to_s.sub(/[#?].*\z/, "")[%r{/items/(\d+)(?:/activity)?\z}, 1]
      id && find_by(id: id.to_i)
    end

    # The address of the post.
    def uri = HailingFrequencies.config.url(actor.domain, "/items/#{id}")

    # The address of the activity that carries it.
    def activity_uri = "#{uri}/activity"

    # Whether it is a boost of +object_uri+.
    def announce? = object_uri.present?

    # Its +to+ and +cc+, by its visibility.
    def audience
      others = Array(recipients)
      case visibility
      when "public" then [ [ PUBLIC ], [ actor.followers_url, *others ] ]
      when "unlisted" then [ [ actor.followers_url ], [ PUBLIC, *others ] ]
      when "followers" then [ [ actor.followers_url ], others ]
      else [ others, [] ]
      end
    end

    # The +attachment+ documents of its attachments.
    def attachment_documents
      Array(attachments).map do |attachment|
        values = attachment.to_h.transform_keys(&:to_s)
        { "type" => "Document", "mediaType" => values["media_type"].presence || Documents.media_type(values["url"]),
          "url" => values["url"], "name" => values["name"].presence }.compact
      end
    end

    # The +tag+ documents of its tags.
    def tag_documents = Array(tags).map { |tag| tag.to_h.transform_keys(&:to_s) }

    # Counts its reactions again.
    def recount!
      update_columns(likes_count: reactions.where(kind: "like").count, announces_count: reactions.where(kind: "announce").count)
    end
  end
end
