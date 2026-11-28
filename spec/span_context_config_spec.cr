require "./spec_helper"

describe OpenTelemetry::API::SpanContext::Config do
  it "defines #initialize" do
    config = OpenTelemetry::API::SpanContext::Config.new(
      Slice(UInt8).new(16),
      Slice(UInt8).new(8))
    config.trace_flags.value.should eq 0x00
    config.trace_id.should eq Slice(UInt8).new(16)
    config.span_id.should eq Slice(UInt8).new(8)
    config.parent_id.should be_nil

    config = OpenTelemetry::API::SpanContext::Config.new(
      Slice(UInt8).new(16),
      Slice(UInt8).new(8),
      Slice(UInt8).new(8))
    config.trace_id.should eq Slice(UInt8).new(16)
    config.span_id.should eq Slice(UInt8).new(8)
    config.parent_id.should eq Slice(UInt8).new(8)
  end

  it "inherits trace data and uses the previous span ID as the parent" do
    parent = OpenTelemetry::API::SpanContext.new(
      Bytes.new(16, 1), Bytes.new(8, 2), Bytes.new(8, 3),
      OpenTelemetry::API::TraceFlags::Sampled, {"vendor" => "blue"}, true)
    config = OpenTelemetry::API::SpanContext::Config.new(parent)
    config.should be_a(OpenTelemetry::API::AbstractSpanContext::AbstractConfig)
    config.trace_id.should eq parent.trace_id
    config.span_id.should eq Bytes.new(8, 0)
    config.parent_id.should eq parent.span_id
    config.trace_flags.should eq parent.trace_flags
    config.trace_state.should eq parent.trace_state
    config.remote.should be_true
  end

  it "defines #trace_id" do
    config = OpenTelemetry::API::SpanContext::Config.new(
      Slice(UInt8).new(16),
      Slice(UInt8).new(8))
    config.trace_id.should eq Slice(UInt8).new(16)
  end

  it "defines #trace_id=" do
    config = OpenTelemetry::API::SpanContext::Config.new(
      Slice(UInt8).new(16),
      Slice(UInt8).new(8))
    config.trace_id = Slice(UInt8).new(16, 1)
    config.trace_id.should eq Slice(UInt8).new(16, 1)
  end

  it "defines #span_id" do
    config = OpenTelemetry::API::SpanContext::Config.new(
      Slice(UInt8).new(16),
      Slice(UInt8).new(8))
    config.span_id.should eq Slice(UInt8).new(8)
  end

  it "defines #span_id=" do
    config = OpenTelemetry::API::SpanContext::Config.new(
      Slice(UInt8).new(16),
      Slice(UInt8).new(8))
    config.span_id = Slice(UInt8).new(8, 1)
    config.span_id.should eq Slice(UInt8).new(8, 1)
  end

  it "defines #parent_id" do
    config = OpenTelemetry::API::SpanContext::Config.new(
      Slice(UInt8).new(16),
      Slice(UInt8).new(8))
    config.parent_id.should be_nil
  end

  it "defines #parent_id=" do
    config = OpenTelemetry::API::SpanContext::Config.new(
      Slice(UInt8).new(16),
      Slice(UInt8).new(8))
    config.parent_id = Slice(UInt8).new(8, 1)
    config.parent_id.should eq Slice(UInt8).new(8, 1)
  end

  it "defines #trace_flags" do
    config = OpenTelemetry::API::SpanContext::Config.new(
      Slice(UInt8).new(16),
      Slice(UInt8).new(8))
    config.trace_flags.value.should eq 0x00
  end

  it "defines #trace_flags=" do
    config = OpenTelemetry::API::SpanContext::Config.new(
      Slice(UInt8).new(16),
      Slice(UInt8).new(8))
    config.trace_flags = OpenTelemetry::API::TraceFlags.new(0x01)
    config.trace_flags.value.should eq 0x01
  end

  it "defines #trace_state" do
    config = OpenTelemetry::API::SpanContext::Config.new(
      Slice(UInt8).new(16),
      Slice(UInt8).new(8))
    config.trace_state.empty?.should eq true
    config.trace_state["key"] = "value"
    config.trace_state["key2"] = "value2"
    config.trace_state["key"].should eq "value"
    config.trace_state["key2"].should eq "value2"
  end

  it "defines #trace_state=" do
    config = OpenTelemetry::API::SpanContext::Config.new(
      Slice(UInt8).new(16),
      Slice(UInt8).new(8))
    config.trace_state = {"key" => "value"}
    config.trace_state.should eq({"key" => "value"})
  end

  it "defines #remote" do
    config = OpenTelemetry::API::SpanContext::Config.new(
      Slice(UInt8).new(16),
      Slice(UInt8).new(8))
    config.remote.should be_false
  end

  it "defines #remote=" do
    config = OpenTelemetry::API::SpanContext::Config.new(
      Slice(UInt8).new(16),
      Slice(UInt8).new(8))
    config.remote = true
    config.remote.should be_true
  end
end
