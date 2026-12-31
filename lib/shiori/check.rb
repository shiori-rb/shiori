# frozen_string_literal: true

module Shiori
  # Finds problems that do not stop a build: broken internal links, and texts
  # that search engines and screen readers need. Drafts are included.
  class Check
    # The source is a file, or "layouts" when the layouts and partials cause it.
    # A suggestion can stay as it is: the site works without following it.
    Problem = Data.define(:source, :message, :suggestion) do
      def initialize(source:, message:, suggestion: false) = super
      def to_s = "#{source}: #{message}"
    end

    # Search engines cut longer texts at about these lengths.
    TITLE_LIMIT = 60
    DESCRIPTION_LIMIT = 160

    # Checks a new build, and leaves the published one as it is.
    def self.call(root) = Build.temporary(root) { |stage, site| new(stage, site).problems }

    def initialize(stage, site)
      @stage = stage
      @links = Links.new(site.url)
      @documents = site.documents
      @paths = published_paths
    end

    def problems = (@documents.flat_map { |document| check_document(document) } + check_layouts).uniq

    private

    # The exact paths, because hosts treat /About/ and /about/ as different.
    def published_paths
      files = Dir.glob("**/*", base: @stage).select { |name| @stage.join(name).file? }
      redirects = @stage.join(Redirects::FILE)
      old = redirects.file? ? Redirects.parse(redirects.read(encoding: "UTF-8")).keys : []
      (files.map { |name| "/#{name.sub(%r{(\A|/)index\.html\z}, '')}" } + old).to_set { |path| Links.normalize(path) }
    end

    def check_document(document)
      html = document.html.to_s
      messages = missing_texts(document) + check_images(html) + broken_links(html, document.url)
      messages += draft_links(html, document.url) unless document.draft?
      messages.map { |message| Problem.new(document.source, message) } +
        long_texts(document).map { |message| Problem.new(document.source, message, true) }
    end

    # Pages can have all of their content in a layout.
    def missing_texts(document)
      [
        ("text is missing" if document.post? && document.html.to_s.strip.empty?),
        ("description is missing" if document.description.to_s.strip.empty?)
      ].compact
    end

    def long_texts(document)
      [
        too_long("title", document.title, TITLE_LIMIT),
        too_long("description", document.description.to_s.strip, DESCRIPTION_LIMIT)
      ].compact
    end

    def too_long(name, text, limit)
      "#{name} has #{text.length} characters; search engines cut it at about #{limit}" if text.length > limit
    end

    def check_images(html)
      images = html.scan(Links::TAG).grep(/\A<img\s/i).grep_v(/\salt="[^"]*\S[^"]*"/i)
      images.map { |tag| "image #{tag[/\ssrc="([^"]*)"/i, 1]} has no alt text" }
    end

    # Links outside the documents come from layouts and partials.
    def check_layouts
      own = @documents.to_h { |document| [document.url, document.html.to_s] }
      Dir.glob("{**/index,404}.html", base: @stage).sort.flat_map do |name|
        url = "/#{name.delete_suffix('index.html')}"
        messages = broken_links(@stage.join(name).read(encoding: "UTF-8"), url)
        (messages - broken_links(own.fetch(url, ""), url)).map { |message| Problem.new("layouts", message) }
      end
    end

    def broken_links(html, url)
      @links.in(html, url).reject { |_, path| @paths.include?(path) }.map { |link, _| "#{link} is not in the site" }
    end

    def draft_links(html, url)
      drafts = @documents.select(&:draft?).map { |document| Links.normalize(document.url) }
      @links.in(html, url).select { |_, path| drafts.include?(path) }.map { |link, _| "#{link} is a draft" }
    end
  end
end
