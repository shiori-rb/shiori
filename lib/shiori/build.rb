# frozen_string_literal: true

require "fileutils"
require "pathname"

module Shiori
  # Generates the complete site. Every build starts from scratch.
  class Build
    LAYOUT = "layouts/application.html.erb"
    HOME = "layouts/home.html.erb"

    # Returns the Output that was published.
    def self.call(root, drafts: false) = new(root, drafts:).call

    def initialize(root, drafts: false)
      @root = Pathname(root).realpath
      @config = Config.load(@root)
      @drafts = drafts
    end

    def call
      Output.new(@root, @config.destination).tap do |output|
        output.publish { |stage| generate(stage) }
      end
    end

    private

    def generate(stage)
      @stage = stage
      @routes = Routes.new
      @site = Site.new(@root, @config, drafts: @drafts)
      @template = Template.new(@root, @site)

      copy("public", to: ".")
      copy("assets", to: "assets", except: [Stylesheet::SOURCE])
      (@site.posts + @site.pages).each { |document| write_document(document) }
      write_home
      write_stylesheet
      write_redirects
    end

    def write_document(document)
      layout = "layouts/#{document.layout}.html.erb"
      raise Error, "#{document.source}: #{layout} not found" unless @template.exist?(layout)

      content = @template.render(layout, document.kind => document)
      write_html("#{document.url.delete_prefix('/')}index.html", document.source, content,
                 title: document.title, description: document.description)
    end

    # The home layout is optional, so a page named "index" can take its place.
    def write_home
      return unless @template.exist?(HOME)

      write_html("index.html", HOME, @template.render(HOME), title: nil, description: @site.description)
    end

    def write_html(path, source, content, **metadata)
      html = @template.render(LAYOUT, content:, **metadata)
      target(path, source).write(html)
    end

    def write_stylesheet
      stylesheet = Stylesheet.new(@root)
      return unless stylesheet.exist?

      target(Stylesheet::SOURCE, Stylesheet::SOURCE)
      stylesheet.compile(@stage)
    end

    # Runs last, when every page that a redirect can lead to is known.
    def write_redirects
      redirects = Redirects.new(@routes)
      @config.redirects.each { |from, to| redirects.add(from, to, Config::FILE) }
      (@site.posts + @site.pages).each do |document|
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
