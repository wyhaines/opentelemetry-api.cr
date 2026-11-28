require "./spec_helper"

module OpenTelemetry::Propagation
  class OrderedPropagator < TextMapPropagator
    KEY = Context.create_key("composition order", String)

    def initialize(@word : String, @fields : Array(String), @fail = false)
    end

    def inject(carrier, context : Context = Context.current, setter = DEFAULT_SETTER) : Nil
      raise "inject failed" if @fail
      setter.set(carrier, "calls", carrier["calls"]?.to_s + @word)
    end

    def extract(carrier, context : Context = Context.current, getter = DEFAULT_GETTER) : Context
      raise "extract failed" if @fail
      context.with_value(KEY, context[KEY]?.to_s + getter.get(carrier, @word).to_s)
    end

    def fields : Array(String)
      raise "fields failed" if @fail
      @fields
    end
  end
end

describe OpenTelemetry::Propagation::Composite do
  it "runs in order and passes each extraction result to the next propagator" do
    first = OpenTelemetry::Propagation::OrderedPropagator.new("a", ["shared", "first"])
    second = OpenTelemetry::Propagation::OrderedPropagator.new("b", ["shared", "second"])
    composite = OpenTelemetry::Propagation::Composite.new(first, second)
    base = OpenTelemetry::Context.root.with_value(OpenTelemetry::Propagation::OrderedPropagator::KEY, "start")
    source = {"a" => "-first", "b" => "-second"}
    target = {"calls" => "start"}
    composite.inject(target, base)
    result = composite.extract(source, base)

    target["calls"].should eq("startab")
    result[OpenTelemetry::Propagation::OrderedPropagator::KEY]?.should eq("start-first-second")
    base[OpenTelemetry::Propagation::OrderedPropagator::KEY]?.should eq("start")
    composite.fields.should eq(["shared", "first", "second"])
  end

  it "owns its propagator list and returns independent lists" do
    first = OpenTelemetry::Propagation::OrderedPropagator.new("a", ["first"])
    list = [first]
    composite = OpenTelemetry::Propagation::Composite.new(list)
    list.clear
    composite.propagators.should eq([first])
    composite.propagators.clear
    composite.fields.clear
    composite.fields.should eq(["first"])
    composite.propagators.should eq([first])
    OpenTelemetry::Propagation::Composite.new.fields.should be_empty
  end

  it "reports member failures and still invokes later members" do
    first = OpenTelemetry::Propagation::OrderedPropagator.new("a", ["first"])
    broken = OpenTelemetry::Propagation::OrderedPropagator.new("b", [] of String, fail: true)
    last = OpenTelemetry::Propagation::OrderedPropagator.new("c", ["last"])
    composite = OpenTelemetry::Propagation::Composite.new(first, broken, last)
    root = OpenTelemetry::Context.root
    carrier = {"calls" => "", "a" => "one", "c" => "two"}
    APISpec.diagnostics do |reports|
      composite.inject(carrier, root)
      carrier["calls"].should eq("ac")
      composite.extract(carrier, root)[OpenTelemetry::Propagation::OrderedPropagator::KEY]?.should eq("onetwo")
      composite.fields.should eq(["first", "last"])
      reports.map { |report| report[0].try(&.message) }.should eq(["inject failed", "extract failed", "fields failed"])
    end
  end

  it "can be installed in the global slot and used with no SDK" do
    APISpec.with_registration do
      OpenTelemetry.propagator.should be_a(OpenTelemetry::Propagation::Noop)
      OpenTelemetry.propagator = OpenTelemetry::Propagation::Composite.new(
        OpenTelemetry::Propagation::TraceContext.new,
        OpenTelemetry::Propagation::W3CBaggage.new,
      )
      root = OpenTelemetry::Context.root
      source = {"traceparent" => "00-00000000000000000000000000000001-0000000000000002-01", "baggage" => "a=1"}
      context = OpenTelemetry.propagator.extract(source, root)
      OpenTelemetry::Trace.span(context).span_context.remote?.should be_true
      OpenTelemetry::Baggage.from(context)["a"]?.should eq("1")
      target = {} of String => String
      OpenTelemetry.propagator.inject(target, context)
      target.should eq(source)
    end
  end
end
