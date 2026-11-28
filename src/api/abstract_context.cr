require "splay_tree_map"
require "./context/abstract_key"

module OpenTelemetry
  module API
    abstract struct AbstractContext
      alias ContextContainer = SplayTreeMap(String, String)

      # This is assumed to be implemented as a getter with
      # a default value of `CSUUID.unique`.
      abstract def object_id

      def self.stack
        raise NotImplementedError.new("self.stack must be implemented in subclasses")
      end

      def self.current
        raise NotImplementedError.new("self.current must be implemented in subclasses")
      end

      def self.create_key
        raise NotImplementedError.new("self.create_key must be implemented in subclasses")
      end

      def self.create_key(name)
        raise NotImplementedError.new("self.create_key must be implemented in subclasses")
      end

      # Restores the previous context for the current fiber. The *token*
      # identifies the corresponding `attach` call.
      def self.detach(token)
        raise NotImplementedError.new("self.detach must be implemented in subclasses")
      end

      def self.attach(context : Context)
        raise NotImplementedError.new("self.attach must be implemented in subclasses")
      end

      def self.attach(entries)
        raise NotImplementedError.new("self.attach must be implemented in subclasses")
      end

      # Attaches *context*, yields it, and detaches it when the block exits.
      # Returns the block's result.
      def self.attach(context : Context, &)
        raise NotImplementedError.new("self.attach must be implemented in subclasses")
      end

      # Attaches a new context built from *entries*, yields it, and detaches it
      # when the block exits. Returns the block's result.
      def self.attach(entries, &)
        raise NotImplementedError.new("self.attach must be implemented in subclasses")
      end

      # Yields *context* as the current context and restores the previous context
      # when the block exits. Returns the block's result.
      def self.with(context : Context, &)
        raise NotImplementedError.new("self.with must be implemented in subclasses")
      end

      # Merges *values* into a new context derived from the current context.
      # Yields the new context and *values*, then restores the previous context
      # when the block exits. Returns the block's result.
      def self.with(values, &)
        raise NotImplementedError.new("self.with must be implemented in subclasses")
      end

      # Sets *key* to *value* in a new context. Yields the new context and *value*,
      # then restores the previous context when the block exits.
      # Returns the block's result.
      def self.with(key, value, &)
        raise NotImplementedError.new("self.with must be implemented in subclasses")
      end

      def self.[](key)
        raise NotImplementedError.new("self.[] must be implemented in subclasses")
      end

      def self.[]?(key)
        raise NotImplementedError.new("self.[]? must be implemented in subclasses")
      end

      def self.value(key)
        raise NotImplementedError.new("self.value must be implemented in subclasses")
      end

      def self.value?(key)
        raise NotImplementedError.new("self.value? must be implemented in subclasses")
      end

      def self.[]=(key, value)
        raise NotImplementedError.new("self.[]= must be implemented in subclasses")
      end

      def self.set_value(key, value)
        raise NotImplementedError.new("self.set_value must be implemented in subclasses")
      end

      def self.clear
        raise NotImplementedError.new("self.clear must be implemented in subclasses")
      end

      abstract def initialize

      abstract def initialize(entries : ContextContainer)

      abstract def initialize(entries)

      abstract def value(key)

      abstract def value?(key)

      abstract def [](key)

      abstract def []?(key)

      abstract def set_value(key, value)

      abstract def []=(key, value)

      abstract def entries

      abstract def merge(other_entries)
    end
  end
end
