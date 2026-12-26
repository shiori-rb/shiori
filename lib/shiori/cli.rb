# frozen_string_literal: true

require "optparse"
require "shiori"

module Shiori
  class CLI
    USAGE = <<~TEXT
      Usage: shiori COMMAND [options]

      Commands:
        new PATH           Create a site
        post new "TITLE"   Create a post
        page new "TITLE"   Create a page
        build              Generate the site in dist/
        serve              Preview the site and rebuild it on every change
        check              Find broken links and missing texts

      Options:
        -h, --help       Show help, also for a command
        -v, --version    Show the version
    TEXT

    def initialize(out: $stdout, err: $stderr, directory: Dir.pwd)
      @out = out
      @err = err
      @directory = directory
    end

    # Returns the process exit status.
    def run(arguments)
      command, *rest = arguments
      case command
      when "new", "build", "serve" then send(command, rest)
      when "check" then return check(rest)
      when "post", "page" then new_document(command.to_sym, rest)
      when "-v", "--version" then @out.puts VERSION
      when nil, "-h", "--help" then @out.puts USAGE
      else raise OptionParser::InvalidArgument, command
      end
      0
    rescue Error, OptionParser::ParseError, SystemCallError => e
      @err.puts "shiori: #{e.message}"
      1
    end

    private

    def new(arguments)
      _, paths = parse(arguments, "new PATH", count: 1)
      return unless paths

      Scaffold.create(File.expand_path(paths.first, @directory))
      @out.puts "Created #{paths.first}"
    end

    def new_document(kind, arguments)
      usage = %(#{kind} new "TITLE" [options])
      options, words = parse(arguments, usage, count: 2) do |parser|
        parser.on("--slug SLUG", "File name and URL (default: made from the title)")
      end
      return unless options
      raise OptionParser::ParseError, "usage: shiori #{usage}" unless words.first == "new"

      @out.puts "Created #{NewDocument.create(Pathname(@directory), kind, words.last, **options)}"
    end

    def build(arguments)
      options, = parse(arguments, "build [options]") { |parser| drafts_option(parser) }
      return unless options

      output = Build.call(@directory, **options)
      @out.puts "Built #{output.path}"
    end

    def serve(arguments)
      options, = parse(arguments, "serve [options]") do |parser|
        drafts_option(parser)
        parser.on("--host HOST", "Address to listen on (default: 127.0.0.1)")
        parser.on("--port PORT", Integer, "Port to listen on (default: 4000)")
      end
      return unless options

      require_relative "server"
      Server.new(@directory, host: "127.0.0.1", port: 4000, **options, out: @out, err: @err)
            .run { |url| @out.puts "Serving #{url} (press Ctrl-C to stop)", "Dashboard: #{url}#{Dashboard::PATH[1..]}" }
    rescue Interrupt
      @out.puts
    end

    # Returns the exit status, so that scripts can stop when there are problems.
    def check(arguments)
      return 0 unless parse(arguments, "check")

      problems = Check.call(@directory)
      @out.puts problems, "#{problems.size} #{problems.one? ? 'problem' : 'problems'} found"
      problems.empty? ? 0 : 1
    end

    def drafts_option(parser) = parser.on("--drafts", "Include drafts")

    # Returns the options and the positional arguments, or nil after showing help.
    def parse(arguments, usage, count: 0)
      parser = OptionParser.new("Usage: shiori #{usage}")
      yield parser if block_given?
      help = false
      parser.on("-h", "--help", "Show this help") { help = true }

      options = {}
      paths = parser.parse(arguments, into: options)
      return @out.puts(parser.help) if help
      raise OptionParser::ParseError, "usage: shiori #{usage}" unless paths.size == count

      [options, paths]
    end
  end
end
