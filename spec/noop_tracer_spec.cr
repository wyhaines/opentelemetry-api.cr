require "./spec_helper"

private class CustomNonRecordingParent < OpenTelemetry::Trace::NonRecordingSpan
  getter ended = false

  def do_end(end_time : Time?) : Nil
    @ended = true
  end
end

describe OpenTelemetry::Trace::NoopTracer do
  it "returns an inert invalid span with no parent" do
    tracer = OpenTelemetry::Trace::NoopTracerProvider.new.tracer("test")
    tracer.enabled?.should be_false
    span = tracer.start_span("root", context: OpenTelemetry::Context.root)
    span.should be(OpenTelemetry::Trace::NonRecordingSpan::INVALID)
    span.recording?.should be_false
    span.span_context.valid?.should be_false
    span.add_event("expensive") { |_builder| fail "no-op span ran event builder" }
    span.set_attribute("key", "value").should be(span)
    span.add_event("event").should be(span)
    span.add_link(APISpec.span_context).should be(span)
    span.update_name("new").error!.ok!.should be(span)
    span.end
    span.end
  end

  it "returns the parent's non-recording span unchanged, including remote context" do
    tracer = OpenTelemetry::Trace::NoopTracer.new
    parent = OpenTelemetry::Trace.non_recording_span(APISpec.span_context(remote: true, trace_flags: :sampled))
    base = OpenTelemetry::Trace.with_span(parent, OpenTelemetry::Context.root)
    tracer.start_span("child", context: base).should be(parent)
    OpenTelemetry::Context.with(base) { tracer.start_span("child").should be(parent) }
  end

  it "preserves a recording parent's SpanContext without recording or ending it" do
    tracer = OpenTelemetry::Trace::NoopTracer.new
    parent = APISpec::RecordingSpan.new("parent", APISpec.span_context)
    base = OpenTelemetry::Trace.with_span(parent, OpenTelemetry::Context.root)
    span = tracer.start_span("child", context: base)
    span.should_not be(parent)
    span.span_context.should eq(parent.span_context)
    span.recording?.should be_false
    span.end
    parent.recording?.should be_true
  end

  it "keeps a custom non-recording parent's end hook separate from its child" do
    tracer = OpenTelemetry::Trace::NoopTracer.new
    parent = CustomNonRecordingParent.new(APISpec.span_context)
    base = OpenTelemetry::Trace.with_span(parent, APISpec::Context.root)
    child = tracer.in_span("child", context: base) { |span| span }

    parent.ended.should be_false
    child.should_not be(parent)
    child.span_context.should eq(parent.span_context)
  end
end
