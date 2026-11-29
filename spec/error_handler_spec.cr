require "./spec_helper"

private class BrokenSpan < APISpec::RecordingSpan
  def do_add_event(name : String, attributes : OpenTelemetry::Attributes, timestamp : Time?) : Nil
    raise "event failed"
  end

  def do_end(end_time : Time?) : Nil
    raise "end failed"
  end
end

describe OpenTelemetry::ErrorHandler do
  it "installs a replacement and swallows even a handler's own exception" do
    previous = OpenTelemetry.error_handler
    calls = [] of {Exception?, String?, Log::Severity}
    handler = OpenTelemetry::ProcErrorHandler.new do |exception, message, severity|
      calls << {exception, message, severity}
      raise "handler failed"
    end
    begin
      OpenTelemetry.error_handler = handler
      OpenTelemetry.error_handler.should be(handler)
      error = Exception.new("original")
      OpenTelemetry.handle_error(error, "diagnostic")
      OpenTelemetry.handle_error(message: "warning", severity: :warn)
      calls.should eq([{error, "diagnostic", Log::Severity::Error}, {nil, "warning", Log::Severity::Warn}])
    ensure
      OpenTelemetry.error_handler = previous
    end
  end

  it "drops re-entrant diagnostics and resets the guard after a handler raises" do
    previous = OpenTelemetry.error_handler
    calls = [] of String?
    handler = OpenTelemetry::ProcErrorHandler.new do |_exception, message, _severity|
      calls << message
      unless message == "nested"
        OpenTelemetry.handle_error(message: "nested")
        OpenTelemetry.handle_error(message: "nested")
        raise "handler failed"
      end
    end
    begin
      OpenTelemetry.error_handler = handler
      OpenTelemetry.handle_error(message: "first")
      OpenTelemetry.handle_error(message: "second")
      calls.should eq(["first", "second"])
    ensure
      OpenTelemetry.error_handler = previous
    end
  end

  it "allows an independent diagnostic on another fiber while a handler is active" do
    previous = OpenTelemetry.error_handler
    calls = Channel(String?).new(2)
    handler = OpenTelemetry::ProcErrorHandler.new do |_exception, message, _severity|
      calls.send(message)
      if message == "first"
        done = Channel(Nil).new
        spawn do
          OpenTelemetry.handle_error(message: "other fiber")
          done.send(nil)
        end
        done.receive
      end
    end
    begin
      OpenTelemetry.error_handler = handler
      OpenTelemetry.handle_error(message: "first")
      calls.close
      calls.receive?.should eq("first")
      calls.receive?.should eq("other fiber")
    ensure
      OpenTelemetry.error_handler = previous
    end
  end

  it "reports errors from span hooks" do
    span = BrokenSpan.new("broken", APISpec.span_context)
    APISpec.diagnostics do |reports|
      span.add_event("broken").should be(span)
      span.end
      reports.map { |report| report[0].try(&.message) }.should eq(["event failed", "end failed"])
    end
  end

  it "reports an event builder failure and skips the event" do
    span = APISpec::RecordingSpan.new("work", APISpec.span_context)
    error = ArgumentError.new("builder failed")
    APISpec.diagnostics do |reports|
      span.add_event("block") do |builder|
        builder["partial"] = true
        raise error
      end.should be(span)
      span.events.should be_empty
      reports.map(&.[0]).should eq([error])
    end
  end

  it "reports malformed remote headers at debug and local API misuse at warn" do
    root = APISpec::Context.root
    trace = APISpec::Propagation::TraceContext.new
    span = APISpec.span_context
    parent = "00-#{span.hex_trace_id}-#{span.hex_span_id}-00"
    APISpec.diagnostics do |reports|
      trace.extract({"traceparent" => "invalid"}, root).should eq(root)
      ["invalid", (0...33).join(',') { |i| "k#{i}=v" }].each do |state|
        extracted = trace.extract({"traceparent" => parent, "tracestate" => state}, root)
        remote = APISpec::Trace.span(extracted).span_context
        remote.remote?.should be_true
        remote.trace_state.should be_empty
      end
      APISpec::Propagation::B3.new.extract({"b3" => "invalid"}, root).should eq(root)
      APISpec::Propagation::W3CBaggage.new.extract({"baggage" => "invalid"}, root).should eq(root)
      APISpec::Trace::TraceState::EMPTY.set("INVALID", "v").should be_empty
      reports.map(&.[2]).should eq(Array.new(5, Log::Severity::Debug) + [Log::Severity::Warn])
    end
  end
end
