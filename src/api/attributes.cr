module OpenTelemetry
  # Insertion-ordered telemetry attributes with unique, non-empty keys.
  # Concurrency: immutable and safe to share.
  struct Attributes
    include Enumerable({String, AnyValue})

    EMPTY = new

    def initialize
      @entries = {} of String => AnyValue
    end

    protected def initialize(@entries : Hash(String, AnyValue))
    end

    def self.from(value : Nil) : Attributes
      EMPTY
    end

    def self.from(value : Attributes) : Attributes
      value
    end

    # Converts a Hash, NamedTuple, or enumerable of key-value pairs.
    def self.from(value) : Attributes
      entries = {} of String => AnyValue
      dropped = false
      value.each do |key, element|
        key = key.is_a?(Symbol) ? key.to_s : key
        if key.empty?
          dropped = true
        else
          entries[key] = AnyValue.new(element)
        end
      end
      OpenTelemetry.handle_error(message: "Dropped empty attribute keys", severity: :warn) if dropped
      entries.empty? ? EMPTY : new(entries)
    rescue ex
      OpenTelemetry.handle_error(ex, "Could not convert attributes")
      EMPTY
    end

    def self.build(& : Builder ->) : Attributes
      builder = Builder.new
      yield builder
      builder.build
    end

    def []?(key : String) : AnyValue?
      @entries[key]?
    end

    def has_key?(key : String) : Bool
      @entries.has_key?(key)
    end

    def size : Int32
      @entries.size
    end

    def empty? : Bool
      @entries.empty?
    end

    def each(& : {String, AnyValue} ->) : Nil
      @entries.each do |entry|
        yield entry
      end
    end

    def keys : Array(String)
      @entries.keys
    end

    # Merges two collections. Entries in *other* win on duplicate keys.
    def merge(other : Attributes) : Attributes
      return self if other.empty?
      return other if empty?

      Attributes.new(@entries.merge(other.@entries))
    end

    def to_h : Hash(String, AnyValue)
      @entries.dup
    end

    def_equals_and_hash @entries

    # Collects attributes for an immutable result.
    # Concurrency: mutable and intended for a single owner.
    class Builder
      def initialize
        @entries = {} of String => AnyValue
      end

      def []=(key : String, value) : Nil
        if key.empty?
          OpenTelemetry.handle_error(message: "Dropped empty attribute key", severity: :warn)
        else
          @entries[key] = AnyValue.new(value)
        end
      rescue ex
        OpenTelemetry.handle_error(ex, "Could not set attribute")
      end

      def set(key : String, value) : self
        self[key] = value
        self
      end

      def merge(attributes) : self
        Attributes.from(attributes).each { |key, value| @entries[key] = value }
        self
      end

      def has_key?(key : String) : Bool
        @entries.has_key?(key)
      end

      def size : Int32
        @entries.size
      end

      # Transfers the collected entries into an immutable result and resets the builder.
      def build : Attributes
        return EMPTY if @entries.empty?

        result = Attributes.new(@entries)
        @entries = {} of String => AnyValue
        result
      end
    end
  end
end
