# frozen_string_literal: true

module Shiori
  # Reads site files as UTF-8 regardless of the system locale.
  module SourceFile
    def self.read(path, name)
      text = File.read(path, encoding: "BOM|UTF-8")
      raise Error, "#{name}: file is not valid UTF-8" unless text.valid_encoding?

      text
    rescue Errno::ENOENT
      raise Error, "#{name}: file not found"
    end
  end
end
