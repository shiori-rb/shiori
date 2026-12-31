# frozen_string_literal: true

require "rack/mime"
require "rack/utils"

module Shiori
  # A Rack app that serves the built site the way a static host would.
  class StaticApp
    HEADERS = { "cache-control" => "no-store", "x-content-type-options" => "nosniff" }.freeze
    TEXT = %r{\Atext/|javascript|json|xml}

    # The latest Output, or nil before the first one exists.
    attr_reader :output

    # Changes with every build that works.
    attr_reader :version

    # Why the latest build failed, or nil. It is the page shown while there is no
    # version of the site to serve.
    attr_accessor :failure

    def output=(output)
      @output = output
      @failure = nil
      @version = Process.clock_gettime(Process::CLOCK_REALTIME, :microsecond)
    end

    def call(env)
      method = env["REQUEST_METHOD"]
      return respond(405, "Method not allowed", "allow" => "GET, HEAD") unless %w[GET HEAD].include?(method)

      # Files are read whole, inside the lock, so a build cannot swap them midway.
      status, headers, body = output ? output.reading { answer(env["PATH_INFO"]) } : unavailable
      [status, headers, method == "HEAD" ? [] : body]
    end

    private

    def answer(path_info)
      return unavailable unless output.path.directory?

      path = Rack::Utils.unescape_path(path_info)
      return missing unless safe?(path)

      moved = redirects[path]
      moved ? redirect(moved) : find(path)
    end

    def find(path)
      target = output.path.join(path.sub(%r{\A/+}, ""))
      return redirect(directory_url(path)) if target.directory? && !path.end_with?("/")

      target = target.join("index.html") if path.end_with?("/")
      target.file? ? serve(200, target) : missing
    end

    # Temporary here, because browsers remember a 301 even after the site changes.
    def redirects
      file = output.path.join(Redirects::FILE)
      file.file? ? Redirects.parse(file.read(encoding: "UTF-8")) : {}
    end

    def safe?(path) = path.valid_encoding? && !path.include?("\0") && !path.split("/").include?("..")

    def directory_url(path) = "/#{Rack::Utils.escape_path(path.sub(%r{\A/+}, ''))}/"

    def redirect(location) = respond(302, "Moved to #{location}", "location" => location)

    def missing
      custom = output.path.join("404.html")
      custom.file? ? serve(404, custom) : respond(404, "Not found")
    end

    def unavailable
      message = Rack::Utils.escape_html(failure || "The site has not been built yet")
      html = "<!DOCTYPE html>\n<title>Shiori</title>\n<pre data-shiori-error>#{message}</pre>\n"
      [503, HEADERS.merge("content-type" => "text/html; charset=utf-8"), [html]]
    end

    def serve(status, file)
      type = Rack::Mime.mime_type(file.extname.downcase, "application/octet-stream")
      type += "; charset=utf-8" if TEXT.match?(type)
      [status, HEADERS.merge("content-type" => type), [file.binread]]
    end

    def respond(status, text, headers = {})
      [status, HEADERS.merge("content-type" => "text/plain; charset=utf-8", **headers), ["#{text}\n"]]
    end
  end
end
