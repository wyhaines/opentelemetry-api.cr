require "./context/key"
require "splay_tree_map"
require "csuuid"

module OpenTelemetry
  module API
    struct Context < AbstractContext
      getter object_id : CSUUID = CSUUID.unique

      def self.stack
      end

      def self.current
      end

      def self.create_key
      end

      def self.create_key(name)
      end

      # Ignores *token* and returns `nil`.
      def self.detach(token)
      end

      def self.attach(entries)
      end

      # Yields *context* and returns the block's result.
      def self.attach(context : Context, &)
        yield context
      end

      # Yields a new no-op context and returns the block's result.
      def self.attach(entries, &)
        yield new(entries)
      end

      # Yields *context* and returns the block's result.
      def self.with(context : Context, &)
        yield context
      end

      # Yields a new no-op context and *values*, and returns the block's result.
      def self.with(values, &)
        yield new, values
      end

      # Ignores *key*, yields a new no-op context and *value*, and returns the
      # block's result.
      def self.with(key, value, &)
        yield new, value
      end

      def self.[](key)
      end

      def self.[]?(key)
      end

      def self.value(key)
      end

      def self.value?(key)
      end

      def self.[]=(key, value)
      end

      def self.set_value(key, value)
      end

      def self.clear
      end

      def initialize
      end

      def initialize(entries)
      end

      def value(key)
      end

      def value?(key)
      end

      def [](key)
      end

      def []?(key)
      end

      def set_value(key, value)
      end

      def []=(key, value)
      end

      def entries
      end

      def merge(other_entries)
      end
    end
  end

  alias Context = API::Context
end
