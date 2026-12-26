# frozen_string_literal: true

require "ipaddr"

module Shiori
  # A read-only page about the site, shown by the preview server and never
  # published: posts, pages, assets, and the problems that Check finds.
  class Dashboard
    PATH = "/_shiori/"
    HEADERS = {
      "content-type" => "text/html; charset=utf-8", "cache-control" => "no-store", "x-content-type-options" => "nosniff"
    }.freeze

    TEMPLATE = File.join(__dir__, "dashboard.html.erb")
    CODE = Template::Engine.new(File.read(TEMPLATE, encoding: "UTF-8"), escape: true, escapefunc: "::Erubi.h").src

    # The object that the page's template runs in.
    View = Struct.new(:site, :problems, :assets, :drafts, :error) do
      def render = instance_eval(CODE, TEMPLATE)
      def problems_in(source) = problems.count { |problem| problem.source == source }
      def previewed?(document) = drafts || !document.draft?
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
      return @app.call(env) unless %w[GET HEAD].include?(env["REQUEST_METHOD"]) && "#{path.chomp('/')}/" == PATH
      # It shows drafts and file names, so other computers cannot open it.
      return [403, HEADERS, ["The dashboard is only available on this computer\n"]] unless local?(env)
      return [302, HEADERS.merge("location" => PATH), []] unless path == PATH

      status, html = page
      [status, HEADERS, env["REQUEST_METHOD"] == "HEAD" ? [] : [html]]
    end

    private

    def local?(env) = IPAddr.new(env["REMOTE_ADDR"].to_s).loopback?

    # Builds the site on every request, so reloading always shows the current files.
    def page
      view = Build.temporary(@root) do |stage, site|
        problems = Check.new(stage, site).problems
        View.new(site:, problems:, assets: Asset.list(@root, stage, site), drafts: @drafts)
      end
      [200, view.render]
    rescue Error => e
      [500, View.new(error: e.message).render]
    end
  end
end
