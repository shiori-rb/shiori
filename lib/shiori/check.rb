# frozen_string_literal: true

require "cgi"
require "pathname"
require "tmpdir"
require "uri"

module Shiori
  # Finds problems that do not stop a build: broken internal links, and texts
  # that search engines and screen readers need. Drafts are included.
  class Check
    # Search engines cut longer texts at about these lengths.
    TITLE_LIMIT = 60
    DESCRIPTION_LIMIT = 160

    TAG = /<[a-z][^>]*>/i
    LINK = /\s(?:href|src)="([^"]*)"/i

    # Returns one message for each problem.
    def self.call(root) = new(root).call

    def initialize(root)
      @root = root
    end

    # Checks a complete build in a temporary directory, so dist/ stays as it is.
    def call
      Dir.mktmpdir("shiori-check-") do |dir|
        @stage = Pathname(dir)
        @site = Build.new(@root, drafts: true).generate(@stage)
        @documents = @site.posts + @site.pages
        @paths = published_paths
        (@documents.flat_map { |document| check_document(document) } + check_layouts).uniq
      end
    end

    private

    # The exact paths, because hosts treat /About/ and /about/ as different.
    def published_paths
      files = Dir.glob("**/*", base: @stage).select { |name| @stage.join(name).file? }
      redirects = @stage.join(Redirects::FILE)
      old = redirects.file? ? Redirects.parse(redirects.read(encoding: "UTF-8")).keys : []
      (files.map { |name| "/#{name.sub(%r{(\A|/)index\.html\z}, '')}" } + old).to_set { |path| normalize(path) }
    end

    def check_document(document)
      html = document.html.to_s
      problems = check_texts(document) + check_images(html) + broken_links(html, document.url)
      problems += draft_links(html, document.url) unless document.draft?
      problems.map { |problem| "#{document.source}: #{problem}" }
    end

    def check_texts(document)
      description = document.description.to_s.strip
      [
        too_long("title", document.title, TITLE_LIMIT),
        ("description is missing" if description.empty?),
        too_long("description", description, DESCRIPTION_LIMIT)
      ].compact
    end

    def too_long(name, text, limit)
      "#{name} has #{text.length} characters; search engines cut it at about #{limit}" if text.length > limit
    end

    def check_images(html)
      images = html.scan(TAG).grep(/\A<img\s/i).grep_v(/\salt="[^"]*\S[^"]*"/i)
      images.map { |tag| "image #{tag[/\ssrc="([^"]*)"/i, 1]} has no alt text" }
    end

    # Links outside the documents come from layouts and partials.
    def check_layouts
      own = @documents.to_h { |document| [document.url, document.html.to_s] }
      Dir.glob("**/index.html", base: @stage).sort.flat_map do |name|
        url = "/#{name.delete_suffix('index.html')}"
        problems = broken_links(@stage.join(name).read(encoding: "UTF-8"), url)
        (problems - broken_links(own.fetch(url, ""), url)).map { |problem| "layouts: #{problem}" }
      end
    end

    def broken_links(html, url)
      links(html, url).reject { |_, path| @paths.include?(path) }.map { |link, _| "#{link} is not in the site" }
    end

    def draft_links(html, url)
      drafts = @documents.select(&:draft?).map { |document| normalize(document.url) }
      links(html, url).select { |_, path| drafts.include?(path) }.map { |link, _| "#{link} is a draft" }
    end

    # Pairs each internal link with its complete path.
    def links(html, url)
      found = html.scan(TAG).flat_map { |tag| tag.scan(LINK).flatten }.uniq
      found.map { |link| CGI.unescapeHTML(link) }.filter_map do |link|
        path = internal_path(link)
        [link, normalize(Pathname(url).join(decode(path)).to_s)] if path
      end
    end

    # Returns nil for links to other sites, and for others such as mailto.
    def internal_path(link)
      own = %r{\A#{Regexp.escape(@site.url)}(?=[/?#]|\z)} if @site.url
      path = own ? link.sub(own, "") : link
      path[/\A[^?#]*/] unless path.match?(%r{\A(?:[a-z][a-z0-9+.-]*:|//)}i)
    end

    def decode(path)
      URI.decode_uri_component(path)
    rescue ArgumentError
      path
    end

    def normalize(path) = Pathname(path).cleanpath.to_s.unicode_normalize
  end
end
