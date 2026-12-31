# frozen_string_literal: true

require_relative "shiori/version"

module Shiori
  # A problem the site author can fix. The CLI prints its message without a backtrace.
  class Error < StandardError; end
end

require_relative "shiori/safe_html"
require_relative "shiori/source_file"
require_relative "shiori/config"
require_relative "shiori/document"
require_relative "shiori/permalink"
require_relative "shiori/site"
require_relative "shiori/seo_tags"
require_relative "shiori/helpers"
require_relative "shiori/template"
require_relative "shiori/routes"
require_relative "shiori/redirects"
require_relative "shiori/sitemap"
require_relative "shiori/feed"
require_relative "shiori/output"
require_relative "shiori/stylesheet"
require_relative "shiori/build"
require_relative "shiori/links"
require_relative "shiori/asset"
require_relative "shiori/stats"
require_relative "shiori/check"
require_relative "shiori/scaffold"
require_relative "shiori/new_document"
require_relative "shiori/publication"
