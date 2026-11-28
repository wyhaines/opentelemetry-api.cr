# Interfaces for extracting and injecting values on a transport carrier.
# Concurrency: the built-in adapters are stateless and safe to share.
module OpenTelemetry::Propagation
  # Reads header-like carriers. Custom getters can implement the same methods for other carriers.
  # Concurrency: stateless. The caller is responsible for the carrier's concurrency rules.
  struct DefaultGetter
    # Returns the first value for *key*, or nil.
    def get(carrier, key : String) : String?
      if carrier.responds_to?(:get?)
        carrier.get?(key).try(&.first?)
      else
        case value = carrier[key]?
        when String        then value
        when Array(String) then value.first?
        end
      end
    rescue ex
      OpenTelemetry.handle_error(ex, "Could not get propagation value")
      nil
    end

    # Returns all values for *key* in carrier order.
    def get_all(carrier, key : String) : Array(String)
      value = carrier.responds_to?(:get?) ? carrier.get?(key) : carrier[key]?
      case value
      when String        then [value]
      when Array(String) then value.dup
      else                    [] of String
      end
    rescue ex
      OpenTelemetry.handle_error(ex, "Could not get propagation values")
      [] of String
    end

    def keys(carrier) : Array(String)
      if carrier.responds_to?(:keys)
        carrier.keys
      else
        carrier.map(&.[0])
      end
    rescue ex
      OpenTelemetry.handle_error(ex, "Could not get propagation keys")
      [] of String
    end
  end

  # Sets carrier entries through their index setter.
  # Concurrency: stateless. The caller is responsible for the carrier's concurrency rules.
  struct DefaultSetter
    def set(carrier, key : String, value : String) : Nil
      carrier[key] = value
    rescue ex
      OpenTelemetry.handle_error(ex, "Could not set propagation value")
    end
  end

  DEFAULT_GETTER = DefaultGetter.new
  DEFAULT_SETTER = DefaultSetter.new
end
