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

  it "reports errors from span hooks and propagates exceptions raised by the event builder block" do
    span = BrokenSpan.new("broken", APISpec.span_context)
    APISpec.diagnostics do |reports|
      span.add_event("broken").should be(span)
      span.end
      expect_raises(ArgumentError, "builder failed") do
        span.add_event("block") { |_builder| raise ArgumentError.new("builder failed") }
      end
      reports.map { |report| report[0].try(&.message) }.should eq(["event failed", "end failed"])
    end
  end
end
