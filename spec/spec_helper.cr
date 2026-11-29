require "spec"
require "../src/opentelemetry-api"

module APISpec
  alias Trace = OpenTelemetry::Trace
  alias Propagation = OpenTelemetry::Propagation
  alias Context = OpenTelemetry::Context
  alias Attributes = OpenTelemetry::Attributes
  alias AnyValue = OpenTelemetry::AnyValue

  def self.diagnostics(&)
    previous = OpenTelemetry.error_handler
    reports = [] of {Exception?, String?, Log::Severity}
    OpenTelemetry.error_handler = OpenTelemetry::ProcErrorHandler.new do |exception, message, severity|
      reports << {exception, message, severity}
    end
    yield reports
  ensure
    OpenTelemetry.error_handler = previous if previous
  end

  def self.with_registration(&)
    previous = OpenTelemetry.registration
    yield
  ensure
    if previous
      OpenTelemetry.register(tracer_provider: previous.tracer_provider, propagator: previous.propagator, owner: previous.owner)
    end
  end

  def self.span_context(id = 1_u64, *, remote = false, trace_flags : Trace::TraceFlags = Trace::TraceFlags::None, trace_state = Trace::TraceState::EMPTY)
    Trace::SpanContext.new(trace_id: Trace::TraceId.new(0_u64, id), span_id: Trace::SpanId.new(id), remote: remote, trace_flags: trace_flags, trace_state: trace_state)
  end

  class RecordingSpan < Trace::Span
    getter span_context : Trace::SpanContext
    getter attributes = Attributes::Builder.new
    getter events = [] of {String, Attributes, Time?}
    getter links = [] of Trace::Link
    getter status : Trace::Status = Trace::Status::UNSET
    getter name : String
    getter ended = false
    getter end_time : Time?

    def initialize(@name : String, @span_context : Trace::SpanContext)
    end

    def recording? : Bool
      !@ended
    end

    def do_set_attribute(key : String, value : AnyValue) : Nil
      @attributes[key] = value
    end

    def do_add_event(name : String, attributes : Attributes, timestamp : Time?) : Nil
      @events << {name, attributes, timestamp}
    end

    def do_add_link(link : Trace::Link) : Nil
      @links << link
    end

    def do_set_status(status : Trace::Status) : Nil
      @status = status unless @status.code.ok?
    end

    def do_update_name(name : String) : Nil
      @name = name
    end

    def do_end(end_time : Time?) : Nil
      @end_time = end_time
      @ended = true
    end
  end

  class RecordingTracer < Trace::Tracer
    getter parent : Context?
    getter started : RecordingSpan?
    getter start_time : Time?

    def initialize(@id = 1_u64)
    end

    def enabled? : Bool
      true
    end

    def do_start_span(name : String, parent : Context, kind : Trace::SpanKind, attributes : Attributes,
                      links : Array(Trace::Link), start_time : Time?) : Trace::Span
      @parent = parent
      @start_time = start_time
      span = RecordingSpan.new(name, APISpec.span_context(@id))
      span.set_attributes(attributes)
      span.links.concat(links)
      @started = span
    end
  end

  class RecordingProvider < Trace::TracerProvider
    getter scopes = Channel(OpenTelemetry::InstrumentationScope).new(32)
    getter resolutions = Atomic(Int32).new(0)

    def initialize(@id = 1_u64)
    end

    def do_tracer(scope : OpenTelemetry::InstrumentationScope) : Trace::Tracer
      @resolutions.add(1)
      @scopes.send(scope)
      RecordingTracer.new(@id)
    end
  end
end
