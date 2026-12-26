# frozen_string_literal: true

require "erb"

module Shiori
  # A file that is published as is, and where the site uses it.
  Asset = Data.define(:source, :url, :size, :uses) do
    # Lists the files in public/ and assets/ of a site built in the stage directory.
    def self.list(root, stage, site)
      names = Dir.glob("{public,assets}/**/*", base: root).sort.select { |name| root.join(name).file? }
      uses = document_uses(site)
      text = site_text(root, stage)
      (names - [Stylesheet::SOURCE]).map do |name|
        path = "/#{name.delete_prefix('public/')}"
        found = uses.fetch(Links.normalize(path), [])
        found = ["layouts or styles"] if found.empty? && mentioned?(text, File.basename(name))
        new(source: name, url: ERB::Util.url_encode(path).gsub("%2F", "/"), size: root.join(name).size, uses: found)
      end
    end

    # Maps each path to the posts and pages that link to it or show it.
    def self.document_uses(site)
      links = Links.new(site.url)
      (site.posts + site.pages).each_with_object({}) do |document, uses|
        paths = links.in(document.html.to_s, document.url).map(&:last)
        paths |= [Links.normalize(document.image)] if document.image
        paths.uniq.each { |path| (uses[path] ||= []) << document.source }
      end
    end

    # Includes the source stylesheet, because its imports are gone once compiled.
    def self.site_text(root, stage)
      files = Dir.glob("**/*.{html,css,js,json,xml,webmanifest}", base: stage).map { |name| stage.join(name) }
      files << root.join(Stylesheet::SOURCE) if root.join(Stylesheet::SOURCE).file?
      files.map { |file| file.read(encoding: "UTF-8").scrub }.join("\n")
    end

    # A name anywhere in the site counts, so a file in use is never called unused.
    def self.mentioned?(text, name) = text.include?(name) || text.include?(ERB::Util.url_encode(name))
    private_class_method :document_uses, :site_text, :mentioned?

    def image? = url.match?(/\.(?:avif|gif|jpe?g|png|svg|webp)\z/i)
    def large? = size > 500_000

    # Browsers and hosts ask for files such as /favicon.ico by themselves.
    def unused? = uses.empty? && url.count("/") > 1 && !url.start_with?("/.")

    # Files in assets/ belong to the design, not to posts.
    def for_posts? = source.start_with?("public/") && url.count("/") > 1

    # An empty description, so that the checks ask for one.
    def markdown = image? ? "![](#{url})" : "[#{File.basename(source)}](#{url})"
  end
end
