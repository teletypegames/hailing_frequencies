# frozen_string_literal: true

require "uri"

module HailingFrequencies
  # A domain or an actor nothing is taken from (table +hf_blocks+): +scope+
  # +domain+ (the domain and its subdomains) or +actor+ (an address).
  class Block < ApplicationRecord
    # The scopes of a block.
    SCOPES = %w[domain actor].freeze

    validates :scope, inclusion: { in: SCOPES }
    validates :value, presence: true, uniqueness: { scope: :scope }

    before_validation { self.value = scope == "domain" ? value.to_s.downcase.strip : value.to_s.strip }

    # The attributes an admin screen may filter and sort by (Ransack).
    def self.ransackable_attributes(_auth = nil) = %w[id scope value reason created_at]

    # The associations an admin screen may filter by (Ransack): none.
    def self.ransackable_associations(_auth = nil) = []

    # Whether +value+ (a domain or an actor's address) is blocked: by
    # Configuration#blocked_domains or a block of its domain (or a parent
    # domain) or of the address itself.
    def self.blocks?(value)
      text = value.to_s
      domain = text.include?("/") ? host(text) : text.downcase
      return true if domain && blocked_domain?(domain)

      text.include?("/") && where(scope: "actor", value: text).exists?
    end

    # Whether +domain+ or a parent domain of it is blocked.
    def self.blocked_domain?(domain)
      parts = domain.split(".")
      candidates = (0...[ parts.size - 1, 1 ].max).map { |index| parts[index..].join(".") }
      configured = HailingFrequencies.config.blocked_domains.map { |entry| entry.to_s.downcase }
      (candidates & configured).any? || where(scope: "domain", value: candidates).exists?
    end

    # The host of +url+, downcased, or +nil+.
    def self.host(url)
      URI.parse(url).host&.downcase
    rescue URI::InvalidURIError
      nil
    end
  end
end
