module OpenTelemetry::Trace
  # Starts spans for an instrumentation scope.
  # Concurrency: safe for concurrent use. Implementers must preserve this guarantee.
  abstract class Tracer
    # Starts a span. Prefer passing attributes known at creation in `attributes:`
    # because samplers can only consider attributes supplied at span creation.
    # Pass links available at creation as `links:` to make them visible to head samplers.
    def start_span(name : String, *, context : Context? = nil, kind : SpanKind = SpanKind::Internal,
                   attributes = nil, links : Enumerable(Link)? = nil, start_time : Time? = nil) : Span
      parent = context || Context.current
      normalized_links = [] of Link
      links.try &.each do |link|
        if link.span_context.valid? || !link.attributes.empty? || !link.span_context.trace_state.empty?
          normalized_links << link
        end
      end
      do_start_span(name, parent, kind, Attributes.from(attributes), normalized_links, start_time)
    rescue ex
      OpenTelemetry.handle_error(ex, "Could not start span")
      NoopTracer.parent_span(parent || Context.root)
    end

    # Starts a span, activates it for the block, and ends it when the block exits.
    # Prefer passing attributes known at creation in `attributes:` because samplers
    # can only consider attributes supplied at span creation. Pass links available
    # at creation as `links:` to make them visible to head samplers.
    # Exceptions from the block propagate to the caller.
    def in_span(name : String, *, context : Context? = nil, kind : SpanKind = SpanKind::Internal,
                attributes = nil, links : Enumerable(Link)? = nil, start_time : Time? = nil,
                record_exception : Bool = true, & : Span -> U) : U forall U
      base = context || Context.current
      span = start_span(name, context: base, kind: kind, attributes: attributes, links: links, start_time: start_time)
      begin
        Context.with(Trace.with_span(span, base)) do
          yield span
        rescue ex
          if record_exception
            span.record_exception(ex)
            span.error!(ex.message)
          end
          raise ex
        end
      ensure
        span.end
      end
    end

    # Indicates whether creating spans can result in recording.
    # Call this before each span creation to skip expensive work when tracing is
    # disabled. The result can change between calls.
    abstract def enabled? : Bool

    # SPI: implementers override. Applications call `start_span` or `in_span`.
    abstract def do_start_span(name : String, parent : Context, kind : SpanKind, attributes : Attributes,
                               links : Array(Link), start_time : Time?) : Span
  end
end
