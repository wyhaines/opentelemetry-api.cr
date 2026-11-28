module OpenTelemetry
  # :nodoc:
  # A single published configuration for tracing and propagation.
  # Concurrency: immutable and safe to share.
  class Registration
    getter tracer_provider : Trace::TracerProvider
    getter propagator : Propagation::TextMapPropagator
    getter owner : Trace::TracerProvider?

    def initialize(@tracer_provider : Trace::TracerProvider, @propagator : Propagation::TextMapPropagator,
                   @owner : Trace::TracerProvider? = nil)
    end
  end

  private PROXY_PROVIDER = Trace::ProxyTracerProvider.new
  private NOOP_PROVIDER  = Trace::NoopTracerProvider.new
  private REGISTRATION   = Atomic(Registration).new(Registration.new(NOOP_PROVIDER, Propagation::Noop.new))

  # :nodoc:
  # Returns one consistent snapshot of the installed provider, propagator, and owner.
  def self.registration : Registration
    REGISTRATION.get
  end

  # Returns the provider proxy, which follows changes to the installed registration.
  def self.tracer_provider : Trace::TracerProvider
    PROXY_PROVIDER
  end

  # Sets the provider and clears SDK ownership when the provider changes.
  def self.tracer_provider=(provider : Trace::TracerProvider) : Trace::TracerProvider
    return provider if provider.is_a?(Trace::ProxyTracerProvider)

    loop do
      current = registration
      return provider if current.tracer_provider.same?(provider)

      replacement = Registration.new(provider, current.propagator)
      _, published = REGISTRATION.compare_and_set(current, replacement)
      return provider if published
    end
  end

  def self.tracer(name : String?, version : String? = nil, *, schema_url : String? = nil,
                  attributes = nil) : Trace::Tracer
    tracer_provider.tracer(name, version, schema_url: schema_url, attributes: attributes)
  end

  def self.current_span : Trace::Span
    Trace.current_span
  end

  def self.propagator : Propagation::TextMapPropagator
    registration.propagator
  end

  # Sets the propagator while retaining the registered provider and its owner.
  def self.propagator=(propagator : Propagation::TextMapPropagator) : Propagation::TextMapPropagator
    loop do
      current = registration
      return propagator if current.propagator.same?(propagator)

      replacement = Registration.new(current.tracer_provider, propagator, current.owner)
      _, published = REGISTRATION.compare_and_set(current, replacement)
      return propagator if published
    end
  end

  # :nodoc:
  # SPI for SDKs. Publishes a full registration and returns the exact displaced snapshot.
  def self.register(*, tracer_provider : Trace::TracerProvider, propagator : Propagation::TextMapPropagator,
                    owner : Trace::TracerProvider? = nil) : Registration
    if tracer_provider.is_a?(Trace::ProxyTracerProvider)
      OpenTelemetry.handle_error(message: "Cannot register the tracer provider proxy as a delegate", severity: :warn)
      tracer_provider = NOOP_PROVIDER
      owner = nil
    end
    REGISTRATION.swap(Registration.new(tracer_provider, propagator, owner))
  end
end
