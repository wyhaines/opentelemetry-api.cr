module OpenTelemetry::Trace
  # Describes the role of a span in a trace.
  # Concurrency: immutable.
  enum SpanKind
    Internal
    Server
    Client
    Producer
    Consumer
  end
end
