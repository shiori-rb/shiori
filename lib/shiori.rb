# frozen_string_literal: true

require_relative "shiori/version"

module Shiori
  # A problem the site author can fix. The CLI prints its message without a backtrace.
  class Error < StandardError; end
end
