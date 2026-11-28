require "./spec_helper"

describe OpenTelemetry::API::TraceFlags do
  it "uses the low bit for sampling" do
    flags = OpenTelemetry::API::TraceFlags
    OpenTelemetry::API::TraceFlags::None.value.should eq 0
    OpenTelemetry::API::TraceFlags::Sampled.value.should eq 1
    OpenTelemetry::API::TraceFlags::All.should eq OpenTelemetry::API::TraceFlags::Sampled
    flags.new(0x02).sampled?.should be_false
    flags.new(0x03).sampled?.should be_true
  end
end
