# frozen_string_literal: true

require "listen"
require "pathname"
require "puma"
require "tmpdir"
require_relative "dashboard"
require_relative "live_reload"
require_relative "static_app"

module Shiori
  # The local preview: serves the site and rebuilds all of it on every change.
  # It has drafts, so it never writes to the directory that gets published.
  class Server
    # Watching only the sources keeps the build's own files from triggering builds.
    WATCHED = %r{\A(?:shiori\.yml\z|(?:assets|content|helpers|layouts|partials|public)/)}

    def initialize(root, host:, port:, drafts: true, out: $stdout, err: $stderr)
      @root = Pathname(root).realpath
      @host = host
      @port = port
      @drafts = drafts
      @out = out
      @err = err
      @app = StaticApp.new
      @building = Mutex.new
    end

    # Blocks until interrupted. Yields the URL once the server is ready.
    def run(&)
      Config.load(@root)
      Dir.mktmpdir("shiori-") do |directory|
        @output = Output.new(Pathname(directory).realpath, "site")
        serve(&)
      end
    end

    private

    def serve
      puma = Puma::Server.new(app, nil, min_threads: 0, max_threads: 5)
      port = puma.add_tcp_listener(@host, @port).addr[1]
      # Listening starts before the first build, so no change is missed. Native
      # file events start late on macOS and lose the first changes; polling does not.
      listener = Listen.to(@root.to_s, only: WATCHED, force_polling: true, latency: 0.5) { rebuild }.tap(&:start)
      rebuild
      thread = puma.run
      yield "http://#{@host}:#{port}/" if block_given?
      thread.join
    ensure
      listener&.stop
      puma&.stop(true)
    end

    def app = LiveReload.new(Dashboard.new(@app, @root, drafts: @drafts), @app)

    def rebuild
      @building.synchronize do
        started = Process.clock_gettime(Process::CLOCK_MONOTONIC)
        @app.output = Build.call(@root, drafts: @drafts, output: @output)
        @out.puts format("Built in %.2fs", Process.clock_gettime(Process::CLOCK_MONOTONIC) - started)
      rescue Error, SystemCallError => e
        @app.failure = "Build failed: #{e.message}"
        @err.puts @app.failure
      end
    end
  end
end
