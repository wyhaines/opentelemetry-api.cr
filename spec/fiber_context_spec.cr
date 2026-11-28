require "./spec_helper"

describe "fiber context inheritance" do
  it "inherits at spawn time with an empty attachment stack and isolates child writes" do
    key = OpenTelemetry::Context.create_key("spawn", String)
    parent = OpenTelemetry::Context.root.with_value(key, "parent")
    resume = Channel(Nil).new
    result = Channel(Tuple(String?, String?, String?, Bool)).new
    OpenTelemetry::Context.with(OpenTelemetry::Context.root) do
      token = OpenTelemetry::Context.attach(parent)
      spawn do
        resume.receive
        inherited = OpenTelemetry::Context.current[key]?
        empty_stack = Fiber.current.otel_frame.nil?
        inside = OpenTelemetry::Context.with_value(key, "child") { OpenTelemetry::Context.current[key]? }
        result.send({inherited, inside, OpenTelemetry::Context.current[key]?, empty_stack})
      end
      OpenTelemetry::Context.detach(token).should be_true
      OpenTelemetry::Context.with_value(key, "changed") do
        resume.send(nil)
        result.receive.should eq({"parent", "child", "parent", true})
        OpenTelemetry::Context.current[key]?.should eq("changed")
      end
    end
  end

  {% if compare_versions(Crystal::VERSION, "1.21.0") >= 0 || flag?(:execution_context) %}
    it "inherits through Parallel#spawn" do
      key = OpenTelemetry::Context.create_key("parallel", String)
      parallel = Fiber::ExecutionContext::Parallel.new("otel-spec-inheritance", 2)
      result = Channel(String?).new
      OpenTelemetry::Context.with_value(key, "parallel parent") do
        parallel.spawn { result.send(OpenTelemetry::Context.current[key]?) }
      end
      result.receive.should eq("parallel parent")
    end

    it "uses the platform's Isolated fiber inheritance" do
      key = OpenTelemetry::Context.create_key("isolated", String)
      result = Channel(String?).new
      OpenTelemetry::Context.with_value(key, "isolated parent") do
        Fiber::ExecutionContext::Isolated.new("otel-spec-isolated") do
          result.send(OpenTelemetry::Context.current[key]?)
        end
      end
      {% if compare_versions(Crystal::VERSION, "1.21.0") >= 0 %}
        result.receive.should eq("isolated parent")
      {% else %}
        result.receive.should be_nil
      {% end %}
    end
  {% end %}
end
