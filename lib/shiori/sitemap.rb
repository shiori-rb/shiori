# frozen_string_literal: true

require "erubi"

module Shiori
  # The list of pages that search engines read, in the sitemaps.org format.
  module Sitemap
    FILE = "sitemap.xml"

    def self.generate(site_url, paths)
      urls = paths.sort.map { |path| "  <url><loc>#{Erubi.h(site_url + path)}</loc></url>\n" }
      <<~XML
        <?xml version="1.0" encoding="UTF-8"?>
        <urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">
        #{urls.join}</urlset>
      XML
    end
  end
end
