# frozen_string_literal: true

require "cgi"
require "pathname"
require "uri"

module Shiori
  # Reads the internal links and images in HTML.
  class Links
    TAG = /<[a-z][^>]*>/i
    LINK = /\s(?:href|src)="([^"]*)"/i

    # One form for each path, so /about, /about/, and /a/../about/ are equal.
    def self.normalize(path) = Pathname(path).cleanpath.to_s.unicode_normalize

    def initialize(site_url)
      @own = %r{\A#{Regexp.escape(site_url)}(?=[/?#]|\z)} if site_url
    end

    # Pairs each internal link, as written, with its complete path. The URL is
    # the page's own, for relative links.
    def in(html, url)
      found = html.scan(TAG).flat_map { |tag| tag.scan(LINK).flatten }.uniq
      found.map { |link| CGI.unescapeHTML(link) }.filter_map do |link|
        path = internal_path(link)
        [link, self.class.normalize(Pathname(url).join(decode(path)).to_s)] if path
      end
    end

    private

    # Returns nil for links to other sites, and for others such as mailto.
    def internal_path(link)
      path = @own ? link.sub(@own, "") : link
      path[/\A[^?#]*/] unless path.match?(%r{\A(?:[a-z][a-z0-9+.-]*:|//)}i)
    end

    def decode(path)
      URI.decode_uri_component(path)
    rescue ArgumentError
      path
    end
  end
end
