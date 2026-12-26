# frozen_string_literal: true

module Shiori
  # Permanent redirects from old URLs, written to a _redirects file, the format
  # that Cloudflare Pages and Netlify read.
  class Redirects
    FILE = "_redirects"
    # Hosts give "*" and ":" a special meaning, and spaces separate the columns.
    SOURCE = %r{\A/(?!/)[^\s*:?#]*\z}
    TARGET = %r{\A(?:/(?!/)|https?://[^\s/])\S*\z}

    # Reads the plain rules of a _redirects file, which the author may have
    # written, as a hash. The first rule for a path wins, as it does on hosts.
    def self.parse(text)
      rules = text.scrub.lines.map(&:split).select { |from, to| to && from.start_with?("/") }
      rules.reverse.to_h { |from, to| [from, to] }
    end

    def initialize(routes)
      @routes = routes
      @rules = []
    end

    def any? = @rules.any?

    def add(from, to, source)
      raise Error, "#{source}: invalid redirect from #{from.inspect}; use a path like /old/" unless SOURCE.match?(from)
      raise Error, "#{source}: invalid redirect to #{to.inspect}" unless TARGET.match?(to)

      @rules << [from, to, source]
    end

    # Checks every rule against the finished site and returns the file's text.
    def generate
      # Targets come before claims: a redirect to another redirect is an error too.
      check_targets
      claim_sources
      @rules.flat_map { |from, to, _| variants(from).map { |path| "#{path} #{to} 301\n" } }.join
    end

    private

    def check_targets
      @rules.each do |from, to, source|
        next if !to.start_with?("/") || @routes.include?(to[/[^?#]*/])

        raise Error, "#{source}: the redirect from #{from} leads to #{to}, which is not in the site"
      end
    end

    def claim_sources
      @rules.each { |from, _, source| @routes.claim(from.delete_prefix("/"), "redirect in #{source}") }
    end

    # Hosts treat /old and /old/ as different paths.
    def variants(path)
      return [path] if path == "/" || path.match?(%r{\.[^/]+\z})

      [path.chomp("/"), "#{path.chomp('/')}/"]
    end
  end
end
