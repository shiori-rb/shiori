# frozen_string_literal: true

require "date"

module Shiori
  # Takes a post or page out of draft, by changing its file.
  class Publication
    DRAFT = /^draft:[^\r\n]*(?:\r?\n|\z)/
    DATE = /^date:[^\r\n]*/

    # The name is a path or a slug. Returns the problems that the document has.
    def self.create(root, name) = new(root, name).create

    def initialize(root, name)
      @root = root
      @name = name.delete_prefix("./")
      @drafts = Site.new(root, Config.load(root), drafts: true).documents.select(&:draft?)
    end

    # Checking first means that a site with errors stays as it is.
    def create
      problems = Check.call(@root).select { |problem| problem.source == document.source }
      @root.join(document.source).write(published_text)
      [document.source, problems]
    end

    private

    def document
      @document ||= begin
        found = @drafts.select { |draft| [draft.source, draft.slug].include?(@name) }
        raise Error, "more than one draft is named #{@name}; use the path of its file" if found.size > 1

        found.first or raise Error, "no draft is named #{@name}. #{available}"
      end
    end

    def available = @drafts.empty? ? "There are no drafts" : "Drafts: #{@drafts.map(&:slug).join(', ')}"

    def published_text
      text = SourceFile.read(@root.join(document.source), document.source)
      result = text.sub(Document::FRONT_MATTER) { |front_matter| publish(front_matter) }
      return result unless Document.new(source: document.source, kind: document.kind, text: result).draft?

      raise Error, "#{document.source}: cannot find the draft line; remove it by hand"
    end

    # Only these lines change. A post is dated the day it is published.
    def publish(front_matter)
      changed = front_matter.sub(DRAFT, "")
      document.post? ? changed.sub(DATE, "date: #{Date.today.iso8601}") : changed
    end
  end
end
