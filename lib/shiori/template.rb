# frozen_string_literal: true

require "erubi"

module Shiori
  # Renders the site's ERB files, escaping everything that is not SafeHTML.
  class Template
    class Engine < Erubi::Engine
      private

      # Erubi would output <%== %> unescaped. Only SafeHTML may skip escaping.
      def add_expression_result(code) = add_expression_result_escaped(code)
    end

    # The object that templates run in: its methods are the template helpers.
    class View
      attr_reader :site

      def initialize(template, site)
        @template = template
        @site = site
      end

      def raw(html) = SafeHTML.new(html)

      def partial(name, **locals)
        @template.render("partials/#{name}.html.erb".sub(%r{([^/]+)\z}, '_\1'), **locals)
      end

      def h(value) = value.is_a?(SafeHTML) ? value.to_s : Erubi.h(value)

      def template_binding = binding
    end

    def initialize(root, site)
      @root = root
      @site = site
      @sources = {}
    end

    def exist?(name) = @root.join(name).file?

    def render(name, **locals)
      scope = View.new(self, @site).template_binding
      locals.each { |key, value| scope.local_variable_set(key, value) }
      SafeHTML.new(scope.eval(source(name), name, 1))
    rescue Error
      raise
    rescue StandardError, ScriptError => e
      raise Error, describe(e, name)
    end

    private

    def source(name)
      @sources[name] ||= Engine.new(SourceFile.read(@root.join(name), name), escape: true, escapefunc: "h").src
    end

    def describe(error, name)
      return "#{name}: #{error.message}" if error.is_a?(SyntaxError)

      line = error.backtrace.to_a.filter_map { |entry| entry[/\A#{Regexp.escape(name)}:(\d+)/, 1] }.first
      "#{[name, line].compact.join(':')}: #{error.message} (#{error.class})"
    end
  end
end
