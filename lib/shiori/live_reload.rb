# frozen_string_literal: true

require "json"

module Shiori
  # Keeps the pages open in the browser up to date with the preview: they reload
  # after each build, and show the error when a build fails.
  class LiveReload
    PATH = "/_shiori/status"
    HEADERS = { "content-type" => "application/json", "cache-control" => "no-store" }.freeze
    SCRIPT = File.read(File.join(__dir__, "live_reload.js"), encoding: "UTF-8").freeze

    # Wraps the app that answers requests. "site" is the StaticApp with the builds.
    def initialize(app, site)
      @app = app
      @site = site
    end

    def call(env)
      return [200, HEADERS, [JSON.generate(version: @site.version, error: @site.failure)]] if env["PATH_INFO"] == PATH

      # Read before the page, so a build that ends in between still reloads it.
      version = @site.version
      status, headers, body = @app.call(env)
      return [status, headers, body] unless headers["content-type"].to_s.start_with?("text/html") && body.any?

      [status, headers, [*body, "<script data-version=\"#{version}\">#{SCRIPT}</script>"]]
    end
  end
end
