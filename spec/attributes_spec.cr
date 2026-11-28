require "./spec_helper"

describe OpenTelemetry::Attributes do
  it "converts a Hash, NamedTuple, enumerable, nil and Attributes" do
    expected = OpenTelemetry::Attributes.from({"first" => 1, "second" => true})
    OpenTelemetry::Attributes.from({first: 1, second: true}).should eq(expected)
    OpenTelemetry::Attributes.from([{"first", 1}, {"second", true}]).should eq(expected)
    OpenTelemetry::Attributes.from(expected).should eq(expected)
    OpenTelemetry::Attributes.from(nil).should eq(OpenTelemetry::Attributes::EMPTY)
    expected.keys.should eq(["first", "second"])
    expected.map(&.[0]).should eq(expected.keys)
    expected.to_h.clear
    expected.size.should eq(2)
  end

  it "drops empty keys and reports once for a bulk conversion" do
    APISpec.diagnostics do |reports|
      attributes = OpenTelemetry::Attributes.from([{"", 1}, {"ok", 2}, {"", 3}])
      attributes.keys.should eq(["ok"])
      reports.size.should eq(1)
    end
  end

  it "merges without changing either input and lets incoming entries win" do
    first = OpenTelemetry::Attributes.from({first: 1, second: 2})
    second = OpenTelemetry::Attributes.from({second: 3, third: 4})
    merged = first.merge(second)
    merged.keys.should eq(["first", "second", "third"])
    merged["second"]?.should eq(OpenTelemetry::AnyValue.new(3))
    first["second"]?.should eq(OpenTelemetry::AnyValue.new(2))
    second.size.should eq(2)
    reordered = OpenTelemetry::Attributes.from({third: 4, second: 3, first: 1})
    merged.should eq(reordered)
    merged.hash.should eq(reordered.hash)
  end

  it "transfers the builder contents and resets it for a new build" do
    builder = OpenTelemetry::Attributes::Builder.new
    builder.set("a", Bytes[1]).merge({b: false})
    builder.has_key?("a").should be_true
    first = builder.build
    builder.size.should eq(0)
    builder["a"] = Bytes[2]
    next_result = builder.build
    first["a"]?.should eq(OpenTelemetry::AnyValue.new(Bytes[1]))
    next_result["a"]?.should eq(OpenTelemetry::AnyValue.new(Bytes[2]))
    next_result.has_key?("b").should be_false
    OpenTelemetry::Attributes.build { |attributes| attributes["z"] = 3 }.size.should eq(1)
  end
end
