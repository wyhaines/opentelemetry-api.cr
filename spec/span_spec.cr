require "./spec_helper"

describe OpenTelemetry::Trace::Span do
  it "omits missing or empty generated exception fields" do
    span = APISpec::RecordingSpan.new("work", APISpec.span_context)
    [Exception.new, Exception.new(""), Exception.new("expected")].each do |exception|
      span.record_exception(exception)
    end
    first, second, third = span.events.map(&.[1])
    first.keys.should eq(["exception.type"])
    second.keys.should eq(["exception.type"])
    third.keys.should eq(["exception.type", "exception.message"])
    third["exception.message"]?.try(&.as_s?).should eq("expected")
  end

  it "records a class-and-message header followed by the backtrace and honors caller overrides" do
    span = APISpec::RecordingSpan.new("work", APISpec.span_context)
    exception = expect_raises(ArgumentError) { raise ArgumentError.new("work failed") }
    span.record_exception(exception, {"exception.message" => "overridden"})
    name, attributes, _ = span.events.first
    name.should eq("exception")
    attributes["exception.type"]?.try(&.as_s?).should eq("ArgumentError")
    attributes["exception.message"]?.try(&.as_s?).should eq("overridden")
    attributes["exception.stacktrace"]?.try(&.as_s?).should eq((["ArgumentError: work failed"] + exception.backtrace).join('\n'))
  end

  it "forwards explicit timestamps for span start, both event overloads, exceptions, and span end" do
    tracer = APISpec::RecordingTracer.new
    start_time = Time.utc(2020, 1, 2, 10)
    span = tracer.start_span("work", start_time: start_time).as(APISpec::RecordingSpan)
    span.add_event("first", {detail: "first"}, timestamp: start_time + 1.second)
    span.add_event("second", timestamp: start_time + 2.seconds) { |builder| builder["detail"] = "second" }
    span.record_exception(ArgumentError.new("failed"), timestamp: start_time + 3.seconds)
    span.end(start_time + 4.seconds)

    tracer.start_time.should eq(start_time)
    span.events.map { |name, _, timestamp| {name, timestamp} }.should eq([
      {"first", start_time + 1.second},
      {"second", start_time + 2.seconds},
      {"exception", start_time + 3.seconds},
    ])
    span.end_time.should eq(start_time + 4.seconds)
  end
end
