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
end
