# frozen_string_literal: true

require "commonmarker"
require "date"
require "yaml"

module Shiori
  # One Markdown file: a post or a page.
  class Document
    FRONT_MATTER = /\A---[ \t]*\r?\n(?<yaml>.*?)^---[ \t]*(?:\r?\n|\z)/m
    SLUG = /\A[a-z0-9][a-z0-9._-]*\z/i
    MARKDOWN = {
      # Site files are trusted, so HTML embedded in Markdown is kept.
      render: { unsafe: true },
      extension: { autolink: true, footnotes: true, strikethrough: true, table: true, tasklist: true }
    }.freeze

    # An image alone in its paragraph, with a title: ![Alt](/a.jpg "Caption").
    CAPTIONED = %r{<p>(?<image><img [^>]*?) title="(?<caption>[^"]*)" /></p>}

    attr_reader :source, :kind, :title, :date, :slug, :description, :layout, :redirect_from, :image

    def self.load(root, source, kind, **)
      new(source:, kind:, text: SourceFile.read(root.join(source), source), **)
    end

    def initialize(source:, kind:, text:, permalink: Permalink.new(Permalink::DEFAULT))
      @permalink = permalink
      @source = source
      @kind = kind
      front_matter, @body = split(text)
      assign(front_matter)
    end

    def draft? = @draft
    def post? = kind == :post

    # Hosts show /404.html for addresses that do not exist.
    def not_found? = !post? && slug == "404"

    # The page named "index" is the home page.
    def url
      return @permalink.url_for(self) if post?
      return "/404.html" if not_found?

      slug == "index" ? "/" : "/#{slug}/"
    end

    def html
      @html ||= begin
        html = Commonmarker.to_html(@body, options: MARKDOWN, plugins: { syntax_highlighter: nil })
        SafeHTML.new(html.gsub(CAPTIONED, '<figure>\k<image> /><figcaption>\k<caption></figcaption></figure>'))
      end
    end

    private

    def split(text)
      match = FRONT_MATTER.match(text) or fail_with("front matter between --- lines is required")
      data = YAML.safe_load(match[:yaml], permitted_classes: [Date])
      fail_with("front matter must be a mapping") unless data.is_a?(Hash)
      [data, match.post_match]
    rescue Psych::DisallowedClass => e
      # YAML turns a date with a time into a Time in the machine's time zone.
      fail_with(e.message.include?("Time") ? "dates must use YYYY-MM-DD, without a time" : e.message)
    rescue Psych::Exception => e
      fail_with(e.message)
    end

    def assign(data)
      @title = data["title"].to_s.strip
      @description = data["description"]
      @slug = (data["slug"] || File.basename(source, ".md")).to_s
      @date = parse_date(data["date"])
      @draft = data.fetch("draft", false)
      @layout = (data["layout"] || kind).to_s
      @image = data["image"]
      @redirect_from = Array(data["redirect_from"])
      validate
    end

    def validate
      fail_with("title is required") if title.empty?
      fail_with("date is required") if post? && date.nil?
      fail_with("invalid slug #{slug.inspect}; use letters, digits, '-', '_', and '.'") unless SLUG.match?(slug)
      validate_options
    end

    def validate_options
      fail_with("draft must be true or false") unless [true, false].include?(@draft)
      fail_with("image must be a path or an address") unless image.nil? || image.is_a?(String)
      fail_with("redirect_from must be a path or a list of paths") unless redirect_from.all?(String)
      fail_with("invalid layout #{layout.inspect}") unless SLUG.match?(layout)
    end

    def parse_date(value)
      return value if value.nil? || value.is_a?(Date)

      Date.strptime(value.to_s, "%Y-%m-%d")
    rescue Date::Error
      fail_with("dates must use YYYY-MM-DD")
    end

    def fail_with(message) = raise(Error, "#{source}: #{message}")
  end
end
