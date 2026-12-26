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

    # Describes an error raised by the author's code, with the line it came from:
    # in the evaluated file or in a helper that it called.
    def self.describe(error, name)
      return "#{name}: #{error.message}" if error.is_a?(SyntaxError)

      source = %r{\A(?:#{Regexp.escape(name)}|helpers/.+?\.rb):\d+}
      location = error.backtrace.to_a.filter_map { |entry| entry[source] }.first || name
      "#{location}: #{error.message} (#{error.class})"
    end
  end
end
