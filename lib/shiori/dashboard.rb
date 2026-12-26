# frozen_string_literal: true

require "erb"
require "ipaddr"
require "rack/utils"

module Shiori
  # Read-only pages about the site, shown by the preview server and never
  # published: posts, pages, assets, and the problems that Check finds.
  class Dashboard
    PATH = "/_shiori/"
    HEADERS = {
      "content-type" => "text/html; charset=utf-8", "cache-control" => "no-store", "x-content-type-options" => "nosniff"
    }.freeze
    SECTIONS = [PATH, *%w[posts pages assets].map { |name| "#{PATH}#{name}/" }].freeze

    # Compiled once. In these templates, <%= %> escapes and <%== %> does not.
    TEMPLATES = Dir.glob(File.join(__dir__, "dashboard/*.html.erb")).to_h do |file|
      code = Erubi::Engine.new(File.read(file, encoding: "UTF-8"), escape: true, escapefunc: "::Erubi.h").src
      [File.basename(file, ".html.erb"), [code, file]]
    end.freeze

    # The object that the templates run in.
    View = Struct.new(:site, :problems, :assets, :drafts, :command) do
      def page(name, title: nil, section: nil, **)
        render("layout", title:, section:, content: render(name, title:, **))
      end

      def render(name, **locals)
        code, file = TEMPLATES.fetch(name)
        scope = binding
        locals.each { |key, value| scope.local_variable_set(key, value) }
        scope.eval(code, file)
      end

      def documents = site.documents
      def pages = documents.reject(&:post?)
      def problems_in(document) = problems.select { |problem| problem.source == document.source }
      def previewed?(document) = drafts || !document.draft?
      def path_to(document) = PATH + ERB::Util.url_encode(document.source).gsub("%2F", "/")
      def count(number, word) = "#{number} #{word}#{'s' unless number == 1}"

      def size(bytes)
        return "#{bytes} B" if bytes < 1000

        bytes < 1_000_000 ? "#{(bytes / 1000.0).round} KB" : "#{(bytes / 1_000_000.0).round(1)} MB"
      end
    end

    # Wraps the app that serves the site. "drafts" is whether that app has them.
    def initialize(app, root, drafts: false)
      @app = app
      @root = root
      @drafts = drafts
    end

    def call(env)
      path = env["PATH_INFO"]
      return @app.call(env) unless %w[GET HEAD].include?(env["REQUEST_METHOD"]) && "#{path}/".start_with?(PATH)
      # It shows drafts and file names, so other computers cannot open it.
      return [403, HEADERS, ["The dashboard is only available on this computer\n"]] unless local?(env)
      return [302, HEADERS.merge("location" => "#{path}/"), []] if SECTIONS.include?("#{path}/")

      status, html = answer(Rack::Utils.unescape_path(path.delete_prefix(PATH)))
      [status, HEADERS, env["REQUEST_METHOD"] == "HEAD" ? [] : [html]]
    end

    private

    def local?(env) = IPAddr.new(env["REMOTE_ADDR"].to_s).loopback?

    # Builds the site on every request, so reloading always shows the current files.
    def answer(path)
      view = Build.temporary(@root) do |stage, site|
        View.new(site, Check.new(stage, site).problems, Asset.list(@root, stage, site), @drafts, command)
      end
      html = page(view, path)
      html ? [200, html] : [404, view.page("missing", title: "Not found")]
    rescue Error => e
      [500, View.new.page("error", title: "Error", error: e.message)]
    end

    # Sites with a Gemfile run the version of Shiori that it chooses.
    def command = @root.join("Gemfile").file? ? "bundle exec shiori" : "shiori"

    def page(view, path)
      case path
      when "" then view.page("home", section: "Home")
      when "posts/" then view.page("documents", title: "Posts", section: "Posts", listed: view.site.posts)
      when "pages/" then view.page("documents", title: "Pages", section: "Pages", listed: view.pages)
      when "assets/" then view.page("assets", title: "Assets", section: "Assets")
      else document_page(view, path)
      end
    end

    def document_page(view, source)
      document = view.documents.find { |item| item.source == source }
      return unless document

      view.page("document", title: document.title, section: document.post? ? "Posts" : "Pages", document:)
    end
  end
end
