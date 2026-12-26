# frozen_string_literal: true

module Shiori
  # Loads the author's Ruby files in helpers/ as template methods.
  module Helpers
    # Returns the modules to add to a view. Each call evaluates the files in a new
    # namespace, so changed and deleted methods never linger between builds.
    def self.load(root, reserved: [])
      namespace = Module.new
      Dir.glob("helpers/**/*.rb", base: root).sort.each do |name|
        namespace.module_eval(SourceFile.read(root.join(name), name), name, 1)
      rescue Error
        raise
      rescue StandardError, ScriptError => e
        raise Error, SourceFile.describe(e, name)
      end

      modules = [namespace, *namespace.constants.map { |name| namespace.const_get(name) }.grep(Module)]
      modules.grep_v(Class).each { |mod| check(mod, reserved) }
    end

    # Replacing a method such as h would silently turn off escaping.
    def self.check(mod, reserved)
      taken = (mod.instance_methods + mod.private_instance_methods) & reserved
      raise Error, "helpers: #{taken.first} is built into Shiori and cannot be redefined" if taken.any?
    end
    private_class_method :check
  end
end
