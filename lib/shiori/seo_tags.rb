# frozen_string_literal: true

require "erubi"
require "json"

module Shiori
  # The tags that search engines and link previews read in a page's <head>.
  # Without site.url, it leaves out the ones that need a complete address.
  class SEOTags
    # The document is nil for the home layout.
    def initialize(site, path:, document: nil)
      @site = site
      @path = path
      @document = document
    end

    def to_html
      tags = open_graph.map { |property, content| tag(:meta, property:, content:) }
      tags.unshift(tag(:link, rel: "canonical", href: url)) if url
      tags << tag(:meta, name: "twitter:card", content: image ? "summary_large_image" : "summary")
      tags << structured_data if article?
      SafeHTML.new(tags.join("\n"))
    end

    private

    def article? = @document&.post?
    def title = @document&.title || @site.title
    def description = @document ? @document.description : @site.description
    def url = absolute(@path)
    def image = absolute(@document&.image || @site.image)

    def absolute(address)
      return address if address.nil? || address.start_with?("http")

      "#{@site.url}#{address}" if @site.url
    end

    def open_graph
      {
        "og:type" => article? ? "article" : "website",
        "og:site_name" => @site.title,
        "og:title" => title,
        "og:description" => description,
        "og:url" => url,
        "og:image" => image,
        "article:published_time" => (@document.date.iso8601 if article?)
      }.compact
    end

    # Describes a post in the format that search engines document: schema.org.
    def structured_data
      data = {
        "@context" => "https://schema.org",
        "@type" => "BlogPosting",
        "headline" => title,
        "description" => description,
        "datePublished" => @document.date.iso8601,
        "author" => ({ "@type" => "Person", "name" => @site.author } if @site.author),
        "url" => url,
        "image" => image
      }.compact
      # Without "<", no text can close the script element.
      %(<script type="application/ld+json">#{JSON.generate(data).gsub('<', '\\u003c')}</script>)
    end

    def tag(name, **attributes)
      "<#{name} #{attributes.map { |key, value| %(#{key}="#{Erubi.h(value)}") }.join(' ')}>"
    end
  end
end
