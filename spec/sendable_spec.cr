require "./spec_helper"

describe OpenTelemetry::Sendable do
  it "reports a size of one for both API sendables" do
    {OpenTelemetry::API::Span.new, OpenTelemetry::API::Resource.new}.each do |sendable|
      sendable.should be_a(OpenTelemetry::Sendable)
      sendable.size.should eq 1
    end
  end
end
