module OpenTelemetry::Trace
  # Produces tracers that follow changes to the global registration.
  # Concurrency: immutable and safe for concurrent use.
  class ProxyTracerProvider < TracerProvider
    def do_tracer(scope : InstrumentationScope) : Tracer
      ProxyTracer.new(scope)
    end
  end

  # Resolves a tracer for its scope against the current registration.
  # Concurrency: safe for concurrent use. The cache is published atomically.
  class ProxyTracer < Tracer
    private class CacheEntry
      getter registration : Registration
      getter tracer : Tracer

      def initialize(@registration : Registration, @tracer : Tracer)
      end
    end

    @cache = Atomic(CacheEntry?).new(nil)

    def initialize(@scope : InstrumentationScope)
    end

    def enabled? : Bool
      resolve.enabled?
    rescue ex
      OpenTelemetry.handle_error(ex, "Could not check whether tracer is enabled")
      false
    end

    def do_start_span(name : String, parent : Context, kind : SpanKind, attributes : Attributes,
                      links : Array(Link), start_time : Time?) : Span
      resolve.do_start_span(name, parent, kind, attributes, links, start_time)
    end

    private def resolve : Tracer
      registration = OpenTelemetry.registration
      cached = @cache.get
      return cached.tracer if cached && cached.registration.same?(registration)

      tracer = registration.tracer_provider.do_tracer(@scope)
      if OpenTelemetry.registration.same?(registration)
        # A competing resolution may have published while the provider was running.
        @cache.compare_and_set(cached, CacheEntry.new(registration, tracer))
      end
      tracer
    end
  end
end
