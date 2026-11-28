require "./spec_helper"

describe OpenTelemetry::Trace::SpanContext do
  it "holds immutable ids, flags, tracestate and origin" do
    state = OpenTelemetry::Trace::TraceState.parse("vendor=value")
    flags = OpenTelemetry::Trace::TraceFlags::Sampled | OpenTelemetry::Trace::TraceFlags::Random
    context = APISpec.span_context(7_u64, trace_state: state, trace_flags: flags, remote: true)
    context.valid?.should be_true
    context.sampled?.should be_true
    context.remote?.should be_true
    context.trace_flags.random?.should be_true
    context.trace_flags.to_hex.should eq("03")
    context.trace_state.should eq(state)
    context.hex_trace_id.should eq("00000000000000000000000000000007")
    context.hex_span_id.should eq("0000000000000007")
    context.should eq(APISpec.span_context(7_u64, trace_state: state, trace_flags: flags, remote: true))
    context.should_not eq(APISpec.span_context(7_u64, trace_state: state, trace_flags: flags))
  end

  it "requires both ids to be valid and defaults to local and unsampled" do
    invalid = OpenTelemetry::Trace::SpanContext::INVALID
    invalid.valid?.should be_false
    invalid.remote?.should be_false
    invalid.sampled?.should be_false
    OpenTelemetry::Trace::SpanContext.new(trace_id: APISpec.span_context.trace_id, span_id: invalid.span_id).valid?.should be_false
    OpenTelemetry::Trace::SpanContext.new(trace_id: invalid.trace_id, span_id: APISpec.span_context.span_id).valid?.should be_false
  end
end
