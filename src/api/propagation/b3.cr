module OpenTelemetry::Propagation
  # Extracts either B3 format and injects the configured format.
  # Forwards ID-less debug (`d`) when there is no active span with valid IDs.
  # ID-less debug leaves the local sampling decision to the sampler.
  # Concurrency: immutable and safe for concurrent use.
  class B3 < TextMapPropagator
    # Selects the B3 headers used for injection.
    # Concurrency: immutable.
    enum Format
      Single
      Multi
    end

    private record Extraction, span : Trace::SpanContext?, sampling : String?

    private B3_HEADER    = "b3"
    private TRACE_ID     = "X-B3-TraceId"
    private SPAN_ID      = "X-B3-SpanId"
    private PARENT_ID    = "X-B3-ParentSpanId"
    private SAMPLED      = "X-B3-Sampled"
    private FLAGS        = "X-B3-Flags"
    private DEBUG_KEY    = Context.create_key("opentelemetry.b3.debug", Trace::TraceId)
    private SAMPLING_KEY = Context.create_key("opentelemetry.b3.sampling", String)

    def initialize(@inject_format : Format = Format::Single)
    end

    def inject(carrier, context : Context = Context.current, setter = DEFAULT_SETTER) : Nil
      span = Trace.span(context).span_context
      sampling = if !span.valid?
                   context[SAMPLING_KEY]?
                 elsif context[DEBUG_KEY]? == span.trace_id
                   "d"
                 else
                   span.sampled? ? "1" : "0"
                 end
      return unless sampling

      if @inject_format.single?
        header = span.valid? ? "#{span.hex_trace_id}-#{span.hex_span_id}-#{sampling}" : sampling
        setter.set(carrier, B3_HEADER, header)
      else
        if span.valid?
          setter.set(carrier, TRACE_ID, span.hex_trace_id)
          setter.set(carrier, SPAN_ID, span.hex_span_id)
        end
        if sampling == "d"
          setter.set(carrier, FLAGS, "1")
        else
          setter.set(carrier, SAMPLED, sampling)
        end
      end
    rescue ex
      OpenTelemetry.handle_error(ex, "Could not inject B3 context")
    end

    def extract(carrier, context : Context = Context.current, getter = DEFAULT_GETTER) : Context
      if header = getter.get(carrier, B3_HEADER)
        with_extraction(context, parse_single(header))
      else
        extract_multi(carrier, context, getter)
      end
    rescue ex
      OpenTelemetry.handle_error(ex, "Could not extract B3 context")
      context
    end

    def fields : Array(String)
      @inject_format.single? ? [B3_HEADER] : [TRACE_ID, SPAN_ID, SAMPLED, FLAGS]
    end

    private def extract_multi(carrier, context : Context, getter) : Context
      trace_id = getter.get(carrier, TRACE_ID)
      span_id = getter.get(carrier, SPAN_ID)
      parent_id = getter.get(carrier, PARENT_ID)
      debug = getter.get(carrier, FLAGS) == "1"
      sampled = getter.get(carrier, SAMPLED) unless debug
      return context unless trace_id || span_id || parent_id || sampled || debug

      sampled = case sampled
                when "true"  then "1"
                when "false" then "0"
                else              sampled
                end
      parsed = parse(trace_id, span_id, debug ? "d" : sampled, parent_id) unless sampled == "d"
      with_extraction(context, parsed)
    end

    private def with_extraction(context : Context, parsed : Extraction?) : Context
      unless parsed
        OpenTelemetry.handle_error(message: "Invalid B3 header values", severity: :debug)
        return context
      end

      span, sampling = parsed.span, parsed.sampling
      context = if span && sampling == "d"
                  context.with_value(DEBUG_KEY, span.trace_id)
                else
                  context.without(DEBUG_KEY)
                end
      if span
        Trace.with_span(Trace.non_recording_span(span), context.without(SAMPLING_KEY))
      elsif sampling
        context.with_value(SAMPLING_KEY, sampling)
      else
        context
      end
    end

    private def parse_single(header : String) : Extraction?
      parts = header.split('-', 5)
      return parse(nil, nil, parts[0], nil) if parts.size == 1
      return if parts.size > 4

      parse(parts[0], parts[1], parts[2]?, parts[3]?)
    end

    private def parse(trace_hex : String?, span_hex : String?, sampling : String?, parent_hex : String?) : Extraction?
      return unless sampling.nil? || sampling.in?("0", "1", "d")
      if trace_hex.nil? && span_hex.nil? && parent_hex.nil?
        return Extraction.new(nil, sampling) if sampling
        return
      end
      return unless trace_hex && span_hex
      return if parent_hex && !Trace::SpanId.from_hex(parent_hex)

      if span = parse_span(trace_hex, span_hex, sampling)
        Extraction.new(span, sampling)
      end
    end

    private def parse_span(trace_hex : String, span_hex : String, sampling : String?) : Trace::SpanContext?
      trace_hex = "0000000000000000#{trace_hex}" if trace_hex.bytesize == 16
      trace_id = Trace::TraceId.from_hex(trace_hex)
      span_id = Trace::SpanId.from_hex(span_hex)
      return unless trace_id && trace_id.valid? && span_id && span_id.valid?

      flags = sampling.in?("1", "d") ? Trace::TraceFlags::Sampled : Trace::TraceFlags::None
      Trace::SpanContext.new(trace_id: trace_id, span_id: span_id, trace_flags: flags, remote: true)
    end
  end
end
