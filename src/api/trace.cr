# Span creation, identity, and interaction with the current context.
# Concurrency: the current span follows the owning fiber's context.
module OpenTelemetry::Trace
  private SPAN_KEY = Context.create_key("opentelemetry.span", Span)

  # Looks up the span carried by *context*.
  def self.span(context : Context) : Span
    context[SPAN_KEY]? || NonRecordingSpan::INVALID
  end

  def self.current_span : Span
    span(Context.current)
  end

  # Returns a context that carries *span*.
  def self.with_span(span : Span, context : Context = Context.current) : Context
    context.with_value(SPAN_KEY, span)
  end

  # Makes *span* current for the block and leaves its lifetime to the caller.
  def self.with_span(span : Span, & : Span -> U) : U forall U
    Context.with(with_span(span)) { yield span }
  end

  def self.non_recording_span(span_context : SpanContext) : Span
    NonRecordingSpan.new(span_context)
  end
end

require "./trace/span_id"
require "./trace/trace_id"
require "./trace/trace_flags"
require "./trace/trace_state"
require "./trace/span_context"
require "./trace/span_kind"
require "./trace/status"
require "./trace/link"
require "./trace/span"
require "./trace/non_recording_span"
require "./trace/tracer"
require "./trace/tracer_provider"
require "./trace/noop"
require "./trace/proxy"
