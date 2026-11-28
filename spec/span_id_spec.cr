require "./spec_helper"

describe OpenTelemetry::Trace::SpanId do
  it "round trips lowercase hex, a UInt64 and network-order bytes" do
    id = OpenTelemetry::Trace::SpanId.new(0x0123456789abcdef_u64)
    encoded = "0123456789abcdef"
    id.hex.should eq(encoded)
    id.to_s.should eq(encoded)
    id.to_u64.should eq(0x0123456789abcdef_u64)
    buffer = encoded.hexbytes
    OpenTelemetry::Trace::SpanId.from_hex(encoded).should eq(id)
    OpenTelemetry::Trace::SpanId.from_bytes(buffer).should eq(id)
    buffer[0] = 0_u8
    id.bytes.should eq(encoded.hexbytes)
    id.bytes[0] = 0_u8
    id.hex.should eq(encoded)
    id.valid?.should be_true
    OpenTelemetry::Trace::SpanId::INVALID.valid?.should be_false
  end

  it "rejects wrong lengths, uppercase and non-hex characters" do
    OpenTelemetry::Trace::SpanId.from_hex("a" * 15).should be_nil
    OpenTelemetry::Trace::SpanId.from_hex("a" * 17).should be_nil
    OpenTelemetry::Trace::SpanId.from_hex("A" * 16).should be_nil
    OpenTelemetry::Trace::SpanId.from_hex("g" * 16).should be_nil
    OpenTelemetry::Trace::SpanId.from_bytes(Bytes.new(9)).should be_nil
    OpenTelemetry::Trace::SpanId.from_hex("0" * 16).should eq(OpenTelemetry::Trace::SpanId::INVALID)
  end
end
