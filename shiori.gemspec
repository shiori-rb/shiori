# frozen_string_literal: true

require_relative "lib/shiori/version"

Gem::Specification.new do |spec|
  spec.name = "shiori"
  spec.version = Shiori::VERSION
  spec.authors = ["Renato Nitta"]
  spec.summary = "A small static site generator for Ruby developers"
  spec.description = "Builds Markdown, ERB, and Tailwind CSS into static HTML. No Node.js required."
  spec.homepage = "https://github.com/shiori-rb/shiori"
  spec.license = "MIT"
  spec.required_ruby_version = ">= 3.4"
  spec.metadata = {
    "changelog_uri" => "https://github.com/shiori-rb/shiori/blob/main/CHANGELOG.md",
    "documentation_uri" => "https://github.com/shiori-rb/shiori/blob/main/docs/guide.md",
    "rubygems_mfa_required" => "true",
    "source_code_uri" => "https://github.com/shiori-rb/shiori"
  }

  # FNM_DOTMATCH keeps the scaffold's .gitignore in the package.
  spec.files = Dir.chdir(__dir__) do
    Dir.glob("{exe,lib,templates}/**/*", File::FNM_DOTMATCH).select { |path| File.file?(path) } +
      %w[CHANGELOG.md LICENSE README.md]
  end
  spec.bindir = "exe"
  spec.executables = ["shiori"]

  spec.add_dependency "commonmarker", "~> 3.1"
  spec.add_dependency "erubi", "~> 1.13"
  spec.add_dependency "listen", "~> 3.10"
  spec.add_dependency "puma", ">= 7", "< 9"
  spec.add_dependency "rack", "~> 3.2"
  spec.add_dependency "tailwindcss-ruby", "~> 4.3"
end
