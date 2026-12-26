# frozen_string_literal: true

require "yaml"

module Shiori
  # The settings in shiori.yml. Unknown settings are errors, so a typo or a
  # feature that does not exist yet is never silently ignored.
  class Config
    FILE = "shiori.yml"
    KEYS = {
      "site" => %w[title description url],
      "languages" => %w[default],
      "posts" => %w[permalink],
      "build" => %w[destination]
    }.freeze

    def self.load(root)
      new(YAML.safe_load(SourceFile.read(root.join(FILE), FILE)))
    rescue Psych::Exception => e
      raise Error, "#{FILE}: #{e.message}"
    end

    def initialize(settings)
      @settings = settings || {}
      validate
    end

    def title = fetch("site", "title")
    def description = fetch("site", "description")
    def url = fetch("site", "url")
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

      permalink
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
