module OpenTelemetry
  # An immutable collection of case-sensitive UTF-8 names and values, with optional metadata.
  # Concurrency: immutable and safe to share.
  struct Baggage
    # A baggage value and its opaque metadata.
    # Concurrency: immutable and safe to share.
    record Entry, value : String, metadata : String? = nil

    include Enumerable({String, Entry})

    EMPTY = new
    private KEY   = Context.create_key("opentelemetry.baggage", Baggage)

    def initialize
      @entries = {} of String => Entry
    end

    protected def initialize(@entries : Hash(String, Entry))
    end

    def []?(name : String) : String?
      entry?(name).try(&.value)
    end

    def entry?(name : String) : Entry?
      @entries[name]?
    end

    def each(& : {String, Entry} ->) : Nil
      @entries.each { |name, entry| yield({name, entry}) }
    end

    def size : Int32
      @entries.size
    end

    def empty? : Bool
      @entries.empty?
    end

    # Returns baggage with the entry for *name* replaced.
    def set(name : String, value : String, metadata : String? = nil) : Baggage
      if name.empty? || !name.valid_encoding? || !value.valid_encoding?
        OpenTelemetry.handle_error(message: "Baggage requires a non-empty UTF-8 name and a UTF-8 value", severity: :warn)
        return self
      end

      entries = @entries.dup
      entries[name] = Entry.new(value, metadata)
      Baggage.new(entries)
    end

    def delete(name : String) : Baggage
      return self unless @entries.has_key?(name)

      entries = @entries.dup
      entries.delete(name)
      Baggage.new(entries)
    end

    # Returns an independent map of names to values.
    def to_h : Hash(String, String)
      to_h { |name, entry| {name, entry.value} }
    end

    def self.from(context : Context) : Baggage
      context[KEY]? || EMPTY
    end

    def self.current : Baggage
      from(Context.current)
    end

    def self.with(baggage : Baggage, context : Context = Context.current) : Context
      context.with_value(KEY, baggage)
    end

    # Activates *baggage* within the block.
    def self.with(baggage : Baggage, & : -> U) : U forall U
      Context.with(self.with(baggage)) { yield }
    end

    def self.clear(context : Context = Context.current) : Context
      context.without(KEY)
    end
  end
end
