module OpenTelemetry::Trace
  # Carries a SpanContext without recording any span operations.
  # Concurrency: immutable and safe for concurrent use.
  class NonRecordingSpan < Span
    INVALID = new(SpanContext::INVALID)

    getter span_context : SpanContext

    def initialize(@span_context : SpanContext)
    end

    def recording? : Bool
      false
    end

    def do_set_attribute(key : String, value : AnyValue) : Nil
    end

    def do_add_event(name : String, attributes : Attributes, timestamp : Time?) : Nil
    end

    def do_add_link(link : Link) : Nil
    end

    def do_set_status(status : Status) : Nil
    end

    def do_update_name(name : String) : Nil
    end

    def do_end(end_time : Time?) : Nil
    end
  end
end
