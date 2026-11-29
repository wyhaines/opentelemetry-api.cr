module OpenTelemetry::Propagation
  # Propagates the W3C Trace Context Level 2 headers.
  # Concurrency: stateless and safe for concurrent use.
  class TraceContext < TextMapPropagator
    TRACEPARENT = "traceparent"
    TRACESTATE  = "tracestate"

    def inject(carrier, context : Context = Context.current, setter = DEFAULT_SETTER) : Nil
      span = Trace.span(context).span_context
      return unless span.valid?

      flags = span.trace_flags & (Trace::TraceFlags::Sampled | Trace::TraceFlags::Random)
      setter.set(carrier, TRACEPARENT, "00-#{span.hex_trace_id}-#{span.hex_span_id}-#{flags.to_hex}")
      setter.set(carrier, TRACESTATE, span.trace_state.to_header) unless span.trace_state.empty?
    rescue ex
      OpenTelemetry.handle_error(ex, "Could not inject W3C trace context")
    end

    def extract(carrier, context : Context = Context.current, getter = DEFAULT_GETTER) : Context
      header = getter.get(carrier, TRACEPARENT)
      return context unless header

      parent = parse_traceparent(header)
      unless parent
        OpenTelemetry.handle_error(message: "Invalid traceparent header", severity: :debug)
        return context
      end

      trace_id, span_id, trace_flags = parent
      trace_state = combined_header(carrier, TRACESTATE, getter).try { |value| Trace::TraceState.parse(value) }
      span = Trace::SpanContext.new(trace_id: trace_id, span_id: span_id, trace_flags: trace_flags,
        trace_state: trace_state || Trace::TraceState::EMPTY, remote: true)
      Trace.with_span(Trace.non_recording_span(span), context)
    rescue ex
      OpenTelemetry.handle_error(ex, "Could not extract W3C trace context")
      context
    end

    def fields : Array(String)
      [TRACEPARENT, TRACESTATE]
    end

    private def parse_traceparent(header : String) : {Trace::TraceId, Trace::SpanId, Trace::TraceFlags}?
      return if header.bytesize < 55
      return unless header.byte_at(2) == '-'.ord && header.byte_at(35) == '-'.ord && header.byte_at(52) == '-'.ord

      return unless valid_version?(header)

      trace_id = Trace::TraceId.from_hex(header.byte_slice(3, 32))
      span_id = Trace::SpanId.from_hex(header.byte_slice(36, 16))
      flags = header.byte_slice(53, 2)
      return unless trace_id && trace_id.valid? && span_id && span_id.valid? && lower_hex?(flags)

      {trace_id, span_id, Trace::TraceFlags.new(flags.to_u8(16))}
    end

    private def valid_version?(header : String) : Bool
      version = header.byte_slice(0, 2)
      return false unless lower_hex?(version) && version != "ff"

      header.bytesize == 55 || (version != "00" && header.byte_at(55) == '-'.ord)
    end

    private def lower_hex?(value : String) : Bool
      value.to_slice.all? { |byte| (0x30..0x39).includes?(byte) || (0x61..0x66).includes?(byte) }
    end
  end
end
