require "./spec_helper"
require "http/headers"

private struct NilableHeaderGetter
  def get(carrier : Hash(String, String)?, key : String) : String?
    carrier.try(&.[key]?)
  end

  def keys(carrier : Hash(String, String)?) : Array(String)
    carrier.try(&.keys) || [] of String
  end
end

describe "propagation carrier adapters" do
  it "reads the first HTTP header and copies all values in order" do
    headers = HTTP::Headers.new
    headers.add("TraceState", "a=1")
    headers.add("tracestate", "b=2")
    getter = OpenTelemetry::Propagation::DEFAULT_GETTER
    getter.get(headers, "TRACESTATE").should eq("a=1")
    getter.get_all(headers, "tracestate").should eq(["a=1", "b=2"])
    getter.get_all(headers, "tracestate").clear
    getter.get_all(headers, "tracestate").should eq(["a=1", "b=2"])
    getter.keys(headers).map(&.downcase).should eq(["tracestate"])
    getter.get(headers, "missing").should be_nil
    getter.get_all(headers, "missing").should be_empty
  end

  it "reads string and array maps using exact keys" do
    getter = OpenTelemetry::Propagation::DEFAULT_GETTER
    singles = {"Key" => "value"}
    multiples = {"Key" => ["first", "second"], "Empty" => [] of String}
    getter.get(singles, "key").should be_nil
    getter.get(singles, "Key").should eq("value")
    getter.get_all(singles, "Key").should eq(["value"])
    getter.get(multiples, "Key").should eq("first")
    getter.get(multiples, "Empty").should be_nil
    getter.get_all(multiples, "Key").clear
    getter.get_all(multiples, "Key").should eq(["first", "second"])
    getter.keys(multiples).should eq(["Key", "Empty"])
  end

  it "replaces existing HTTP and map values through the index setter" do
    setter = OpenTelemetry::Propagation::DEFAULT_SETTER
    headers = HTTP::Headers.new
    headers.add("Key", "first").add("Key", "second")
    map = {"Key" => "old"}
    setter.set(headers, "key", "new")
    setter.set(map, "Key", "new")
    headers.get?("Key").should eq(["new"])
    map.should eq({"Key" => "new"})
  end

  it "accepts a nilable carrier and a custom getter with no get_all" do
    base = OpenTelemetry::Context.root
    source = {"traceparent" => "00-00000000000000000000000000000001-0000000000000002-01", "tracestate" => "a=1"}
    getter = NilableHeaderGetter.new
    propagator = OpenTelemetry::Propagation::TraceContext.new
    propagator.extract(nil, base, getter).should eq(base)
    result = propagator.extract(source, base, getter)
    OpenTelemetry::Trace.span(result).span_context.trace_state.to_header.should eq("a=1")
  end
end
