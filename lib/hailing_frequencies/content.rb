# frozen_string_literal: true

require "erb"
require "loofah"

module HailingFrequencies
  # The text of posts, both ways: the HTML a post is sent as, from plain
  # text with addresses, hashtags and mentions as links (::html), and the
  # plain text of a post that came in (::plain).
  #
  #   HailingFrequencies::Content.html("Hi @ada@example.org, see #retro https://x.org")
  #   HailingFrequencies::Content.plain("<p>Hi<br>there</p>")   # => "Hi\nthere"
  module Content
    # An address in a text.
    URL = %r{https?://[^\s<>"]+}

    # A mention in a text: <tt>@user@domain</tt>.
    MENTION = /(?<![\w@])@([\w.-]+)@([a-z0-9-]+(?:\.[a-z0-9-]+)+)/i

    # A hashtag in a text.
    HASHTAG = /(?<![\w&#])#(\p{Alpha}[\p{Alnum}_]*)/

    # How long a plain text may be by default.
    TEXT_LENGTH = 5000

    module_function

    # Returns the HTML of the plain +text+: a paragraph a block of lines, a
    # <tt><br></tt> a line break, escaped, addresses as links, mentions as
    # links to +mentions+ (a Hash of <tt>user@domain</tt> to the actor's
    # page) and hashtags as links to Configuration#hashtag_url when it is set.
    def html(text, mentions: {})
      blocks = text.to_s.strip.split(/\n{2,}/).map(&:strip).reject(&:empty?)
      blocks.map { |block| "<p>#{block.lines.map { |line| linkify(line.chomp, mentions) }.join('<br>')}</p>" }.join
    end

    # Returns the plain text of the HTML +html+: paragraphs and line breaks
    # kept as new lines, tags dropped, entities decoded, cut to +length+.
    def plain(html, length: TEXT_LENGTH)
      text = html.to_s.gsub(%r{<br\s*/?>}i, "\n").gsub(%r{</p>\s*}i, "\n\n")
      text = Loofah.fragment(text).text(encode_special_chars: false)
      text = text.gsub(/[ \t]+\n/, "\n").gsub(/\n{3,}/, "\n\n").strip
      text.length > length ? "#{text[0, length - 1]}…" : text
    end

    # Returns the HTML +html+ of a post that came in, made safe to show: only
    # paragraphs, line breaks, links and spans kept.
    def safe(html) = Loofah.fragment(html.to_s).scrub!(:prune).to_s

    # Returns the mentions of +text+ (<tt>user@domain</tt>, lowercase), in order, once each.
    def mentions(text) = text.to_s.scan(MENTION).map { |user, domain| "#{user}@#{domain}".downcase }.uniq

    # Returns the hashtags of +text+ (without the <tt>#</tt>), in order, once each.
    def hashtags(text) = text.to_s.scan(HASHTAG).flatten.uniq

    # Returns +text+ cut to +length+ characters on a word boundary, with an
    # ellipsis when cut.
    def summary(text, length = 300)
      flat = text.to_s.gsub(/\s+/, " ").strip
      flat.length > length ? "#{flat[0, length - 1].sub(/\s+\S*\z/, '')}…" : flat
    end

    # Returns the page of the hashtag +tag+, or +nil+ without a
    # Configuration#hashtag_url.
    def hashtag_href(tag)
      template = HailingFrequencies.config.hashtag_url
      template && format(template, tag: ERB::Util.url_encode(tag.to_s.downcase))
    end

    # Returns the line +line+ escaped, with its addresses, mentions and hashtags as links.
    def linkify(line, mentions)
      line.split(/(#{URL})/o).map.with_index do |part, index|
        next link(part, part, rel: "nofollow noopener") if index.odd?

        ERB::Util.html_escape(part).gsub(MENTION) { mention_link(Regexp.last_match, mentions) }.gsub(HASHTAG) { hashtag_link(Regexp.last_match(1)) }
      end.join
    end

    # Returns the link of a mention +match+ (of MENTION), or its text when it is not in +mentions+.
    def mention_link(match, mentions)
      href = mentions["#{match[1]}@#{match[2]}".downcase]
      return match[0] unless href

      %(<span class="h-card"><a href="#{ERB::Util.html_escape(href)}" class="u-url mention">@<span>#{match[1]}</span></a></span>)
    end

    # Returns the link of the hashtag +tag+, or <tt>#tag</tt> without a page for it.
    def hashtag_link(tag)
      href = hashtag_href(tag)
      href ? %(<a href="#{ERB::Util.html_escape(href)}" class="mention hashtag" rel="tag">#<span>#{tag}</span></a>) : "##{tag}"
    end

    # Returns a link to +href+ with the text +text+.
    def link(href, text, rel:)
      %(<a href="#{ERB::Util.html_escape(href)}" rel="#{rel}" target="_blank">#{ERB::Util.html_escape(text)}</a>)
    end
  end
end
