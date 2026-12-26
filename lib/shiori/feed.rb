# frozen_string_literal: true

require "erubi"

module Shiori
  # The latest posts for feed readers, in the Atom format.
  class Feed
    FILE = "feed.xml"
    LIMIT = 20

    # XML does not allow these characters, even when escaped.
    FORBIDDEN = /[\u0000-\u0008\u000B\u000C\u000E-\u001F\uFFFE\uFFFF]/

    def initialize(site)
      @site = site
      @posts = site.posts.first(LIMIT)
    end

    def generate
      <<~XML
        <?xml version="1.0" encoding="UTF-8"?>
        <feed xmlns="http://www.w3.org/2005/Atom" xml:lang="#{text(@site.language)}">
          <id>#{text(@site.url)}/</id>
          <title>#{text(@site.title)}</title>
          <updated>#{time(@posts.first&.date || Date.new(1970))}</updated>
          <author><name>#{text(@site.author || @site.title)}</name></author>
          <link href="#{text(@site.url)}/"/>
          <link rel="self" type="application/atom+xml" href="#{text(@site.url)}/#{FILE}"/>
        #{@posts.map { |post| entry(post) }.join}</feed>
      XML
    end

    private

    # Not indented, because spaces inside content would show up in code blocks.
    def entry(post)
      url = @site.url + post.url
      lines = [
        "<id>#{text(url)}</id>",
        "<title>#{text(post.title)}</title>",
        "<link href=\"#{text(url)}\"/>",
        "<published>#{time(post.date)}</published>",
        "<updated>#{time(post.date)}</updated>",
        ("<summary>#{text(post.description)}</summary>" if post.description),
        "<content type=\"html\">#{text(complete_urls(post.html.to_s, url))}</content>"
      ]
      "<entry>\n#{lines.compact.join("\n")}\n</entry>\n"
    end

    # Readers show posts outside the site, where a path such as /images/a.png is broken.
    def complete_urls(html, url)
      html
        .gsub(/(\s(?:href|src)=")(?=#)/, "\\1#{url}")
        .gsub(%r{(\s(?:href|src)=")(?=/(?!/))}, "\\1#{@site.url}")
    end

    def time(date) = "#{date.iso8601}T00:00:00Z"
    def text(value) = Erubi.h(value.to_s.gsub(FORBIDDEN, ""))
  end
end
