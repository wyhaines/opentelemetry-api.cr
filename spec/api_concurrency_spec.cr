require "./spec_helper"

describe "concurrent Context operations" do
  it "keeps eight fibers' attachments and block values independent" do
    key = OpenTelemetry::Context.create_key("parallel", Int32)
    {% if compare_versions(Crystal::VERSION, "1.21.0") >= 0 || flag?(:execution_context) %}
      parallel = Fiber::ExecutionContext::Parallel.new("otel-spec-context", 2)
    {% end %}
    ready = Channel(Nil).new(8)
    start = Channel(Nil).new
    results = Channel(Bool).new(8)
    OpenTelemetry::Context.with_value(key, -1) do
      8.times do |id|
        worker = -> do
          ready.send(nil)
          start.receive?
          valid = 100.times.all? do |iteration|
            token = OpenTelemetry::Context.attach(OpenTelemetry::Context.current.with_value(key, id))
            scoped = OpenTelemetry::Context.with_value(key, id + iteration) do
              Fiber.yield
              OpenTelemetry::Context.current[key]? == id + iteration
            end
            restored = OpenTelemetry::Context.current[key]? == id
            detached = OpenTelemetry::Context.detach(token)
            scoped && restored && detached && OpenTelemetry::Context.current[key]? == -1
          end
          results.send(valid)
        end
        {% if compare_versions(Crystal::VERSION, "1.21.0") >= 0 || flag?(:execution_context) %}
          parallel.spawn { worker.call }
        {% else %}
          spawn { worker.call }
        {% end %}
      end
      8.times { ready.receive }
      start.close
      8.times { results.receive.should be_true }
      OpenTelemetry::Context.current[key]?.should eq(-1)
    end
  end
end
