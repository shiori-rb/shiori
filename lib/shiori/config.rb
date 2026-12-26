# frozen_string_literal: true

require "yaml"

module Shiori
  # The settings in shiori.yml. Unknown settings are errors, so a typo or a
  # feature that does not exist yet is never silently ignored.
  class Config
    FILE = "shiori.yml"
    KEYS = {
      "site" => %w[title description url author image],
      "languages" => %w[default],
      "posts" => %w[permalink],
      "build" => %w[destination]
    }.freeze

    def self.load(root)
      new(YAML.safe_load(SourceFile.read(root.join(FILE), FILE)))
    rescue Psych::Exception => e
      raise Error, "#{FILE}: #{e.message}"
    end

    # Old paths and the URLs that replace them.
    attr_reader :redirects

    def initialize(settings)
      @settings = settings || {}
      @redirects = (@settings.delete("redirects") if @settings.is_a?(Hash)) || {}
      validate
    end

    def title = fetch("site", "title")
    def description = fetch("site", "description")
    def url = fetch("site", "url")&.chomp("/")
    def author = fetch("site", "author")
    def image = fetch("site", "image")
    def language = fetch("languages", "default") || "en"
    def permalink = @permalink ||= Permalink.new(fetch("posts", "permalink") || Permalink::DEFAULT)
    def destination = fetch("build", "destination") || "dist"

    private

    def fetch(section, key) = @settings.dig(section, key)

    def validate
      check_keys(@settings, KEYS.keys)
      KEYS.each do |section, keys|
        check_keys(@settings.fetch(section, {}), keys, section)
      end
      raise Error, "#{FILE}: site.title is required" if title.to_s.strip.empty?

      check_url
      permalink
      return if redirects.is_a?(Hash) && redirects.to_a.flatten.all?(String)

      raise Error, "#{FILE}: redirects must map old paths to new URLs"
    end

    # The site is always published at the root of its domain.
    def check_url
      return if url.nil? || url.match?(%r{\Ahttps?://[^\s/?#]+\z})

      raise Error, "#{FILE}: site.url must be an address such as https://example.com"
    end

    def check_keys(settings, allowed, section = nil)
      raise Error, "#{FILE}: #{section || 'settings'} must be a mapping" unless settings.is_a?(Hash)

      settings.each do |key, value|
        name = [section, key].compact.join(".")
        raise Error, "#{FILE}: unsupported setting #{name}" unless allowed.include?(key)
        raise Error, "#{FILE}: #{name} must be text" if section && ![String, NilClass].include?(value.class)
      end
    end
  end
end
