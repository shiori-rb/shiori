# frozen_string_literal: true

require "fileutils"
require "pathname"
require "tmpdir"

module Shiori
  # Generates the complete site. Every build starts from scratch.
  class Build
    LAYOUT = "layouts/application.html.erb"
    HOME = "layouts/home.html.erb"

    # Returns the Output that was published: the site's own, unless another is given.
    def self.call(root, drafts: false, output: nil) = new(root, drafts:).call(output)

    # Builds in a temporary directory, with drafts. Yields it and the Site.
    def self.temporary(root)
      Dir.mktmpdir("shiori-") do |directory|
        stage = Pathname(directory)
        yield stage, new(root, drafts: true).generate(stage)
      end
    end

    def initialize(root, drafts: false)
      @root = Pathname(root).realpath
      @config = Config.load(@root)
      @drafts = drafts
    end

    def call(output = nil)
      output ||= Output.new(@root, @config.destination)
      output.publish { |stage| generate(stage) }
      output
    end

    # Fills an empty directory with the site and returns the Site.
    def generate(stage)
      @stage = stage
      @routes = Routes.new
      @pages = []
      @site = Site.new(@root, @config, drafts: @drafts)
      @template = Template.new(@root, @site)

      copy("public", to: ".")
      copy("assets", to: "assets", except: [Stylesheet::SOURCE])
      check_image(@site.image, Config::FILE)
      @site.documents.each { |document| write_document(document) }
      write_home
      write_stylesheet
      write_feed
      write_sitemap
      write_redirects
      @site
    end

    private

    def write_document(document)
      layout = "layouts/#{document.layout}.html.erb"
      raise Error, "#{document.source}: #{layout} not found" unless @template.exist?(layout)

      content = @template.render(layout, document.kind => document)
      check_image(document.image, document.source)
      write_html(document.url, document.source, content, document)
    end

    # The home layout is optional, so a page named "index" can take its place.
    def write_home
      return unless @template.exist?(HOME)

      write_html("/", HOME, @template.render(HOME))
    end

    # The home layout has no document, so its title is nil.
    def write_html(url, source, content, document = nil)
      html = @template.render(
        LAYOUT,
        content:,
        title: document&.title,
        description: (document || @site).description,
        seo_tags: SEOTags.new(@site, path: url, document:).to_html
      )
      path = url.delete_prefix("/")
      target(url.end_with?("/") ? "#{path}index.html" : path, source).write(html)
      @pages << url unless document&.not_found?
    end

    # A broken image would only be noticed when someone shares the link.
    def check_image(image, source)
      return if image.nil? || image.match?(%r{\Ahttps?://}) || (image.start_with?("/") && @routes.include?(image))

      raise Error, "#{source}: image #{image} is not in the site"
    end

    def write_stylesheet
      stylesheet = Stylesheet.new(@root)
      return unless stylesheet.exist?

      target(Stylesheet::SOURCE, Stylesheet::SOURCE)
      stylesheet.compile(@stage)
    end

    # Needs complete addresses, like the sitemap. The author's own file wins too.
    def write_feed
      return if @site.url.nil? || @routes.include?("/#{Feed::FILE}")

      target(Feed::FILE, "generated feed").write(Feed.new(@site).generate)
    end

    # Addresses in a sitemap must be complete. The author's own file wins.
    def write_sitemap
      return if @site.url.nil? || @routes.include?("/#{Sitemap::FILE}")

      target(Sitemap::FILE, "generated sitemap").write(Sitemap.generate(@site.url, @pages))
    end

    # Runs last, when every page that a redirect can lead to is known.
    def write_redirects
      redirects = Redirects.new(@routes)
      @config.redirects.each { |from, to| redirects.add(from, to, Config::FILE) }
      @site.documents.each do |document|
        document.redirect_from.each { |from| redirects.add(from, document.url, document.source) }
      end
      return unless redirects.any?

      text = redirects.generate
      target(Redirects::FILE, "generated redirects").write(text)
    end

    def copy(directory, to:, except: [])
      Dir.glob("**/*", File::FNM_DOTMATCH, base: @root.join(directory)).sort.each do |name|
        source = File.join(directory, name)
        next if except.include?(source) || name.end_with?(".DS_Store") || !@root.join(source).file?

        FileUtils.cp(@root.join(source), target(File.join(to, name).delete_prefix("./"), source))
      end
    end

    def target(path, source)
      @stage.join(@routes.claim(path, source)).tap { |file| file.dirname.mkpath }
    end
  end
end
