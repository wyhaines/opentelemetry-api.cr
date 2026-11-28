module OpenTelemetry::Propagation
  # A propagator that leaves carriers and contexts unchanged.
  # Concurrency: immutable and safe for concurrent use.
  class Noop < TextMapPropagator
    def inject(carrier, context : Context = Context.current, setter = DEFAULT_SETTER) : Nil
    end

    def extract(carrier, context : Context = Context.current, getter = DEFAULT_GETTER) : Context
      context
    end

    def fields : Array(String)
      [] of String
    end
  end
end
