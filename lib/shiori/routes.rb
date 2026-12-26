# frozen_string_literal: true

module Shiori
  # Records which source produces each output file and rejects conflicting URLs.
  class Routes
    def initialize
      @claims = {}
    end

    # Reserves an output path, such as "about/index.html".
    def claim(path, source)
      key = url_key(path)
      other = @claims[key]
      raise Error, "URL collision at /#{key}: #{other} and #{source}" if other

      @claims[key] = source
      path
    end

    def include?(url) = @claims.key?(url_key(url.delete_prefix("/")))

    private

    # URLs that differ only in case, Unicode form, or a trailing slash collide.
    def url_key(path) = path.unicode_normalize.downcase.sub(%r{(\A|/)index\.html\z}, "").chomp("/")
  end
end
