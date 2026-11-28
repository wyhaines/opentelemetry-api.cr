require "./spec_helper"

describe OpenTelemetry::API::Context::Key do
  it "defines #initialize" do
    context = OpenTelemetry::Context.new
    id = CSUUID.unique
    key = OpenTelemetry::API::Context::Key.new(name: "tenant", context: context, id: id)
    key.name.should eq "tenant"
    key.context.should eq context
    key.id.should eq id
  end

  it "defines #value" do
    key = OpenTelemetry::API::Context::Key.new(
      name: CSUUID.unique.to_s,
      context: OpenTelemetry::Context.new,
      id: CSUUID.unique)
    key.value.should be_nil
  end

  it "defines #get" do
    key = OpenTelemetry::API::Context::Key.new(
      name: CSUUID.unique.to_s,
      context: OpenTelemetry::Context.new,
      id: CSUUID.unique)
    key.get.should be_nil
  end

  it "defines #<=>" do
    key1 = OpenTelemetry::API::Context::Key.new(
      name: CSUUID.unique.to_s,
      context: OpenTelemetry::Context.new,
      id: CSUUID.new("00000000-0000-0000-0000-000000000001"))
    key2 = OpenTelemetry::API::Context::Key.new(
      name: CSUUID.unique.to_s,
      context: OpenTelemetry::Context.new,
      id: CSUUID.new("00000000-0000-0000-0000-000000000002"))
    key1.should be < key2
    key2.should be > key1
  end

  it "defines #name" do
    key = OpenTelemetry::API::Context::Key.new(
      name: CSUUID.unique.to_s,
      context: OpenTelemetry::Context.new,
      id: CSUUID.unique)
    key.name.should_not be_empty
  end

  it "defines #id" do
    key = OpenTelemetry::API::Context::Key.new(
      name: CSUUID.unique.to_s,
      context: OpenTelemetry::Context.new,
      id: CSUUID.unique)
    key.id.to_s.should_not be_empty
  end

  it "defines #context" do
    key = OpenTelemetry::API::Context::Key.new(
      name: CSUUID.unique.to_s,
      context: OpenTelemetry::Context.new,
      id: CSUUID.unique)
    key.context.should be_a(OpenTelemetry::Context)
  end

  it "generates a name, ID, and usable context with no arguments" do
    key = OpenTelemetry::API::Context::Key.new
    key.should be_a(OpenTelemetry::API::AbstractContext::AbstractKey)
    CSUUID.new(key.name).to_s.should eq key.name
    key.context.should be_a(OpenTelemetry::API::Context)
    other = OpenTelemetry::API::Context::Key.new("tenant")
    other.name.should eq "tenant"
    other.id.should_not eq key.id
    key.get(other.context).should be_nil
  end

  it "compares keys by ID regardless of their name and context" do
    id = CSUUID.unique
    key = OpenTelemetry::API::Context::Key.new("one", OpenTelemetry::Context.new, id)
    other = OpenTelemetry::API::Context::Key.new("two", OpenTelemetry::Context.new, id)
    key.should eq other
    (key <=> other).should eq 0
    {key, other}.to_set.size.should eq 1
  end
end
