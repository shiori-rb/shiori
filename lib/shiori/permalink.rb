# frozen_string_literal: true

module Shiori
  # The URL format of posts, such as "/:year/:month/:slug/".
  class Permalink
    DEFAULT = "/:slug/"
    VALUES = {
      ":slug" => :slug.to_proc,
      ":year" => ->(post) { post.date.strftime("%Y") },
      ":month" => ->(post) { post.date.strftime("%m") },
      ":day" => ->(post) { post.date.strftime("%d") }
    }.freeze
    PLACEHOLDER = /:[a-z]*/i

    def initialize(pattern)
      @pattern = pattern
      problem = find_problem
      raise Error, "#{Config::FILE}: invalid posts.permalink #{pattern.inspect}: #{problem}" if problem
    end

    def url_for(post) = @pattern.gsub(PLACEHOLDER) { |name| VALUES.fetch(name).call(post) }

    private

    def find_problem
      unknown = @pattern.scan(PLACEHOLDER) - VALUES.keys
      return "unknown placeholder #{unknown.first}; use #{VALUES.keys.join(', ')}" if unknown.any?
      return "it must include :slug, so each post has its own URL" unless @pattern.include?(":slug")
      return "it must start and end with /" unless @pattern.match?(%r{\A/.*/\z})

      segments = @pattern.gsub(PLACEHOLDER, "x")[1..].split("/")
      "use only letters, digits, '-', '_', and '.' between slashes" unless segments.all?(Document::SLUG)
    end
  end
end
