module OpenTelemetry::Trace
  # Associates a span with another SpanContext and optional attributes.
  # Concurrency: immutable and safe to share.
  struct Link
    getter span_context : SpanContext
    getter attributes : Attributes

    def initialize(@span_context : SpanContext, attributes = nil)
      @attributes = Attributes.from(attributes)
    end

    def_equals_and_hash @span_context, @attributes
  end
end
