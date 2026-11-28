require "./spec_helper"

describe OpenTelemetry::Context do
  it "keeps immutable values and compares same-name keys by identity" do
    first = OpenTelemetry::Context.create_key("key", Int32)
    second = OpenTelemetry::Context.create_key("key", Int32)
    root = OpenTelemetry::Context.root
    updated = root.with_value(first, 1).with_value(second, 2)
    replaced = updated.with_value(first, 3)
    replaced[second]?.should eq(2)
    derived = replaced.without(second)
    root[first]?.should be_nil
    updated[first]?.should eq(1)
    updated[second]?.should eq(2)
    derived[first]?.should eq(3)
    derived[second]?.should be_nil
  end

  it "bounds the chain by distinct keys after 10,000 updates" do
    key = OpenTelemetry::Context.create_key("repeated", Int32)
    context = OpenTelemetry::Context.root
    10_000.times { |value| context = context.with_value(key, value) }
    context[key]?.should eq(9999)
    head = context.@head || fail("expected one context entry")
    head.tail.should be_nil
  end

  it "restores the current context when the block raises" do
    key = OpenTelemetry::Context.create_key("value", Int32)
    previous = OpenTelemetry::Context.current
    temporary = previous.with_value(key, 1)
    exception = Exception.new("block failed")
    raised = expect_raises(Exception, "block failed") do
      OpenTelemetry::Context.with(temporary) do
        OpenTelemetry::Context.current[key]?.should eq(1)
        raise exception
      end
    end
    raised.same?(exception).should be_true
    OpenTelemetry::Context.current.should eq(previous)
  end

  it "rejects an out-of-order token for repeated attachments and stale replay" do
    APISpec.diagnostics do |reports|
      root = OpenTelemetry::Context.current
      key = OpenTelemetry::Context.create_key("repeated", Int32)
      current = root.with_value(key, 1)
      first = OpenTelemetry::Context.attach(current)
      second = OpenTelemetry::Context.attach(current)
      OpenTelemetry::Context.detach(first).should be_false
      OpenTelemetry::Context.current.should eq(current)
      OpenTelemetry::Context.detach(second).should be_true
      OpenTelemetry::Context.current.should eq(current)
      OpenTelemetry::Context.detach(second).should be_false
      OpenTelemetry::Context.detach(first).should be_true
      OpenTelemetry::Context.current.should eq(root)
      OpenTelemetry::Context.detach(first).should be_false
      reports.size.should eq(3)
    end
  end

  it "rejects a token from another fiber" do
    APISpec.diagnostics do |reports|
      current = OpenTelemetry::Context.current
      token = OpenTelemetry::Context.attach(current)
      detached = Channel(Bool).new
      spawn { detached.send(OpenTelemetry::Context.detach(token)) }
      detached.receive.should be_false
      OpenTelemetry::Context.detach(token).should be_true
      reports.size.should eq(1)
    end
  end

  it "protects outer frames inside with and invalidates escaped block-local tokens" do
    APISpec.diagnostics do |reports|
      key = OpenTelemetry::Context.create_key("level", Int32)
      root = OpenTelemetry::Context.current
      outer = OpenTelemetry::Context.attach(root.with_value(key, 1))
      escaped = OpenTelemetry::Context.with(root.with_value(key, 2)) do
        OpenTelemetry::Context.detach(outer).should be_false
        OpenTelemetry::Context.current[key]?.should eq(2)
        local = OpenTelemetry::Context.attach(root.with_value(key, 3))
        OpenTelemetry::Context.detach(local).should be_true
        OpenTelemetry::Context.current[key]?.should eq(2)
        OpenTelemetry::Context.attach(root.with_value(key, 4))
      end
      OpenTelemetry::Context.current[key]?.should eq(1)
      OpenTelemetry::Context.detach(escaped).should be_false
      OpenTelemetry::Context.detach(outer).should be_true
      OpenTelemetry::Context.current.should eq(root)
      reports.size.should eq(2)
    end
  end

  it "wraps a callback with the captured context and restores its caller" do
    key = OpenTelemetry::Context.create_key("captured", String)
    captured = OpenTelemetry::Context.root.with_value(key, "captured")
    ready = Channel(Nil).new
    callbacks = Channel(Proc(String?)).new
    seen = Channel(Tuple(String?, String?)).new
    spawn do
      ready.send(nil)
      value = callbacks.receive.call
      seen.send({value, OpenTelemetry::Context.current[key]?})
    end
    ready.receive
    callbacks.send(captured.wrap { OpenTelemetry::Context.current[key]? })
    seen.receive.should eq({"captured", nil})
  end

  it "scopes the suppression flag and the with_value helper" do
    key = OpenTelemetry::Context.create_key("value", Int32)
    OpenTelemetry::Context.current.instrumentation_suppressed?.should be_false
    value = OpenTelemetry::Context.with_value(key, 8) do
      OpenTelemetry::Context.suppress_instrumentation do
        OpenTelemetry::Context.current.instrumentation_suppressed?.should be_true
        OpenTelemetry::Context.current[key]?
      end
    end
    value.should eq(8)
    OpenTelemetry::Context.current[key]?.should be_nil
    OpenTelemetry::Context.current.instrumentation_suppressed?.should be_false
  end
end
