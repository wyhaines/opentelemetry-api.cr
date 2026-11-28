require "./spec_helper"

describe OpenTelemetry::API::Span::Kind do
  it "exposes the abstract kind and its wire values" do
    OpenTelemetry::API::Span::Kind.should eq OpenTelemetry::API::AbstractSpan::Kind
    OpenTelemetry::API::Span::Kind::Unspecified.value.should eq 0
    OpenTelemetry::API::Span::Kind::Internal.value.should eq 1
    OpenTelemetry::API::Span::Kind::Server.value.should eq 2
    OpenTelemetry::API::Span::Kind::Client.value.should eq 3
    OpenTelemetry::API::Span::Kind::Producer.value.should eq 4
    OpenTelemetry::API::Span::Kind::Consumer.value.should eq 5
  end
end
