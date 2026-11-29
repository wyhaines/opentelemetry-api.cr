require "./spec_helper"

private class RetainingIO < IO
  getter received = Bytes.empty

  def read(slice : Bytes) : Int32
    0
  end

  def write(slice : Bytes) : Nil
    @received = slice
    slice[0] = 4_u8
  end
end

describe OpenTelemetry::AnyValue do
  it "constructs each kind and accepts another AnyValue" do
    value = OpenTelemetry::AnyValue
    value.new(nil).empty?.should be_true
    value.new(nil).kind.should eq(OpenTelemetry::AnyValue::Kind::Empty)
    value.new(false).as_bool?.should be_false
    value.new(false).kind.should eq(OpenTelemetry::AnyValue::Kind::Bool)
    value.new(1_i64).kind.should eq(OpenTelemetry::AnyValue::Kind::Int)
    value.new(1.5_f64).kind.should eq(OpenTelemetry::AnyValue::Kind::Float)
    value.new("string").as_s?.should eq("string")
    value.new("string").kind.should eq(OpenTelemetry::AnyValue::Kind::String)
    value.new(Bytes[1]).kind.should eq(OpenTelemetry::AnyValue::Kind::Bytes)
    value.new(Bytes[1]).size.should eq(1)
    mixed = value.new([true, "x", nil])
    mixed.kind.should eq(OpenTelemetry::AnyValue::Kind::Array)
    mixed.size.should eq(3)
    mixed[0]?.should eq(value.new(true))
    mixed[4]?.should be_nil
    value.new(mixed).should eq(mixed)
    map = value.new({"a" => 3, "b" => false})
    map.kind.should eq(OpenTelemetry::AnyValue::Kind::Map)
    map["b"]?.should eq(value.new(false))
    map["missing"]?.should be_nil
    value.new({a: 3, b: false}).should eq(map)
    map.size.should eq(2)
  end

  it "widens integers and Float32, and represents large integers in decimal" do
    {% for type in %w[i8 i16 i32 i64 i128 u8 u16 u32 u64 u128] %}
      OpenTelemetry::AnyValue.new({{ ("42_" + type).id }}).as_i64?.should eq(42_i64)
    {% end %}
    OpenTelemetry::AnyValue.new(Int64::MAX.to_u64).as_i64?.should eq(Int64::MAX)
    OpenTelemetry::AnyValue.new(UInt64::MAX).as_s?.should eq(UInt64::MAX.to_s)
    OpenTelemetry::AnyValue.new(Int128::MIN).as_s?.should eq(Int128::MIN.to_s)
    OpenTelemetry::AnyValue.new(Int128::MAX).as_s?.should eq(Int128::MAX.to_s)
    OpenTelemetry::AnyValue.new(UInt128::MAX).as_s?.should eq(UInt128::MAX.to_s)
    OpenTelemetry::AnyValue.new(1.5_f32).as_f64?.should eq(1.5_f64)
    OpenTelemetry::AnyValue.new(true).as_i64?.should be_nil
  end

  it "copies input and output containers and nested byte slices" do
    bytes = Bytes[1, 2]
    map = {"bytes" => bytes}
    array = [map]
    value = OpenTelemetry::AnyValue.new(array)
    bytes[0] = 0_u8
    map.clear
    array.clear
    (value.to_a || fail("expected an array")).clear
    value.unwrap.as(Array(OpenTelemetry::AnyValue)).clear
    nested = value[0]? || fail("expected an array element")
    (nested.to_h || fail("expected a map")).clear
    nested.unwrap.as(Hash(String, OpenTelemetry::AnyValue)).clear
    byte_value = nested["bytes"]? || fail("expected a map entry")
    (byte_value.as_bytes? || fail("expected bytes"))[0] = 0_u8
    byte_value.unwrap.as(Bytes)[1] = 0_u8
    value.should eq(OpenTelemetry::AnyValue.new([{"bytes" => Bytes[1, 2]}]))
  end

  it "gives a retaining IO its own bytes and preserves scope-key hashing" do
    value = OpenTelemetry::AnyValue.new(Bytes[1, 2])
    scope = OpenTelemetry::InstrumentationScope.new("library", attributes: {nested: {value: value}})
    scopes = {scope => "cached"}
    original_hash = scope.hash
    io = RetainingIO.new
    value.write_bytes(io)
    io.received[1] = 5_u8
    value.as_bytes?.should eq(Bytes[1, 2])
    scope.hash.should eq(original_hash)
    equivalent = OpenTelemetry::InstrumentationScope.new("library", attributes: {nested: {value: Bytes[1, 2]}})
    scopes[equivalent]?.should eq("cached")
  end

  it "compares and hashes maps without regard to order" do
    first = OpenTelemetry::AnyValue.new({"a" => 1, "b" => [2, 3]})
    second = OpenTelemetry::AnyValue.new({"b" => [2, 3], "a" => 1})
    first.should eq(second)
    first.hash.should eq(second.hash)
    first.should_not eq(OpenTelemetry::AnyValue.new({"a" => 1, "b" => [3, 2]}))
    first.should_not eq(OpenTelemetry::AnyValue.new({"a" => 1.0, "b" => [2, 3]}))
  end

  it "uses equal, hash-consistent NaNs in scalar and nested scope keys" do
    first_nan = Float64::NAN
    other_nan = 0x7ff8000000000001_u64.unsafe_as(Float64)
    first = APISpec::AnyValue.new(first_nan)
    second = APISpec::AnyValue.new(other_nan)
    first.should eq(first)
    first.should eq(second)
    first.hash.should eq(second.hash)
    first.should_not eq(APISpec::AnyValue.new(1.0))

    scope = OpenTelemetry::InstrumentationScope.new("library", attributes: {nested: [{number: first_nan}]})
    equivalent = OpenTelemetry::InstrumentationScope.new("library", attributes: {nested: [{number: other_nan}]})
    scopes = {scope => "cached"}
    scopes[scope]?.should eq("cached")
    scopes[equivalent]?.should eq("cached")

    positive_zero = APISpec::AnyValue.new(0.0)
    negative_zero = APISpec::AnyValue.new(-0.0)
    positive_zero.should eq(negative_zero)
    positive_zero.hash.should eq(negative_zero.hash)
  end

  it "scrubs malformed UTF-8 in nested JSON strings and keys without changing the input value" do
    raw = "a\xFFb"
    value = APISpec::AnyValue.new(raw)
    payload = APISpec::AnyValue.new([{raw => value}]).to_s
    payload.valid_encoding?.should be_true
    JSON.parse(payload)[0]["a�b"].as_s.should eq("a�b")
    value.as_s?.should eq(raw)
    value.as_s?.try(&.valid_encoding?).should be_false
  end

  it "stores only the copied values during traversal and renders for non-OTLP protocols" do
    value = OpenTelemetry::AnyValue.new([nil, Bytes[1, 2], Float64::INFINITY, {key: "x"}])
    elements = [] of OpenTelemetry::AnyValue
    value.each_element { |element| elements << element }
    entries = {} of String => OpenTelemetry::AnyValue
    elements[3].each_entry { |key, entry| entries[key] = entry }
    entries["key"].as_s?.should eq("x")
    value.to_s.should eq(%([null,"AQI=","Infinity",{"key":"x"}]))
    elements[0].to_s.should eq("")
    elements[1].to_s.should eq("AQI=")
    elements[2].to_s.should eq("Infinity")
  end
end
