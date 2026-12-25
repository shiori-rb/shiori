# frozen_string_literal: true

require "fileutils"
require "json"
require "pathname"

module Shiori
  # Creates a new site from templates/site.
  class Scaffold
    TEMPLATE = Pathname(__dir__).join("../../templates/site").expand_path

    def self.create(path)
      target = Pathname(path).expand_path
      raise Error, "#{path} already exists and is not empty" if target.exist? && !(target.directory? && target.empty?)

      target.mkpath
      FileUtils.cp_r("#{TEMPLATE}/.", target)
      config = target.join(Config::FILE)
      # A JSON string is also a valid YAML string, whatever the directory name has.
      config.write(config.read.sub("My Website") { target.basename.to_s.to_json })
      target
    end
  end
end
