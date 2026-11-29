module OpenTelemetry::Trace
  # A provider for applications without a tracing SDK.
  # Concurrency: immutable and safe for concurrent use.
  class NoopTracerProvider < TracerProvider
    def do_tracer(scope : InstrumentationScope) : Tracer
      NOOP_TRACER
    end
  end

  # Preserves the parent's propagation identity without recording new spans.
  # Concurrency: immutable and safe for concurrent use.
  class NoopTracer < Tracer
    def enabled? : Bool
      false
    end

    def do_start_span(name : String, parent : Context, kind : SpanKind, attributes : Attributes,
                      links : Array(Link), start_time : Time?) : Span
      NoopTracer.parent_span(parent)
    end

    # :nodoc:
    def self.parent_span(parent : Context) : Span
      span = Trace.span(parent)
      span.class == NonRecordingSpan ? span : NonRecordingSpan.new(span.span_context)
    rescue ex
      OpenTelemetry.handle_error(ex, "Could not preserve parent span context")
      NonRecordingSpan::INVALID
    end
  end

  private NOOP_TRACER = NoopTracer.new
end
