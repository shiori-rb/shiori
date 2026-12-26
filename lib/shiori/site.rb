# frozen_string_literal: true

module Shiori
  # The site's settings and published content, as templates see them.
  class Site
    attr_reader :posts, :pages

    def initialize(root, config, drafts: false)
      @root = root
      @config = config
      @drafts = drafts
      @posts = load(:post, "content/posts").sort_by { |post| [-post.date.jd, post.slug] }
      @pages = load(:page, "content/pages")
    end

    def title = @config.title
    def description = @config.description
    def url = @config.url
    def author = @config.author
    def image = @config.image
    def language = @config.language

    private

    def load(kind, directory)
      sources = Dir.glob("#{directory}/**/*.md", base: @root).sort
      reject_nested(sources, directory) if kind == :page

      documents = sources.map { |source| Document.load(@root, source, kind, permalink: @config.permalink) }
      @drafts ? documents : documents.reject(&:draft?)
    end

    # Folders only organize posts. In pages, they would look like part of the URL.
    def reject_nested(sources, directory)
      nested = sources.find { |source| File.dirname(source) != directory }
      raise Error, "#{nested}: pages cannot be in subdirectories" if nested
    end
  end
end
