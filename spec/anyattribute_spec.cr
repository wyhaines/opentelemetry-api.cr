require "./spec_helper"

describe OpenTelemetry::AnyAttribute do
  it "can create an AnyAttribute for a String" do
    attr = OpenTelemetry::AnyAttribute.new("key1", "value1")
    attr.raw.should eq OpenTelemetry::Attribute.new("key1", "value1")
  end

  it "can create an AnyAttribute for a Bool" do
    attr = OpenTelemetry::AnyAttribute.new("key2", true)
    attr.raw.should eq OpenTelemetry::Attribute.new("key2", true)
  end

  it "can create an AnyAttribute for an Int32" do
    attr = OpenTelemetry::AnyAttribute.new("key3", 42)
    attr.raw.should eq OpenTelemetry::Attribute.new("key3", 42)
  end

  it "can create an AnyAttribute for an Int64" do
    attr = OpenTelemetry::AnyAttribute.new("key4", 42_i64)
    attr.raw.should eq OpenTelemetry::Attribute.new("key4", 42_i64)
  end

  it "can create an AnyAttribute for a Float64" do
    attr = OpenTelemetry::AnyAttribute.new("key5", 42.0)
    attr.raw.should eq OpenTelemetry::Attribute.new("key5", 42.0)
  end

  it "can create an AnyAttribute for a String array" do
    attr = OpenTelemetry::AnyAttribute.new("key6", ["value1", "value2"])
    attr.raw.should eq OpenTelemetry::Attribute.new("key6", ["value1", "value2"])
  end

  it "can create an AnyAttribute for a Bool array" do
    attr = OpenTelemetry::AnyAttribute.new("key7", [true, false])
    attr.raw.should eq OpenTelemetry::Attribute.new("key7", [true, false])
  end

  it "can create an AnyAttribute for an Int32 array" do
    attr = OpenTelemetry::AnyAttribute.new("key8", [42, 84])
    attr.raw.should eq OpenTelemetry::Attribute.new("key8", [42, 84])
  end

  it "can create an AnyAttribute for an Int64 array" do
    attr = OpenTelemetry::AnyAttribute.new("key9", [42_i64, 84_i64])
    attr.raw.should eq OpenTelemetry::Attribute.new("key9", [42_i64, 84_i64])
  end

  it "can create an AnyAttribute for a Float64 array" do
    attr = OpenTelemetry::AnyAttribute.new("key10", [42.0, 84.0])
    attr.raw.should eq OpenTelemetry::Attribute.new("key10", [42.0, 84.0])
  end

  it "can append to an AnyAttribute that contains an array" do
    attr = OpenTelemetry::AnyAttribute.new("key11", [42, 84])
    attr << 42
    attr.value.should eq [42, 84, 42]

    attr = OpenTelemetry::AnyAttribute.new("key12", ["value1", "value2"])
    attr << "value3"
    attr.value.should eq ["value1", "value2", "value3"]

    attr = OpenTelemetry::AnyAttribute.new("key13", [true, false])
    attr << true
    attr.value.should eq [true, false, true]

    attr = OpenTelemetry::AnyAttribute.new("key14", [42_i64, 84_i64])
    attr << 42_i64
    attr.value.should eq [42_i64, 84_i64, 42_i64]

    attr = OpenTelemetry::AnyAttribute.new("key15", [42.0, 84.0])
    attr << 42.0
    attr.value.should eq [42.0_f64, 84.0_f64, 42.0_f64]
  end

  it "can access the key and value of the stored Attribute within an AnyAttribute" do
    attr = OpenTelemetry::AnyAttribute.new("key16", "value1")
    attr.key.should eq "key16"
    attr.value.should eq "value1"
  end

  it "can transparently index appropriate attributes" do
    attr = OpenTelemetry::AnyAttribute.new("key17", [42, 84])
    attr2 = OpenTelemetry::AnyAttribute.new("key18", "abcdefghijklmnopqrstuvwxyz")
    attr[0].should eq 42
    attr[1].should eq 84
    attr[1] = 43
    attr[1].should eq 43

    attr2[0].should eq 'a'
    attr2[1].should eq 'b'
    attr2[25].should eq 'z'
  end

  it "preserves a wrapped attribute and converts unsigned inputs to Int64" do
    raw = OpenTelemetry::Attribute.new("service", "search")
    attr = OpenTelemetry::AnyAttribute.new(raw)
    attr.raw.should eq raw
    attr.key.should eq "service"
    attr.value.should eq "search"
    OpenTelemetry::AnyAttribute.new("count", 7_u64).raw.should eq OpenTelemetry::Attribute.new("count", 7_i64)
    expect_raises(OverflowError) { OpenTelemetry::AnyAttribute.new("count", UInt64::MAX) }
  end

  it "promotes scalars to arrays and concatenates values while keeping the key" do
    batches = [["one"], [true], [2], [3_i64], [4.5]] of OpenTelemetry::ValueArrays
    batches.each do |batch|
      value = batch.first
      attr = OpenTelemetry::AnyAttribute.new("samples", value)
      attr << batch
      attr.key.should eq "samples"
      attr.value.should eq [value, value]
    end
  end

  it "looks up optional array elements and characters, and rejects scalar indexing" do
    attr = OpenTelemetry::AnyAttribute.new("samples", [3, 5])
    attr[-1]?.should eq 5
    attr[2]?.should be_nil
    expect_raises(IndexError) { attr[2] }
    text = OpenTelemetry::AnyAttribute.new("unit", "µs")
    text[0]?.should eq 'µ'
    text[2]?.should be_nil
    scalar = OpenTelemetry::AnyAttribute.new("count", 4)
    expect_raises(Exception, /Expected Attribute\(Array\)/) { scalar[0] }
    expect_raises(Exception, /Expected Attribute\(Array\)/) { scalar[0]? }
  end

  it "updates array elements for each supported value type" do
    batches = [["a", "b"], [true, false], [1, 2], [3_i64, 4_i64], [1.5, 2.5]] of OpenTelemetry::ValueArrays
    batches.each do |batch|
      attr = OpenTelemetry::AnyAttribute.new("samples", batch.dup)
      attr[0] = batch[1]
      attr.value.should eq [batch[1], batch[1]]
    end
  end

  it "serializes an escaped field name and its value in both JSON forms" do
    attr = OpenTelemetry::AnyAttribute.new(%(a"b), ["one", "two"])
    attr.to_json.should eq %("a\\"b":["one","two"])
    JSON.build { |json| json.object { attr.to_json(json) } }.should eq %({"a\\"b":["one","two"]})
  end
end
