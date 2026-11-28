module OpenTelemetry::Trace
  # The immutable identifiers and propagation state of a span.
  # Concurrency: immutable and safe to share.
  struct SpanContext
    INVALID = new(trace_id: TraceId::INVALID, span_id: SpanId::INVALID)

    getter trace_id : TraceId
    getter span_id : SpanId
    getter trace_flags : TraceFlags
    getter trace_state : TraceState
    getter? remote : Bool

    def initialize(*, @trace_id : TraceId, @span_id : SpanId, @trace_flags : TraceFlags = TraceFlags::None,
                   @trace_state : TraceState = TraceState::EMPTY, @remote : Bool = false)
    end

    def valid? : Bool
      @trace_id.valid? && @span_id.valid?
    end

    def sampled? : Bool
      @trace_flags.sampled?
    end

    def hex_trace_id : String
      @trace_id.hex
    end

    def hex_span_id : String
      @span_id.hex
    end

    def_equals_and_hash @trace_id, @span_id, @trace_flags, @trace_state, @remote
  end
end
