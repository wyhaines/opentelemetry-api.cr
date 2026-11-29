require "./spec_helper"

describe OpenTelemetry::Trace::Tracer do
  it "activates and ends a span using the explicit context and preserving its baggage key" do
    # WP1b will use a private Context key for Baggage.
    baggage = OpenTelemetry::Context.create_key("baggage", String)
    base = OpenTelemetry::Context.root.with_value(baggage, "explicit").suppress_instrumentation
    tracer = APISpec::RecordingTracer.new
    previous = OpenTelemetry.current_span
    result = tracer.in_span("work", context: base) do |span|
      tracer.parent.should eq(base)
      OpenTelemetry.current_span.should be(span)
      OpenTelemetry::Context.current[baggage]?.should eq("explicit")
      OpenTelemetry::Context.current.instrumentation_suppressed?.should be_true
      span.recording?.should be_true
      42
    end
    result.should eq(42)
    tracer.started.try(&.ended).should be_true
    OpenTelemetry.current_span.should be(previous)
  end

  it "ends and restores on raise, including a NoReturn block, and records the exception and Error" do
    tracer = APISpec::RecordingTracer.new
    previous = OpenTelemetry.current_span
    exception = ArgumentError.new("work failed")
    raised = expect_raises(ArgumentError, "work failed") do
      tracer.in_span("work") { |_span| raise exception }
    end
    raised.same?(exception).should be_true
    OpenTelemetry.current_span.should be(previous)
    span = tracer.started || fail("expected a span")
    span.ended.should be_true
    span.status.should eq(OpenTelemetry::Trace::Status.error("work failed"))
    event, attributes, _ = span.events.first
    event.should eq("exception")
    attributes["exception.type"]?.try(&.as_s?).should eq("ArgumentError")
    attributes["exception.message"]?.try(&.as_s?).should eq("work failed")
    attributes["exception.stacktrace"]?.try(&.as_s?).should_not be_nil
  end

  it "ends and propagates when exception recording is disabled" do
    tracer = APISpec::RecordingTracer.new
    expect_raises(Exception, "disabled") do
      tracer.in_span("work", record_exception: false) { |_span| raise "disabled" }
    end
    span = tracer.started || fail("expected a span")
    span.ended.should be_true
    span.events.should be_empty
    span.status.should eq(OpenTelemetry::Trace::Status::UNSET)
  end

  it "leaves the active parent untouched when a child block raises" do
    tracer = APISpec::RecordingTracer.new
    parent = APISpec::RecordingSpan.new("parent", APISpec.span_context(2_u64))

    OpenTelemetry::Trace.with_span(parent) do
      expect_raises(Exception, "child failure") do
        tracer.in_span("child") { raise "child failure" }
      end
      OpenTelemetry.current_span.should be(parent)
      parent.recording?.should be_true
      parent.events.should be_empty
      parent.status.should eq(OpenTelemetry::Trace::Status::UNSET)
      child = tracer.started || fail("expected a child span")
      child.events.map(&.[0]).should eq(["exception"])
    end
  end

  it "activates an existing span through the Trace.with_span block helper without ending it" do
    previous = OpenTelemetry.current_span
    existing = APISpec::RecordingSpan.new("existing", APISpec.span_context)
    result = OpenTelemetry::Trace.with_span(existing) do |span|
      span.should be(existing)
      OpenTelemetry.current_span.should be(existing)
      "result"
    end
    result.should eq("result")
    OpenTelemetry.current_span.should be(previous)
    existing.recording?.should be_true
  end
end
