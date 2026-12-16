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
  # [delivered]   +false+ for a post kept in the outbox only
  # [uri]         an address the app chose (see HailingFrequencies::Actor):
  #               the app serves the post there, the engine's path answers 404
  class Item < ApplicationRecord
    # The visibilities of a post.
    VISIBILITIES = %w[public unlisted followers direct].freeze

    belongs_to :actor
    has_many :reactions, dependent: :delete_all
    has_many :inbounds, dependent: :nullify

    validates :key, presence: true, uniqueness: { scope: :actor_id }
    validates :visibility, inclusion: { in: VISIBILITIES }
    validates :published_at, presence: true
    validates :uri, uniqueness: true, allow_nil: true

    before_validation { self[:uri] = self[:uri].presence }

    scope :live, -> { where(deleted_at: nil) }
    scope :listed, -> { live.where(visibility: %w[public unlisted]) }

    # The post whose address (its own one or the engine's, or the address of
    # its activity) is +uri+, or +nil+.
    def self.at_uri(uri)
      address = uri.to_s.sub(/[#?].*\z/, "")
      return nil if address.empty?

      own = find_by(uri: [ address, address.delete_suffix("/activity") ].uniq) and return own
      HailingFrequencies.config.local_domain(address) or return nil
      id = address[%r{/items/(\d+)(?:/activity)?\z}, 1]
      id && where(uri: nil).find_by(id: id.to_i)
    end

    # The address of the post: its own +uri+, else the one under the
    # engine's mount path.
    def uri = super.presence || HailingFrequencies.config.url(actor.domain, "/items/#{id}")

    # Whether the app serves it at an address of its own (+uri+ is set).
    def own_address? = self[:uri].present?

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
