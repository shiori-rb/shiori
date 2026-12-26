# frozen_string_literal: true

require "cgi"

module Shiori
  # Numbers about the content of one post or page.
  class Stats
    WORDS_PER_MINUTE = 200

    def initialize(document, site_url)
      @html = document.html.to_s
      @url = document.url
      @links = Links.new(site_url)
    end

    def words = CGI.unescapeHTML(@html.gsub(/<[^>]*>/, " ")).scan(/[[:alnum:]]+(?:['’.-][[:alnum:]]+)*/).size
    def minutes = (words / WORDS_PER_MINUTE.to_f).ceil
    def images = @html.scan(/<img\s/i).size
    def internal_links = internal(anchors).size
    def external_links = anchors.grep(%r{\shref="(?:https?:)?//}i).size - internal(anchors.grep(/\shref="http/i)).size

    private

    def anchors = @html.scan(Links::TAG).grep(/\A<a\s/i)

    # One at a time, because Links counts a repeated address only once.
    def internal(tags) = tags.flat_map { |tag| @links.in(tag, @url) }
  end
end
