module OpenTelemetry::Trace
  # A write-only span API. Implementations control the span lifetime and its recorded data.
  # Concurrency: safe for concurrent use. Implementers must preserve this guarantee.
  abstract class Span
    # Returns the span's immutable propagation identity.
    abstract def span_context : SpanContext

    abstract def recording? : Bool

    def set_attribute(key : String, value) : self
      if recording?
        if key.empty?
          OpenTelemetry.handle_error(message: "Dropped empty attribute key", severity: :warn)
        else
          do_set_attribute(key, AnyValue.new(value))
        end
      end
      self
    rescue ex
      OpenTelemetry.handle_error(ex, "Could not set span attribute")
      self
    end

    def []=(key : String, value) : Nil
      set_attribute(key, value)
    end

    def set_attributes(attributes) : self # ameba:disable Naming/AccessorMethodName
      if recording?
        Attributes.from(attributes).each do |key, value|
          do_set_attribute(key, value)
        end
      end
      self
    rescue ex
      OpenTelemetry.handle_error(ex, "Could not set span attributes")
      self
    end

    def add_event(name : String, attributes = nil, *, timestamp : Time? = nil) : self
      do_add_event(name, Attributes.from(attributes), timestamp) if recording?
      self
    rescue ex
      OpenTelemetry.handle_error(ex, "Could not add span event")
      self
    end

    # Builds event attributes while the span is recording.
    def add_event(name : String, *, timestamp : Time? = nil, & : Attributes::Builder ->) : self
      recording = begin
        recording?
      rescue ex
        OpenTelemetry.handle_error(ex, "Could not check whether span is recording")
        false
      end
      return self unless recording

      builder = Attributes::Builder.new
      yield builder
      add_event(name, builder.build, timestamp: timestamp)
    end

    # Adds a link. Pass links available at creation as `links:` so head samplers can see them.
    def add_link(span_context : SpanContext, attributes = nil) : self
      if recording?
        link = Link.new(span_context, attributes)
        if span_context.valid? || !link.attributes.empty? || !span_context.trace_state.empty?
          do_add_link(link)
        end
      end
      self
    rescue ex
      OpenTelemetry.handle_error(ex, "Could not add span link")
      self
    end

    def set_status(code : Status::Code, description : String? = nil) : self
      self.status = Status.new(code, description || "")
      self
    end

    def status=(status : Status) : Status
      do_set_status(status) if !status.code.unset? && recording?
      status
    rescue ex
      OpenTelemetry.handle_error(ex, "Could not set span status")
      status
    end

    def error!(description : String? = nil) : self
      set_status(Status::Code::Error, description)
    end

    def ok! : self
      set_status(Status::Code::Ok)
    end

    def name=(name : String) : String
      update_name(name)
      name
    end

    def update_name(name : String) : self
      do_update_name(name) if recording?
      self
    rescue ex
      OpenTelemetry.handle_error(ex, "Could not update span name")
      self
    end

    # Records an exception event. Supplied attributes take precedence over the generated fields.
    def record_exception(exception : Exception, attributes = nil, *, timestamp : Time? = nil) : self
      if recording?
        generated = Attributes.from({
          "exception.type":       exception.class.name,
          "exception.message":    exception.message,
          "exception.stacktrace": exception.backtrace?.try(&.join('\n')),
        })
        do_add_event("exception", generated.merge(Attributes.from(attributes)), timestamp)
      end
      self
    rescue ex
      OpenTelemetry.handle_error(ex, "Could not record span exception")
      self
    end

    # Ends the span once without changing any active context.
    def end(end_time : Time? = nil) : Nil
      do_end(end_time)
    rescue ex
      OpenTelemetry.handle_error(ex, "Could not end span")
    end

    # SPI: implementers override. Applications call `set_attribute` or `set_attributes`.
    abstract def do_set_attribute(key : String, value : AnyValue) : Nil

    # SPI: implementers override. Applications call `add_event`.
    abstract def do_add_event(name : String, attributes : Attributes, timestamp : Time?) : Nil

    # SPI: implementers override. Applications call `add_link`.
    abstract def do_add_link(link : Link) : Nil

    # SPI: implementers override. Applications call `set_status`. Ignore changes after OK.
    abstract def do_set_status(status : Status) : Nil

    # SPI: implementers override. Applications call `update_name`.
    abstract def do_update_name(name : String) : Nil

    # SPI: implementers override. Applications call `end`. Ignore repeated calls.
    abstract def do_end(end_time : Time?) : Nil
  end
end
