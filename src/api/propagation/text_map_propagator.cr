module OpenTelemetry::Propagation
  # Injects and extracts Context through a carrier of string keys and values.
  # Concurrency: implementations must be safe for concurrent use.
  abstract class TextMapPropagator
    abstract def inject(carrier, context : Context = Context.current, setter = DEFAULT_SETTER) : Nil

    # Implementations report errors and return *context* on invalid input.
    abstract def extract(carrier, context : Context = Context.current, getter = DEFAULT_GETTER) : Context

    abstract def fields : Array(String)

    private def combined_header(carrier, key : String, getter) : String?
      if getter.responds_to?(:get_all)
        values = getter.get_all(carrier, key)
        values.join(',') unless values.empty?
      else
        getter.get(carrier, key)
      end
    end
  end
end
