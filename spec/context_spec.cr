require "./spec_helper"

describe OpenTelemetry::API::Context do
  it "gives each context its own ID and ignores initial entries" do
    container = OpenTelemetry::API::AbstractContext::ContextContainer.new
    container["tenant"] = "blue"
    empty = OpenTelemetry::Context.new
    from_hash = OpenTelemetry::Context.new({"tenant" => "blue"})
    from_container = OpenTelemetry::Context.new(container)

    [empty, from_hash, from_container].each do |context|
      context.should be_a(OpenTelemetry::API::AbstractContext)
      context.object_id.should be_a(CSUUID)
      context.entries.should be_nil
    end
    [empty, from_hash, from_container].to_set(&.object_id).size.should eq 3
  end

  it "leaves the current context and stack empty across attach and detach" do
    api = OpenTelemetry::API::Context
    context = api.new
    entries = {"tenant" => "blue"}
    api.stack.should be_nil
    api.current.should be_nil
    api.create_key.should be_nil
    api.create_key("tenant").should be_nil
    api.attach(context).should be_nil
    api.attach(entries).should be_nil
    api.detach(context.object_id).should be_nil
    api.clear.should be_nil
    api.current.should be_nil
    api.stack.should be_nil
  end

  it "yields the supplied context in a block attachment" do
    api = OpenTelemetry::API::Context
    context = api.new
    calls = 0
    result = api.attach(context) do |attached|
      calls += 1
      attached.should eq context
      :attached
    end

    calls.should eq 1
    result.should eq :attached
  end

  it "yields a no-op context when attaching entries with a block" do
    api = OpenTelemetry::API::Context
    calls = 0
    result = api.attach({"tenant" => "blue"}) do |context|
      calls += 1
      context.should be_a(OpenTelemetry::API::Context)
      context.entries.should be_nil
      :attached
    end

    calls.should eq 1
    result.should eq :attached
  end

  it "yields the supplied context in a with block" do
    api = OpenTelemetry::API::Context
    context = api.new
    calls = 0
    result = api.with(context) do |scoped|
      calls += 1
      scoped.should eq context
      :scoped
    end

    calls.should eq 1
    result.should eq :scoped
  end

  it "yields a no-op context and the supplied values in a with block" do
    api = OpenTelemetry::API::Context
    entries = {"tenant" => "blue"}
    calls = 0
    result = api.with(entries) do |context, values|
      calls += 1
      context.should be_a(OpenTelemetry::API::Context)
      context.entries.should be_nil
      values.should be(entries)
      :scoped
    end

    calls.should eq 1
    result.should eq :scoped
  end

  it "yields a no-op context and the supplied value in a with block for a key" do
    api = OpenTelemetry::API::Context
    calls = 0
    result = api.with("tenant", "blue") do |context, value|
      calls += 1
      context.should be_a(OpenTelemetry::API::Context)
      context.entries.should be_nil
      value.should eq "blue"
      :scoped
    end

    calls.should eq 1
    result.should eq :scoped
  end

  it "discards writes and returns nil for all class lookups" do
    api = OpenTelemetry::API::Context
    api.set_value("tenant", "blue").should be_nil
    (api["tenant"] = "green").should be_nil
    api.value("tenant").should be_nil
    api.value?("tenant").should be_nil
    api["tenant"].should be_nil
    api["tenant"]?.should be_nil
  end

  it "discards writes and merges on an instance" do
    context = OpenTelemetry::API::Context.new
    context.set_value("tenant", "blue").should be_nil
    (context["tenant"] = "green").should be_nil
    context.merge({"tenant" => "red"}).should be_nil
    context.value("tenant").should be_nil
    context.value?("tenant").should be_nil
    context["tenant"].should be_nil
    context["tenant"]?.should be_nil
    context.entries.should be_nil
  end
end
