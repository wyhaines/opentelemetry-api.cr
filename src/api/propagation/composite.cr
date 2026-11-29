module OpenTelemetry::Propagation
  # Applies a list of propagators in order, continuing past member failures.
  # When multiple members extract a value for the same concern, the last member
  # that installs a value wins.
  # Concurrency: immutable list; member propagators must support concurrent use.
  class Composite < TextMapPropagator
    def initialize(propagators : Enumerable(TextMapPropagator) = [] of TextMapPropagator)
      @propagators = [] of TextMapPropagator
      propagators.each { |propagator| @propagators << propagator }
    end

    def self.new(*propagators : TextMapPropagator) : Composite
      new(propagators.to_a)
    end

    def propagators : Array(TextMapPropagator)
      @propagators.dup
    end

    def inject(carrier, context : Context = Context.current, setter = DEFAULT_SETTER) : Nil
      @propagators.each do |propagator|
        propagator.inject(carrier, context, setter)
      rescue ex
        OpenTelemetry.handle_error(ex, "Composite member failed to inject propagation data")
      end
    end

    def extract(carrier, context : Context = Context.current, getter = DEFAULT_GETTER) : Context
      @propagators.each do |propagator|
        context = propagator.extract(carrier, context, getter)
      rescue ex
        OpenTelemetry.handle_error(ex, "Composite member failed to extract propagation data")
      end
      context
    end

    def fields : Array(String)
      fields = [] of String
      @propagators.each do |propagator|
        fields.concat(propagator.fields)
      rescue ex
        OpenTelemetry.handle_error(ex, "Composite member failed to list propagation fields")
      end
      fields.uniq!
    end
  end
end
