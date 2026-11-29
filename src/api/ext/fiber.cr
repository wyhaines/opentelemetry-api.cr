class Fiber
  # :nodoc:
  @otel_context : ::OpenTelemetry::Context? = Fiber.otel_inherited_context
  # :nodoc:
  @otel_frame : ::OpenTelemetry::Context::Token? = nil

  # :nodoc:
  property otel_context : ::OpenTelemetry::Context?
  # :nodoc:
  property otel_frame : ::OpenTelemetry::Context::Token?

  # :nodoc:
  property otel_handling_error : Bool = false

  # :nodoc:
  def self.otel_inherited_context : ::OpenTelemetry::Context?
    Thread.current?.try(&.current_fiber?).try(&.otel_context)
  end
end
