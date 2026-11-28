require "./spec_helper"

describe OpenTelemetry::Trace::TraceId do
  it "round trips lowercase hex, two words and network-order bytes" do
    id = OpenTelemetry::Trace::TraceId.new(0x0123456789abcdef_u64, 0xfedcba9876543210_u64)
    encoded = "0123456789abcdeffedcba9876543210"
    id.hex.should eq(encoded)
    id.to_s.should eq(encoded)
    id.high.should eq(0x0123456789abcdef_u64)
    id.low.should eq(0xfedcba9876543210_u64)
    buffer = encoded.hexbytes
    OpenTelemetry::Trace::TraceId.from_hex(encoded).should eq(id)
    OpenTelemetry::Trace::TraceId.from_bytes(buffer).should eq(id)
    buffer[0] = 0_u8
    id.bytes.should eq(encoded.hexbytes)
    id.bytes[0] = 0_u8
    id.hex.should eq(encoded)
    id.valid?.should be_true
    OpenTelemetry::Trace::TraceId::INVALID.valid?.should be_false
  end

  it "rejects wrong lengths, uppercase and non-hex characters" do
    OpenTelemetry::Trace::TraceId.from_hex("a" * 31).should be_nil
    OpenTelemetry::Trace::TraceId.from_hex("a" * 33).should be_nil
    OpenTelemetry::Trace::TraceId.from_hex("A" * 32).should be_nil
    OpenTelemetry::Trace::TraceId.from_hex("g" * 32).should be_nil
    OpenTelemetry::Trace::TraceId.from_bytes(Bytes.new(15)).should be_nil
    OpenTelemetry::Trace::TraceId.from_hex("0" * 32).should eq(OpenTelemetry::Trace::TraceId::INVALID)
  end
end
