# frozen_string_literal: true

require "fileutils"
require "pathname"
require "tmpdir"
require "shiori"

module SiteHelpers
  # Runs the block with a disposable directory whose real path contains a space.
  def in_site(files = {})
    Dir.mktmpdir("shiori spec ") do |dir|
      root = Pathname(dir).realpath
      write(root, files)
      yield root
    end
  end

  def write(root, files)
    files.each do |path, body|
      target = root.join(path)
      target.dirname.mkpath
      target.write(body)
    end
  end
end

RSpec::Matchers.define_negated_matcher :not_include, :include

RSpec.configure do |config|
  config.include SiteHelpers
  config.disable_monkey_patching!
  config.order = :random
  Kernel.srand config.seed
end
