require "./spec_helper"

describe OpenTelemetry::API::SpanContext do
  it "defaults to zero IDs, no trace flags, and local empty state" do
    context = OpenTelemetry::API::SpanContext.new
    context.trace_id.should eq Bytes.new(16, 0)
    context.span_id.should eq Bytes.new(8, 0)
    context.parent_id.should be_nil
    context.trace_flags.should eq OpenTelemetry::API::TraceFlags::None
    context.trace_state.should be_empty
    context.remote.should be_false
  end

  it "stores all six properties and compares contexts by their fields" do
    context = OpenTelemetry::API::SpanContext.new
    context.trace_id = Bytes.new(16, 1)
    context.span_id = Bytes.new(8, 2)
    context.parent_id = Bytes.new(8, 3)
    context.trace_flags = OpenTelemetry::API::TraceFlags::Sampled
    context.trace_state = {"vendor" => "sampled"}
    context.remote = true

    expected = OpenTelemetry::API::SpanContext.new(
      Bytes.new(16, 1), Bytes.new(8, 2), Bytes.new(8, 3),
      OpenTelemetry::API::TraceFlags::Sampled, {"vendor" => "sampled"}, true)
    context.should eq expected
    context.parent_id = nil
    context.should_not eq expected
    context.parent_id.should be_nil
  end

  it "leaves predicates and indexed state access as no-ops even on a remote context" do
    context = OpenTelemetry::API::SpanContext.new(
      Bytes.new(16, 1), Bytes.new(8, 2), nil,
      OpenTelemetry::API::TraceFlags::Sampled, {"vendor" => "before"}, true)
    context.valid?.should be_nil
    context.is_valid.should be_nil
    context.remote.should be_true
    context.remote?.should be_nil
    context.is_remote.should be_nil
    (context["vendor"] = "after").should be_nil
    context["vendor"].should be_nil
    context["vendor"]?.should be_nil
    context.trace_state.should eq({"vendor" => "before"})
  end

  it "uses the inherited span ID as the parent and resets the child span ID" do
    parent = OpenTelemetry::API::SpanContext.new(
      Bytes.new(16, 1), Bytes.new(8, 2), Bytes.new(8, 3),
      OpenTelemetry::API::TraceFlags::Sampled, {"vendor" => "blue"}, true)
    child = OpenTelemetry::API::SpanContext.new(parent)
    child.trace_id.should eq parent.trace_id
    child.span_id.should eq Bytes.new(8, 0)
    child.parent_id.should eq parent.span_id
    child.trace_flags.should eq parent.trace_flags
    child.trace_state.should eq parent.trace_state
    child.remote.should be_true
  end

  it "builds a root context from zero IDs and the block's configuration" do
    context = OpenTelemetry::API::SpanContext.build do |config|
      config.trace_id.should eq Bytes.new(16, 0)
      config.span_id.should eq Bytes.new(8, 0)
      config.parent_id.should be_nil
      config.span_id = Bytes.new(8, 7)
      config.remote = true
    end
    context.span_id.should eq Bytes.new(8, 7)
    context.remote.should be_true
  end

  it "builds from an inherited configuration and applies block edits" do
    parent = OpenTelemetry::API::SpanContext.new(
      Bytes.new(16, 1), Bytes.new(8, 2), nil,
      OpenTelemetry::API::TraceFlags::Sampled, {"vendor" => "blue"})
    child = OpenTelemetry::API::SpanContext.build(parent) do |config|
      config.parent_id.should eq parent.span_id
      config.span_id = Bytes.new(8, 3)
    end
    child.should eq OpenTelemetry::API::SpanContext.new(
      parent.trace_id, Bytes.new(8, 3), parent.span_id, parent.trace_flags, parent.trace_state)
  end

  it "builds without a block" do
    root = OpenTelemetry::API::SpanContext.build
    root.should be_a OpenTelemetry::API::SpanContext
    root.trace_id.should eq Bytes.new(16, 0)

    parent = OpenTelemetry::API::SpanContext.new(
      Bytes.new(16, 1), Bytes.new(8, 2), nil,
      OpenTelemetry::API::TraceFlags::Sampled, {"vendor" => "blue"})
    child = OpenTelemetry::API::SpanContext.build(parent)
    child.trace_id.should eq parent.trace_id
    child.parent_id.should eq parent.span_id
  end

  it "copies the supplied config fields when constructed directly" do
    config = OpenTelemetry::API::SpanContext::Config.new(Bytes.new(16, 1), Bytes.new(8, 2), Bytes.new(8, 3))
    config.trace_flags = OpenTelemetry::API::TraceFlags::Sampled
    config.trace_state = {"vendor" => "blue"}
    config.remote = true
    OpenTelemetry::API::SpanContext.new(config).should eq OpenTelemetry::API::SpanContext.new(
      config.trace_id, config.span_id, config.parent_id, config.trace_flags, config.trace_state, true)
  end
end
