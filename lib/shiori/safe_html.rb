# frozen_string_literal: true

module Shiori
  # HTML that templates output without escaping.
  #
  # It is deliberately not a String: interpolating or joining it with text gives
  # a plain String, which templates escape again.
  class SafeHTML
    def initialize(html)
      @html = html.to_s.dup.freeze
      freeze
    end

    def to_s = @html
  end
end
