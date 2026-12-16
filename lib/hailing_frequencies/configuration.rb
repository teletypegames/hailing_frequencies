# frozen_string_literal: true

require "uri"

module HailingFrequencies
  # The settings of the engine (HailingFrequencies.config).
  #
  # [domains]                    the domains the actors live on, each with the
  #                              base URL its documents are served from:
  #                              <tt>{ "example.org" => "https://example.org" }</tt>
  # [mount_path]                 where HailingFrequencies::Engine is mounted (default <tt>/fedi</tt>)
  # [user_agent]                 the +User-Agent+ of the requests to other servers
  # [timeout]                    seconds a request to another server may take (default 10)
  # [allow_private_hosts]        reach private addresses too (tests, a lab; default +false+)
  # [blocked_domains]            domains nothing is taken from or delivered to
  # [inbox_requests_per_minute]  requests one domain may make to the inboxes in a minute (default 300)
  # [posts_per_author_per_hour]  posts kept from one remote author in an hour (default 20)
  # [key_sealer]                 what seals the private keys at rest
  #                              (HailingFrequencies::KeySealer: +seal+ and +open+);
  #                              default a KeySealer on the app's +secret_key_base+
  # [on_inbound]                 called with each new HailingFrequencies::Inbound (in a job)
  # [on_delete]                  called with a HailingFrequencies::Inbound its author deleted (in a job)
  # [on_follow]                  called with a new HailingFrequencies::Follower
  # [webfinger_fallback]         called with the +resource+ and the request's host when no
  #                              actor of the engine has it: a JRD Hash, or +nil+ for 404 (another
  #                              engine's actors on the same domain)
  # [software]                   the NodeInfo +name+ and +version+ of the server
  # [hashtag_url]                the page of a hashtag, with <tt>%{tag}</tt> in it, or +nil+
  class Configuration
    # The attributes above.
    attr_accessor :domains, :mount_path, :user_agent, :timeout, :allow_private_hosts, :blocked_domains,
                  :inbox_requests_per_minute, :posts_per_author_per_hour, :on_inbound, :on_delete,
                  :on_follow, :webfinger_fallback, :software, :hashtag_url
    # The key sealer (see the class comment).
    attr_writer :key_sealer

    # A configuration with the defaults.
    def initialize
      @domains = {}
      @mount_path = "/fedi"
      @user_agent = "HailingFrequencies/#{VERSION}"
      @timeout = 10
      @allow_private_hosts = false
      @blocked_domains = []
      @inbox_requests_per_minute = 300
      @posts_per_author_per_hour = 20
      @software = { name: "hailing-frequencies", version: VERSION }
    end

    # The key sealer: the one set, else a KeySealer on the app's
    # +secret_key_base+.
    def key_sealer = @key_sealer ||= KeySealer.from_rails

    # The base URL of +domain+ without a trailing slash. Raises
    # HailingFrequencies::Error for a domain that is not in #domains.
    def base_url(domain)
      url = domains[domain.to_s.downcase] or raise Error, "the domain #{domain} is not configured"
      url.to_s.chomp("/")
    end

    # Whether +domain+ is one of #domains.
    def domain?(domain) = domains.key?(domain.to_s.downcase)

    # +path+ under #mount_path, as the engine's routes answer it.
    def path(path) = "#{mount_path}#{path}"

    # The URL of +path+ under #mount_path on +domain+.
    def url(domain, path) = "#{base_url(domain)}#{mount_path}#{path}"

    # The domain of the local address +url+ (one of #domains whose base URL
    # it starts with), or +nil+.
    def local_domain(url)
      text = url.to_s
      domains.keys.find { |domain| text.start_with?("#{base_url(domain)}#{mount_path}/") }
    end
  end
end
