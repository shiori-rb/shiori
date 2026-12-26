# frozen_string_literal: true

require "cgi"
require "json"

module SearchHelper
  # Every post as plain text, for assets/js/search.js.
  def search_index(posts)
    data = posts.map do |post|
      text = CGI.unescapeHTML(post.html.to_s.gsub(/<[^>]*>/, " ")).split.join(" ")
      { url: post.url, title: post.title, date: long_date(post.date), text: [post.description, text].compact.join(" · ") }
    end
    # Without "<", no text can close the script element.
    JSON.generate(data).gsub("<", '\u003c')
  end
end
