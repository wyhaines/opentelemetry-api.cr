require "./spec_helper"

describe OpenTelemetry::Trace::Link do
  it "captures its context and a snapshot of its attributes" do
    context = APISpec.span_context
    input = {"bytes" => Bytes[1]}
    link = OpenTelemetry::Trace::Link.new(context, input)
    input["bytes"][0] = 0_u8
    link.span_context.should eq(context)
    link.attributes["bytes"]?.should eq(OpenTelemetry::AnyValue.new(Bytes[1]))
  end

  it "retains invalid contexts with attributes or tracestate" do
    span = APISpec::RecordingSpan.new("span", APISpec.span_context)
    invalid = OpenTelemetry::Trace::SpanContext::INVALID
    state = OpenTelemetry::Trace::TraceState.parse("vendor=value")
    with_state = OpenTelemetry::Trace::SpanContext.new(trace_id: invalid.trace_id, span_id: invalid.span_id, trace_state: state)
    span.add_link(invalid)
    span.add_link(invalid, {reason: "known"})
    span.add_link(with_state)
    span.links.map(&.span_context).should eq([invalid, with_state])
  end

  it "filters creation-time links before handing them to the tracer SPI" do
    tracer = APISpec::RecordingTracer.new
    invalid = APISpec::Trace::SpanContext::INVALID
    state = APISpec::Trace::TraceState.parse("vendor=value")
    with_state = APISpec::Trace::SpanContext.new(trace_id: invalid.trace_id, span_id: invalid.span_id, trace_state: state)
    valid_link = APISpec::Trace::Link.new(APISpec.span_context)
    rejected = APISpec::Trace::Link.new(invalid)
    with_attributes = APISpec::Trace::Link.new(invalid, {reason: "known"})
    with_tracestate = APISpec::Trace::Link.new(with_state)

    span = tracer.start_span("work", links: [valid_link, rejected, with_attributes, with_tracestate]).as(APISpec::RecordingSpan)
    span.links.should eq([valid_link, with_attributes, with_tracestate])
  end
end
