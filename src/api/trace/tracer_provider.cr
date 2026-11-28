module OpenTelemetry::Trace
  # Provides tracers for instrumentation scopes.
  # Concurrency: safe for concurrent use. Implementers must preserve this guarantee.
  abstract class TracerProvider
    # Retrieves a tracer. Missing and empty names use an empty scope name and emit a warning.
    def tracer(name : String?, version : String? = nil, *, schema_url : String? = nil, attributes = nil) : Tracer
      name = name || ""
      if name.empty?
        OpenTelemetry.handle_error(message: "Tracer name is empty", severity: :warn)
      end
      do_tracer(InstrumentationScope.new(name, version, schema_url, attributes))
    rescue ex
      OpenTelemetry.handle_error(ex, "Could not get tracer")
      NOOP_TRACER
    end

    # SPI: implementers override. Applications call `tracer`.
    abstract def do_tracer(scope : InstrumentationScope) : Tracer
  end
end
