# frozen_string_literal: true

require "fileutils"
require "tmpdir"

module Shiori
  # The destination directory. A new version is staged beside it and swapped in
  # only when complete, so a failed build never damages the last good one.
  class Output
    # Publishing replaces the whole destination, so it can never be one of these.
    PROTECTED = %w[assets content helpers layouts partials public].freeze

    attr_reader :path

    def initialize(root, destination)
      @root = root
      @path = root.join(destination).cleanpath
      validate(destination)
      @previous = path.dirname.join(".shiori-previous-#{path.basename}")
    end

    # Yields an empty directory to fill, then publishes it.
    def publish
      path.dirname.mkpath
      lock(File::LOCK_EX) { recover }
      Dir.mktmpdir(".shiori-build-", path.dirname) do |dir|
        # A child directory gets normal permissions; mktmpdir's own is private.
        stage = Pathname(dir).join("site").tap(&:mkdir)
        yield stage
        lock(File::LOCK_EX) { replace_with(stage) }
      end
    end

    # Runs the block while no build is swapping directories.
    def reading(&) = lock(File::LOCK_SH, &)

    private

    # Locking the site directory itself coordinates processes without a lock file.
    def lock(mode)
      File.open(@root) do |directory|
        directory.flock(mode)
        yield
      end
    end

    def replace_with(stage)
      recover
      path.rename(@previous) if path.exist?
      stage.rename(path)
    ensure
      recover
    end

    # Restores the previous version if a swap was interrupted, or discards it.
    def recover
      return unless @previous.exist?

      path.exist? ? FileUtils.rm_rf(@previous) : @previous.rename(path)
    end

    def validate(destination)
      problem = location_problem || path_problem
      raise Error, "unsafe build destination #{destination.inspect}: #{problem}" if problem
    end

    def location_problem
      first = path.relative_path_from(@root).each_filename.first.downcase
      return "must be a visible directory inside the site" if first.start_with?(".")

      "overlaps the #{first} source directory" if PROTECTED.include?(first)
    end

    def path_problem
      inside_site = path.ascend.take_while { |directory| directory != @root }
      return "must not contain symbolic links" if inside_site.any?(&:symlink?)

      "is not a directory" if path.exist? && !path.directory?
    end
  end
end
