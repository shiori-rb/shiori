# frozen_string_literal: true

require "date"
require "json"

module Shiori
  # Creates the Markdown file for a new post or page.
  class NewDocument
    DIRECTORIES = { post: "content/posts", page: "content/pages" }.freeze

    # Returns the path of the new file, relative to the site.
    def self.create(root, kind, title, slug: nil) = new(root, kind, title, slug).create

    def initialize(root, kind, title, slug)
      @root = root
      @kind = kind
      # Arguments arrive in the locale's encoding, but terminals send UTF-8.
      @title = title.dup.force_encoding(Encoding::UTF_8)
      raise Error, "the title is not valid UTF-8" unless @title.valid_encoding?

      @slug = slug || slugify(@title)
      raise Error, invalid_slug unless Document::SLUG.match?(@slug)
    end

    def create
      Config.load(@root) # Fails outside a site.
      existing = Dir.glob("#{directory}/**/#{@slug}.md", base: @root).first
      raise Error, "#{existing} already exists" if existing

      path = [directory, (Date.today.year if @kind == :post), "#{@slug}.md"].compact.join("/")
      @root.join(path).dirname.mkpath
      # "x" never overwrites an existing file.
      File.open(@root.join(path), "wx") { |file| file.write(front_matter) }
      path
    rescue Errno::EEXIST
      raise Error, "#{path} already exists"
    end

    private

    def directory = DIRECTORIES.fetch(@kind)

    # Posts start as drafts, so an unfinished text is never published by accident.
    # A JSON string is also a valid YAML string, whatever the title has.
    def front_matter
      date = "date: #{Date.today.iso8601}\n" if @kind == :post
      draft = "draft: true\n" if @kind == :post
      "---\ntitle: #{@title.to_json}\n#{date}description:\n#{draft}---\n\n"
    end

    # "Olá, Mundo!" becomes "ola-mundo".
    def slugify(text)
      text.unicode_normalize(:nfkd).gsub(/\p{Mn}|['’]/, "").downcase.gsub(/[^a-z0-9]+/, "-").gsub(/\A-|-\z/, "")
    end

    def invalid_slug
      return "cannot make a URL from the title #{@title.inspect}; choose one with --slug" if @slug.empty?

      "invalid slug #{@slug.inspect}; use letters, digits, '-', '_', and '.'"
    end
  end
end
