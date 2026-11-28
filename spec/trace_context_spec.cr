require "./spec_helper"
require "http/headers"

private TRACE_ID    = "4bf92f3577b34da6a3ce929d0e0e4736"
private SPAN_ID     = "00f067aa0ba902b7"
private TRACEPARENT = "00-#{TRACE_ID}-#{SPAN_ID}-01"

private struct TraceContextFailingGetter
  def get(carrier, key : String) : String?
    raise "getter failed"
  end
end

private struct TraceContextFailingSetter
  def set(carrier, key : String, value : String) : Nil
    raise "setter failed"
  end
end

describe OpenTelemetry::Propagation::TraceContext do
  it "rejects malformed traceparent prefixes without changing the context" do
    propagator = OpenTelemetry::Propagation::TraceContext.new
    base = OpenTelemetry::Trace.with_span(OpenTelemetry::Trace.non_recording_span(APISpec.span_context), OpenTelemetry::Context.root)
    invalid = [
      "00/#{TRACE_ID}-#{SPAN_ID}-01",
      "00-#{TRACE_ID}/#{SPAN_ID}-01",
      "00-#{TRACE_ID}-#{SPAN_ID}/01",
      "00-#{TRACE_ID}-#{SPAN_ID}-0A",
      "ff-#{TRACE_ID}-#{SPAN_ID}-01",
      "0A-#{TRACE_ID}-#{SPAN_ID}-01",
      "00-#{TRACE_ID.upcase}-#{SPAN_ID}-01",
      "00-#{TRACE_ID}-#{SPAN_ID.upcase}-01",
      "00-#{"0" * 32}-#{SPAN_ID}-01",
      "00-#{TRACE_ID}-#{"0" * 16}-01",
      "#{TRACEPARENT}-extension",
      "01-#{TRACE_ID}-#{SPAN_ID}-01extension",
      TRACEPARENT.byte_slice(0, 54),
      "",
    ]
    APISpec.diagnostics do |reports|
      invalid.each do |header|
        propagator.extract({"traceparent" => header}, base).should eq(base)
      end
      reports.size.should eq(invalid.size)
    end
  end

  it "reads the first traceparent, preserving all future-version flags and ignoring extensions" do
    headers = HTTP::Headers.new
    headers.add("traceparent", "01-#{TRACE_ID}-#{SPAN_ID}-a7-opaque-extra")
    headers.add("traceparent", TRACEPARENT)
    key = OpenTelemetry::Context.create_key("test", String)
    base = OpenTelemetry::Context.root.with_value(key, "kept")
    result = OpenTelemetry::Propagation::TraceContext.new.extract(headers, base)
    span = OpenTelemetry::Trace.span(result)
    span.recording?.should be_false
    span.span_context.remote?.should be_true
    span.span_context.hex_trace_id.should eq(TRACE_ID)
    span.span_context.hex_span_id.should eq(SPAN_ID)
    span.span_context.trace_flags.value.should eq(0xa7)
    result[key]?.should eq("kept")

    headers["traceparent"] = "01-#{TRACE_ID}-#{SPAN_ID}-00"
    OpenTelemetry::Trace.span(OpenTelemetry::Propagation::TraceContext.new.extract(headers, base)).span_context.remote?.should be_true
  end

  it "combines split tracestate in wire order and accepts empty members" do
    headers = HTTP::Headers.new
    headers.add("traceparent", TRACEPARENT)
    headers.add("tracestate", "a=1, ,")
    headers.add("TraceState", "b=2,c=3")
    result = OpenTelemetry::Propagation::TraceContext.new.extract(headers, OpenTelemetry::Context.root)
    OpenTelemetry::Trace.span(result).span_context.trace_state.to_header.should eq("a=1,b=2,c=3")
  end

  it "discards oversized or invalid tracestate and keeps a valid remote traceparent" do
    propagator = OpenTelemetry::Propagation::TraceContext.new
    APISpec.diagnostics do |reports|
      [Array.new(33) { |i| "v#{i}=1" }.join(','), "a=1,invalid"].each do |state|
        result = propagator.extract({"traceparent" => TRACEPARENT, "tracestate" => state}, OpenTelemetry::Context.root)
        parent = OpenTelemetry::Trace.span(result).span_context
        parent.remote?.should be_true
        parent.trace_state.should be_empty
      end
      reports.size.should eq(2)
    end
  end

  it "injects only the explicit context and emits only the defined trace flags" do
    propagator = OpenTelemetry::Propagation::TraceContext.new
    ambient = OpenTelemetry::Trace.non_recording_span(APISpec.span_context(9_u64))
    flags = OpenTelemetry::Trace::TraceFlags.new(0xff_u8)
    chosen = OpenTelemetry::Trace.non_recording_span(APISpec.span_context(2_u64, trace_flags: flags, trace_state: OpenTelemetry::Trace::TraceState.parse("a=1")))
    root = OpenTelemetry::Context.root
    target = {} of String => String
    OpenTelemetry::Trace.with_span(ambient) do
      propagator.inject(target, root)
      target.should be_empty
      propagator.inject(target, OpenTelemetry::Trace.with_span(chosen, root))
    end
    propagator.fields.should eq(["traceparent", "tracestate"])
    target.should eq({"traceparent" => "00-00000000000000000000000000000002-0000000000000002-03", "tracestate" => "a=1"})
  end

  it "contains failures from custom adapters" do
    propagator = OpenTelemetry::Propagation::TraceContext.new
    base = OpenTelemetry::Context.root
    source = OpenTelemetry::Trace.with_span(OpenTelemetry::Trace.non_recording_span(APISpec.span_context), base)
    APISpec.diagnostics do |reports|
      propagator.extract(nil, base, TraceContextFailingGetter.new).should eq(base)
      propagator.inject(nil, source, TraceContextFailingSetter.new)
      reports.map { |report| report[0].try(&.message) }.should eq(["getter failed", "setter failed"])
    end
  end
end
