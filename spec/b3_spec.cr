require "./spec_helper"
require "http/headers"

private B3_TRACE_ID       = "463ac35c9f6413ad48485a3953bb6124"
private B3_TRACE_ID_SHORT = "48485a3953bb6124"
private B3_SPAN_ID        = "a2fb4a1d1a96d312"
private B3_PARENT_ID      = "0020000000000001"

describe OpenTelemetry::Propagation::B3 do
  it "extracts the single header ahead of multi headers and pads a 64-bit trace ID" do
    source = {
      "b3"           => "#{B3_TRACE_ID_SHORT}-#{B3_SPAN_ID}-1-#{B3_PARENT_ID}",
      "X-B3-TraceId" => B3_TRACE_ID,
      "X-B3-SpanId"  => B3_PARENT_ID,
    }
    context = OpenTelemetry::Propagation::B3.new.extract(source, OpenTelemetry::Context.root)
    parent = OpenTelemetry::Trace.span(context).span_context
    parent.hex_trace_id.should eq("0000000000000000#{B3_TRACE_ID_SHORT}")
    parent.hex_span_id.should eq(B3_SPAN_ID)
    parent.remote?.should be_true
    parent.sampled?.should be_true
  end

  it "extracts both formats regardless of injection format and accepts deferred sampling" do
    multi = OpenTelemetry::Propagation::B3.new(OpenTelemetry::Propagation::B3::Format::Multi)
    root = OpenTelemetry::Context.root
    single_extracted = multi.extract({"b3" => "#{B3_TRACE_ID}-#{B3_SPAN_ID}"}, root)
    single_parent = OpenTelemetry::Trace.span(single_extracted).span_context
    single_parent.remote?.should be_true
    single_parent.sampled?.should be_false

    headers = HTTP::Headers.new
    headers["x-b3-traceid"] = B3_TRACE_ID
    headers["x-b3-spanid"] = B3_SPAN_ID
    headers["x-b3-sampled"] = "0"
    multi_parent = OpenTelemetry::Trace.span(OpenTelemetry::Propagation::B3.new.extract(headers, root)).span_context
    multi_parent.remote?.should be_true
    multi_parent.sampled?.should be_false
    multi_parent.hex_trace_id.should eq(B3_TRACE_ID)
    multi_parent.hex_span_id.should eq(B3_SPAN_ID)
  end

  it "accepts legacy true and false sampling decisions in multi headers" do
    b3 = OpenTelemetry::Propagation::B3.new
    {"true" => true, "false" => false}.each do |sampled, expected|
      headers = {"X-B3-TraceId" => B3_TRACE_ID, "X-B3-SpanId" => B3_SPAN_ID, "X-B3-Sampled" => sampled}
      extracted = b3.extract(headers, APISpec::Context.root)
      span = APISpec::Trace.span(extracted).span_context
      span.remote?.should be_true
      span.hex_trace_id.should eq(B3_TRACE_ID)
      span.hex_span_id.should eq(B3_SPAN_ID)
      span.sampled?.should eq(expected)
    end
  end

  it "retains debug from both formats, sets sampled, and forwards the child span ID" do
    single = OpenTelemetry::Propagation::B3.new
    multi = OpenTelemetry::Propagation::B3.new(OpenTelemetry::Propagation::B3::Format::Multi)
    sources = [
      {"b3" => "#{B3_TRACE_ID}-#{B3_SPAN_ID}-d"},
      {"X-B3-TraceId" => B3_TRACE_ID, "X-B3-SpanId" => B3_SPAN_ID, "X-B3-Flags" => "1", "X-B3-Sampled" => "0"},
    ]
    sources.each do |source|
      context = single.extract(source, OpenTelemetry::Context.root)
      parent = OpenTelemetry::Trace.span(context).span_context
      parent.remote?.should be_true
      parent.sampled?.should be_true
      child = OpenTelemetry::Trace::SpanContext.new(trace_id: parent.trace_id, span_id: OpenTelemetry::Trace::SpanId.new(5_u64))
      context = OpenTelemetry::Trace.with_span(OpenTelemetry::Trace.non_recording_span(child), context)

      target = {} of String => String
      single.inject(target, context)
      target.should eq({"b3" => "#{B3_TRACE_ID}-0000000000000005-d"})
      target.clear
      multi.inject(target, context)
      target.should eq({"X-B3-TraceId" => B3_TRACE_ID, "X-B3-SpanId" => "0000000000000005", "X-B3-Flags" => "1"})
    end
  end

  it "propagates sampling-only input without installing a span" do
    single = OpenTelemetry::Propagation::B3.new
    multi = OpenTelemetry::Propagation::B3.new(OpenTelemetry::Propagation::B3::Format::Multi)
    root = OpenTelemetry::Context.root
    {"0" => {"X-B3-Sampled" => "0"}, "1" => {"X-B3-Sampled" => "1"}, "d" => {"X-B3-Flags" => "1"}}.each do |state, multi_headers|
      from_single = multi.extract({"b3" => state}, root)
      from_multi = single.extract(multi_headers, root)
      OpenTelemetry::Trace.span(from_single).span_context.valid?.should be_false
      OpenTelemetry::Trace.span(from_multi).span_context.valid?.should be_false
      target = {} of String => String
      multi.inject(target, from_single)
      target.should eq(multi_headers)
      target.clear
      single.inject(target, from_multi)
      target.should eq({"b3" => state})
    end
  end

  it "keeps debug on its trace when a later composite member selects another trace" do
    b3 = OpenTelemetry::Propagation::B3.new
    trace_context = OpenTelemetry::Propagation::TraceContext.new
    composite = OpenTelemetry::Propagation::Composite.new(b3, trace_context)
    other = APISpec.span_context
    source = {
      "b3"          => "#{B3_TRACE_ID}-#{B3_SPAN_ID}-d",
      "traceparent" => "00-#{other.hex_trace_id}-#{other.hex_span_id}-00",
    }
    target = {} of String => String
    composite.inject(target, composite.extract(source, APISpec::Context.root))
    target["b3"].should eq("#{other.hex_trace_id}-#{other.hex_span_id}-0")
    target["traceparent"].should eq(source["traceparent"])

    reverse = OpenTelemetry::Propagation::Composite.new(trace_context, b3)
    reverse.inject(target, reverse.extract(source, APISpec::Context.root))
    target["b3"].should eq(source["b3"])
    target["traceparent"].should eq("00-#{B3_TRACE_ID}-#{B3_SPAN_ID}-01")
  end

  it "does not carry trace-bound debug into a new root" do
    b3 = OpenTelemetry::Propagation::B3.new
    debug = b3.extract({"b3" => "#{B3_TRACE_ID}-#{B3_SPAN_ID}-d"}, APISpec::Context.root)
    root = APISpec::Trace.with_span(APISpec::Trace::NonRecordingSpan::INVALID, debug)
    target = {} of String => String
    b3.inject(target, root)
    target.should be_empty

    span = APISpec.span_context
    b3.inject(target, APISpec::Trace.with_span(APISpec::Trace.non_recording_span(span), root))
    target["b3"].should eq("#{span.hex_trace_id}-#{span.hex_span_id}-0")
  end

  it "forwards ID-less debug only while there is no valid span" do
    b3 = OpenTelemetry::Propagation::B3.new
    debug = b3.extract({"b3" => "d"}, APISpec::Context.root)
    target = {} of String => String
    b3.inject(target, debug)
    target["b3"].should eq("d")

    span = APISpec.span_context
    b3.inject(target, APISpec::Trace.with_span(APISpec::Trace.non_recording_span(span), debug))
    target["b3"].should eq("#{span.hex_trace_id}-#{span.hex_span_id}-0")
  end

  it "preserves context for malformed inputs and does not fall back from a present single header" do
    propagator = OpenTelemetry::Propagation::B3.new
    root = OpenTelemetry::Context.root
    base = propagator.extract({"b3" => "#{B3_TRACE_ID}-#{B3_SPAN_ID}-d"}, root)
    invalid = [
      {"b3" => "", "X-B3-TraceId" => B3_TRACE_ID, "X-B3-SpanId" => B3_SPAN_ID},
      {"b3" => "#{B3_TRACE_ID}-#{B3_SPAN_ID}-"},
      {"b3" => "#{B3_TRACE_ID}-#{B3_SPAN_ID}-x"},
      {"b3" => "#{"0" * 32}-#{B3_SPAN_ID}-0"},
      {"b3" => "#{B3_TRACE_ID_SHORT.upcase}-#{B3_SPAN_ID}-0"},
      {"b3" => "#{B3_TRACE_ID}-#{"0" * 16}-1"},
      {"b3" => "#{B3_TRACE_ID}-#{B3_SPAN_ID}-1-malformed"},
      {"b3" => "#{B3_TRACE_ID}-#{B3_SPAN_ID}-1-#{B3_PARENT_ID}-extra"},
      {"X-B3-TraceId" => B3_TRACE_ID},
      {"X-B3-SpanId" => B3_SPAN_ID, "X-B3-Sampled" => "1"},
      {"X-B3-TraceId" => B3_TRACE_ID, "X-B3-SpanId" => B3_SPAN_ID, "X-B3-Sampled" => ""},
      {"X-B3-Sampled" => "d"},
      {"X-B3-TraceId" => B3_TRACE_ID, "X-B3-SpanId" => B3_SPAN_ID, "X-B3-ParentSpanId" => "-"},
    ]
    APISpec.diagnostics do |reports|
      invalid.each { |headers| propagator.extract(headers, base).should eq(base) }
      propagator.extract({} of String => String, base).should eq(base)
      reports.size.should eq(invalid.size)
    end
  end

  it "replaces prior debug with the extracted sampling decision and injects the explicit context only" do
    single = OpenTelemetry::Propagation::B3.new
    multi = OpenTelemetry::Propagation::B3.new(OpenTelemetry::Propagation::B3::Format::Multi)
    root = OpenTelemetry::Context.root
    ambient = single.extract({"b3" => "#{B3_TRACE_ID}-#{B3_SPAN_ID}-d"}, root)
    chosen = single.extract({"b3" => "#{B3_TRACE_ID}-#{B3_SPAN_ID}-0"}, ambient)
    target = {} of String => String

    OpenTelemetry::Context.with(ambient) do
      single.inject(target, root)
      target.should be_empty
      multi.inject(target, chosen)
    end
    target.should eq({"X-B3-TraceId" => B3_TRACE_ID, "X-B3-SpanId" => B3_SPAN_ID, "X-B3-Sampled" => "0"})
    single.fields.should eq(["b3"])
    multi.fields.should eq(["X-B3-TraceId", "X-B3-SpanId", "X-B3-Sampled", "X-B3-Flags"])
  end
end
