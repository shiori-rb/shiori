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
    def language = @config.language

    private

    def load(kind, directory)
      sources = Dir.glob("#{directory}/**/*.md", base: @root).sort
      nested = sources.find { |source| File.dirname(source) != directory }
      raise Error, "#{nested}: subdirectories are not supported yet" if nested

      documents = sources.map { |source| Document.load(@root, source, kind, permalink: @config.permalink) }
      @drafts ? documents : documents.reject(&:draft?)
    end
  end
end
