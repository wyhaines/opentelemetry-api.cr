require "./spec_helper"

describe OpenTelemetry::API::IdGenerator do
  it "defines #initialize" do
    idg = OpenTelemetry::API::IdGenerator.new
    idg.should be_a(OpenTelemetry::API::IdGenerator)
    idg.generator.should be_a(OpenTelemetry::API::IdGenerator::Base)
  end

  it "defines #trace_id" do
    idg = OpenTelemetry::API::IdGenerator.new
    idg.trace_id.should be_nil
  end

  it "defines #span_id" do
    idg = OpenTelemetry::API::IdGenerator.new
    idg.span_id.should be_nil
  end

  it "defines IdGenerator.trace_id" do
    OpenTelemetry::API::IdGenerator.trace_id.should be_nil
  end

  it "defines IdGenerator.span_id" do
    OpenTelemetry::API::IdGenerator.span_id.should be_nil
  end

  it "uses the no-op base for both string and symbol variants" do
    {"random", :unique}.each do |variant|
      id_generator = OpenTelemetry::API::IdGenerator.new(variant)
      id_generator.should be_a(OpenTelemetry::API::AbstractIdGenerator)
      id_generator.generator.should be_a(OpenTelemetry::API::AbstractIdGenerator::AbstractBase)
      id_generator.trace_id.should be_nil
      id_generator.span_id.should be_nil
    end
  end

  it "exposes its class generator and accepts a replacement" do
    previous = OpenTelemetry::API::IdGenerator.generator
    begin
      base = OpenTelemetry::API::IdGenerator::Base.new
      OpenTelemetry::API::IdGenerator.generator = base
      OpenTelemetry::API::IdGenerator.generator.should eq base
      base.trace_id.should be_nil
      base.span_id.should be_nil
    ensure
      OpenTelemetry::API::IdGenerator.generator = previous
    end
  end
end

describe OpenTelemetry::API::AbstractIdGenerator do
  it "requires a class generator for ID generation" do
    api = OpenTelemetry::API::AbstractIdGenerator
    expect_raises(NotImplementedError, /generator/) { api.trace_id }
    expect_raises(NotImplementedError, /generator/) { api.span_id }
  end
end
