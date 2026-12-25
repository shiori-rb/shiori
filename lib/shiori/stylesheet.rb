# frozen_string_literal: true

require "open3"
require "tailwindcss/ruby"

module Shiori
  # Compiles the site's CSS with the Tailwind binary bundled in tailwindcss-ruby.
  class Stylesheet
    SOURCE = "assets/css/application.css"

    def initialize(root)
      @source = root.join(SOURCE)
    end

    def exist? = @source.file?

    # Tailwind looks for class names in its working directory. Pointing it at
    # the generated site means only classes that reach the HTML are included.
    def compile(stage)
      output, status = Open3.capture2e(
        Tailwindcss::Ruby.executable, "--cwd", stage.to_s, "--input", @source.to_s,
        "--output", stage.join(SOURCE).to_s, "--minify"
      )
      raise Error, "#{SOURCE}: Tailwind CSS failed\n#{output.strip}" unless status.success?
    end
  end
end
