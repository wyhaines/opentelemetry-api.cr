require "./spec_helper"

private class SleepingProvider < APISpec::RecordingProvider
  getter resolving = Channel(Nil).new
  getter release = Channel(Nil).new(1)

  def do_tracer(scope : OpenTelemetry::InstrumentationScope) : OpenTelemetry::Trace::Tracer
    @resolving.send(nil)
    sleep 1.millisecond
    @release.receive
    super
  end
end

private class BrokenProvider < OpenTelemetry::Trace::TracerProvider
  def do_tracer(scope : OpenTelemetry::InstrumentationScope) : OpenTelemetry::Trace::Tracer
    raise "provider failed"
  end
end

describe "global registration" do
  it "publishes provider, propagator and owner together and returns the exact displaced registration" do
    APISpec.with_registration do
      before = OpenTelemetry.registration
      provider = APISpec::RecordingProvider.new
      propagator = OpenTelemetry::Propagation::Noop.new
      displaced = OpenTelemetry.register(tracer_provider: provider, propagator: propagator, owner: provider)
      displaced.should be(before)
      published = OpenTelemetry.registration
      published.tracer_provider.should be(provider)
      published.propagator.should be(propagator)
      published.owner.should be(provider)
      OpenTelemetry.propagator.should be(propagator)
      OpenTelemetry.tracer_provider = provider
      OpenTelemetry.registration.should be(published)
      replacement = OpenTelemetry::Propagation::Noop.new
      OpenTelemetry.propagator = replacement
      after_setter = OpenTelemetry.registration
      after_setter.tracer_provider.should be(provider)
      after_setter.owner.should be(provider)
      after_setter.propagator.should be(replacement)
      OpenTelemetry.register(tracer_provider: provider, propagator: propagator).should be(after_setter)
    end
  end

  it "only exposes complete registrations while a publisher replaces them" do
    APISpec.with_registration do
      first = APISpec::RecordingProvider.new
      second = APISpec::RecordingProvider.new
      first_propagator = OpenTelemetry::Propagation::Noop.new
      second_propagator = OpenTelemetry::Propagation::Noop.new
      OpenTelemetry.register(tracer_provider: first, propagator: first_propagator, owner: first)

      done = Channel(Nil).new(1)
      result = Channel(Bool).new(1)
      publish = -> do
        250.times do
          OpenTelemetry.register(tracer_provider: second, propagator: second_propagator, owner: second)
          Fiber.yield
          OpenTelemetry.register(tracer_provider: first, propagator: first_propagator, owner: first)
          Fiber.yield
        end
        done.send(nil)
      end
      read = -> do
        consistent = 500.times.all? do
          snapshot = OpenTelemetry.registration
          Fiber.yield
          if snapshot.tracer_provider.same?(first)
            snapshot.propagator.same?(first_propagator) && snapshot.owner.same?(first)
          else
            snapshot.tracer_provider.same?(second) && snapshot.propagator.same?(second_propagator) && snapshot.owner.same?(second)
          end
        end
        result.send(consistent)
      end

      {% if compare_versions(Crystal::VERSION, "1.21.0") >= 0 || flag?(:execution_context) %}
        parallel = Fiber::ExecutionContext::Parallel.new("otel-spec-registration", 2)
        parallel.spawn(&publish)
        parallel.spawn(&read)
      {% else %}
        spawn { publish.call }
        spawn { read.call }
      {% end %}
      done.receive
      result.receive.should be_true
    end
  end

  it "returns each actual displaced registration when a provider setter races publication" do
    APISpec.with_registration do
      base_provider = APISpec::RecordingProvider.new
      base_propagator = OpenTelemetry::Propagation::Noop.new
      OpenTelemetry.register(tracer_provider: base_provider, propagator: base_propagator, owner: base_provider)
      base = OpenTelemetry.registration
      direct_provider = APISpec::RecordingProvider.new
      new_provider = APISpec::RecordingProvider.new
      new_propagator = OpenTelemetry::Propagation::Noop.new
      start = Channel(Nil).new
      done = Channel(Nil).new(1)
      replaced = Channel(OpenTelemetry::Registration).new(1)
      set_provider = -> do
        start.receive?
        OpenTelemetry.tracer_provider = direct_provider
        done.send(nil)
      end
      register = -> do
        start.receive?
        replaced.send(OpenTelemetry.register(tracer_provider: new_provider, propagator: new_propagator, owner: new_provider))
      end
      {% if compare_versions(Crystal::VERSION, "1.21.0") >= 0 || flag?(:execution_context) %}
        parallel = Fiber::ExecutionContext::Parallel.new("otel-spec-registration-race", 2)
        parallel.spawn(&set_provider)
        parallel.spawn(&register)
      {% else %}
        spawn { set_provider.call }
        spawn { register.call }
      {% end %}
      start.close
      done.receive
      displaced = replaced.receive
      current = OpenTelemetry.registration
      if current.tracer_provider.same?(direct_provider)
        displaced.should be(base)
        current.propagator.should be(new_propagator)
        current.owner.should be_nil
      else
        displaced.tracer_provider.should be(direct_provider)
        displaced.propagator.should be(base_propagator)
        displaced.owner.should be_nil
        current.tracer_provider.should be(new_provider)
        current.propagator.should be(new_propagator)
        current.owner.should be(new_provider)
      end
    end
  end

  it "ignores assignment of the global proxy back to the provider slot" do
    APISpec.with_registration do
      provider = APISpec::RecordingProvider.new
      OpenTelemetry.register(tracer_provider: provider, propagator: OpenTelemetry.propagator, owner: provider)
      before = OpenTelemetry.registration
      OpenTelemetry.tracer_provider = OpenTelemetry.tracer_provider
      OpenTelemetry.registration.should be(before)
      OpenTelemetry.tracer("scope").start_span("work").recording?.should be_true
    end
  end

  it "follows registrations from a tracer acquired before any SDK installation" do
    APISpec.with_registration do
      OpenTelemetry.tracer_provider = OpenTelemetry::Trace::NoopTracerProvider.new
      proxy = OpenTelemetry.tracer("scope")
      proxy.enabled?.should be_false
      proxy.start_span("before").recording?.should be_false
      OpenTelemetry.tracer_provider = APISpec::RecordingProvider.new(11_u64)
      proxy.enabled?.should be_true
      proxy.start_span("after").span_context.span_id.to_u64.should eq(11_u64)
      OpenTelemetry.tracer_provider = APISpec::RecordingProvider.new(22_u64)
      proxy.start_span("next").span_context.span_id.to_u64.should eq(22_u64)
    end
  end

  it "keeps the newer cache entry when a sleeping old resolution finishes" do
    APISpec.with_registration do
      slow = SleepingProvider.new(11_u64)
      fast = APISpec::RecordingProvider.new(22_u64)
      OpenTelemetry.tracer_provider = slow
      proxy = OpenTelemetry.tracer("scope")
      old_call = Channel(OpenTelemetry::Trace::Span).new(1)
      spawn { old_call.send(proxy.start_span("old")) }
      slow.resolving.receive

      OpenTelemetry.tracer_provider = fast
      new_span = proxy.start_span("new")
      slow.release.send(nil)
      old_span = old_call.receive

      old_span.span_context.span_id.to_u64.should eq(11_u64)
      new_span.span_context.span_id.to_u64.should eq(22_u64)
      proxy.start_span("again").span_context.span_id.to_u64.should eq(22_u64)
      fast.resolutions.get.should eq(1)
    end
  end

  it "reports resolution errors and keeps the parent context in the fallback span" do
    APISpec.with_registration do
      OpenTelemetry.tracer_provider = BrokenProvider.new
      parent = OpenTelemetry::Trace.non_recording_span(APISpec.span_context(remote: true))
      base = OpenTelemetry::Trace.with_span(parent, OpenTelemetry::Context.root)
      APISpec.diagnostics do |reports|
        tracer = OpenTelemetry.tracer("broken")
        tracer.start_span("work", context: base).should be(parent)
        tracer.enabled?.should be_false
        reports.map { |report| report[0].try(&.message) }.should eq(["provider failed", "provider failed"])
      end
    end
  end
end
