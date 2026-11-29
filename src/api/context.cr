module OpenTelemetry
  # An immutable set of typed values carried across execution scopes.
  #
  # Spawned fibers inherit their creator's context. On Crystal 1.19 and 1.20,
  # an Isolated execution context starts at root. Use `#wrap` to pass a
  # captured context to an isolated or already-running fiber.
  #
  # Concurrency: context bindings are immutable. Stored values must support the caller's
  # sharing pattern. Attachment and activation are fiber-local.
  struct Context
    # An identity key for a value of type *T*. The name is for diagnostics.
    # Concurrency: immutable and safe to share.
    class Key(T)
      getter name : String

      def initialize(@name : String)
      end
    end

    # Opaque handle for detaching one attachment.
    # Concurrency: a token can only be detached by its originating fiber.
    struct Token
      protected def initialize(@frame : Frame)
      end
    end

    private class Frame
      getter previous_context : Context?
      getter previous_token : Token?

      def initialize(@previous_context : Context?, @previous_token : Token?)
      end
    end

    private abstract class Entry
      abstract def key : Key
      abstract def with_tail(tail : Entry?) : Entry

      getter tail : Entry?
    end

    private class Value(T) < Entry
      getter key : Key(T)
      getter value : T

      def initialize(@key : Key(T), @value : T, @tail : Entry?)
      end

      def with_tail(tail : Entry?) : Entry
        Value(T).new(@key, @value, tail)
      end
    end

    private ROOT            = new(nil)
    private SUPPRESSION_KEY = Key(Bool).new("opentelemetry.suppress_instrumentation")

    protected def initialize(@head : Entry?)
    end

    def self.create_key(name : String, type : T.class) : Key(T) forall T
      Key(T).new(name)
    end

    def self.root : Context
      ROOT
    end

    def self.current : Context
      Fiber.current.otel_context || root
    end

    def self.attach(context : Context) : Token
      fiber = Fiber.current
      token = Token.new(Frame.new(fiber.otel_context, fiber.otel_frame))
      fiber.otel_context = context
      fiber.otel_frame = token
      token
    end

    # Restores the previous context if *token* is the top attachment in this fiber.
    def self.detach(token : Token) : Bool
      fiber = Fiber.current
      frame = token.@frame
      top = fiber.otel_frame
      unless top && top.@frame.same?(frame)
        OpenTelemetry.handle_error(message: "Context token is stale, out of order, or belongs to another fiber", severity: :warn)
        return false
      end

      fiber.otel_context = frame.previous_context
      fiber.otel_frame = frame.previous_token
      true
    end

    # Runs a block with *context* current and restores the previous attachment scope.
    def self.with(context : Context, & : -> U) : U forall U
      fiber = Fiber.current
      previous_context = fiber.otel_context
      previous_token = fiber.otel_frame
      fiber.otel_context = context
      fiber.otel_frame = nil
      begin
        yield
      ensure
        fiber.otel_context = previous_context
        fiber.otel_frame = previous_token
      end
    end

    def self.with_value(key : Key(T), value : T, & : -> U) : U forall T, U
      self.with(current.with_value(key, value)) { yield }
    end

    def self.suppress_instrumentation(& : -> U) : U forall U
      self.with(current.suppress_instrumentation) { yield }
    end

    def []?(key : Key(T)) : T? forall T
      entry = @head
      while entry
        return entry.as(Value(T)).value if entry.key.same?(key)
        entry = entry.tail
      end
    end

    def with_value(key : Key(T), value : T) : Context forall T
      Context.new(Value(T).new(key, value, without(key).@head))
    end

    def without(key : Key) : Context
      head = entry = @head
      while entry
        if entry.key.same?(key)
          return Context.new(remove_entry(head, entry))
        end
        entry = entry.tail
      end
      self
    end

    def suppress_instrumentation : Context
      with_value(SUPPRESSION_KEY, true)
    end

    def instrumentation_suppressed? : Bool
      self[SUPPRESSION_KEY]? == true
    end

    # Captures this context for a callback, including callbacks run on another fiber.
    def wrap(&block : -> U) : Proc(U) forall U
      -> { Context.with(self) { block.call } }
    end

    private def remove_entry(head : Entry?, removed : Entry) : Entry?
      tail = removed.tail
      return tail if head.same?(removed)

      prefix = [] of Entry
      while head && !head.same?(removed)
        prefix << head
        head = head.tail
      end
      prefix.reverse_each { |entry| tail = entry.with_tail(tail) }
      tail
    end
  end
end
