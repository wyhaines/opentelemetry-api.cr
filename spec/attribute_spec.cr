require "./spec_helper"

describe OpenTelemetry::Attribute do
  it "can create a string attribute" do
    attr = OpenTelemetry::Attribute(String).new("key", "value")
    attr.value.should eq "value"
  end

  it "can create a bool attribute" do
    attr = OpenTelemetry::Attribute(Bool).new("key", true)
    attr.value.should be_true
  end

  it "can create an int32 attribute" do
    attr = OpenTelemetry::Attribute(Int32).new("key", 42)
    attr.value.should eq 42
  end

  it "can create an int64 attribute" do
    attr = OpenTelemetry::Attribute(Int64).new("key", 42_i64)
    attr.value.should eq 42_i64
  end

  it "can create a float64 attribute" do
    attr = OpenTelemetry::Attribute(Float64).new("key", 42.0)
    attr.value.should eq 42.0_f64
  end

  it "can create a string array attribute" do
    attr = OpenTelemetry::Attribute(Array(String)).new("key", ["value1", "value2"])
    attr.value.should eq ["value1", "value2"]
    attr.value << "value3"
    attr.value.should eq ["value1", "value2", "value3"]
  end

  it "can create a bool array attribute" do
    attr = OpenTelemetry::Attribute(Array(Bool)).new("key", [true, false])
    attr.value.should eq [true, false]
    attr.value << true
    attr.value.should eq [true, false, true]
  end

  it "can create an int32 array attribute" do
    attr = OpenTelemetry::Attribute(Array(Int32)).new("key", [42, 84])
    attr.value.should eq [42, 84]
    attr.value << 42
    attr.value.should eq [42, 84, 42]
  end

  it "can create an int64 array attribute" do
    attr = OpenTelemetry::Attribute(Array(Int64)).new("key", [42_i64, 84_i64])
    attr.value.should eq [42_i64, 84_i64]
    attr.value << 42_i64
    attr.value.should eq [42_i64, 84_i64, 42_i64]
  end

  it "can create a float64 array attribute" do
    attr = OpenTelemetry::Attribute(Array(Float64)).new("key", [42.0, 84.0])
    attr.value.should eq [42.0_f64, 84.0_f64]
    attr.value << 42.0
    attr.value.should eq [42.0_f64, 84.0_f64, 42.0_f64]
  end

  it "uses an empty key for value-only construction" do
    attr = OpenTelemetry::Attribute.new(12)
    attr.key.should eq ""
    attr.value.should eq 12
  end

  it "constructs attributes from key/value arrays, tuples and hashes" do
    expected = OpenTelemetry::Attribute(Int32).new("attempts", 3)
    hash = {"key" => "attempts", "value" => 3}
    pair = ["attempts", 3]
    OpenTelemetry::Attribute(Int32).from_h(hash).should eq expected
    OpenTelemetry::Attribute(Int32).from_a(pair).should eq expected
    OpenTelemetry::Attribute.from_a({"attempts", 3}).should eq expected
    inferred = OpenTelemetry::Attribute.from_h(hash)
    inferred.key.should eq "attempts"
    inferred.value.should eq 3
    expect_raises(KeyError) { OpenTelemetry::Attribute.from_h({"key" => "attempts"}) }
    expect_raises(IndexError) { OpenTelemetry::Attribute.from_a(["attempts"]) }
  end

  it "renders the value to an IO and converts to a hash keyed by attribute name" do
    attr = OpenTelemetry::Attribute.new("attempts", 3)
    attr.to_h.should eq({"attempts" => 3})
    io = IO::Memory.new
    attr.to_s(io)
    io.to_s.should eq "3"
    attr.to_s.should eq "3"
  end

  it "converts values to Int64, Float64, and Crystal truth values" do
    integer = OpenTelemetry::Attribute.new("12").to_i
    integer.should be_a(Int64)
    integer.should eq 12_i64
    float = OpenTelemetry::Attribute.new("1.25").to_f
    float.should be_a(Float64)
    float.should eq 1.25
    OpenTelemetry::Attribute.new(false).to_bool.should be_false
    OpenTelemetry::Attribute.new(0).to_bool.should be_true
    expect_raises(ArgumentError) { OpenTelemetry::Attribute.new("abc").to_i }
  end

  {% if parse_type("OpenTelemetry::Proto::Common::V1::AnyValue").resolve? %}
    it "maps values to their protobuf fields when the SDK types are loaded" do
      attr = OpenTelemetry::Attribute
      attr.to_anyvalue(attr.new("search")).string_value.should eq "search"
      attr.to_anyvalue(attr.new(false)).bool_value.should be_false
      attr.to_anyvalue(attr.new(123)).int_value.should eq 123_i64
      attr.to_anyvalue(attr.new(1.5)).double_value.should eq 1.5
      attr.to_anyvalue(attr.new(Time.utc(2026, 2, 3))).string_value.should eq "2026-02-03T00:00:00Z"
    end

    it "maps each supported AnyAttribute array to protobuf array elements" do
      arrays = [["one", "two"], [true, false], [2, 3], [4_i64, 5_i64], [1.5, 2.5]] of OpenTelemetry::ValueArrays
      strings, bools, int32s, int64s, floats = arrays.map do |value|
        attribute = OpenTelemetry::AnyAttribute.new("samples", value)
        OpenTelemetry::Attribute.to_anyvalue(attribute).array_value.not_nil!.values.not_nil!
      end

      strings.map(&.string_value).should eq ["one", "two"]
      bools.map(&.bool_value).should eq [true, false]
      int32s.map(&.int_value).should eq [2_i64, 3_i64]
      int64s.map(&.int_value).should eq [4_i64, 5_i64]
      floats.map(&.double_value).should eq [1.5, 2.5]
    end

    it "converts nested arrays recursively, including empty inner arrays" do
      attribute = OpenTelemetry::Attribute.new([[2, 3], [] of Int32, [5]])
      elements = OpenTelemetry::Attribute.to_anyvalue(attribute).array_value.not_nil!.values.not_nil!
      nested = elements.map { |element| element.array_value.not_nil!.values.not_nil!.map(&.int_value) }
      nested.should eq [[2_i64, 3_i64], [] of Int64, [5_i64]]
    end
  {% else %}
    it "reports the missing protobuf implementation in an API-only installation" do
      attr = OpenTelemetry::Attribute.new("service", "search")
      expect_raises(NotImplementedError, /Protobuf conversion requires the OpenTelemetry SDK/) do
        OpenTelemetry::Attribute.to_anyvalue(attr)
      end
    end
  {% end %}
end
