require "./spec_helper"

describe OpenTelemetry::Trace::Status do
  it "keeps a description only for Error" do
    OpenTelemetry::Trace::Status.new(:unset, "detail").should eq(OpenTelemetry::Trace::Status::UNSET)
    OpenTelemetry::Trace::Status.new(:ok, "detail").should eq(OpenTelemetry::Trace::Status::OK)
    error = OpenTelemetry::Trace::Status.error("detail")
    error.code.error?.should be_true
    error.description.should eq("detail")
    OpenTelemetry::Trace::Status.error.description.should eq("")
  end

  it "ignores unset on a span and supplies its status helpers" do
    span = APISpec::RecordingSpan.new("span", APISpec.span_context)
    span.error!("failed").should be(span)
    span.set_status(:unset)
    span.status.should eq(OpenTelemetry::Trace::Status.error("failed"))
    span.ok!.should be(span)
    span.error!("late")
    span.status.should eq(OpenTelemetry::Trace::Status::OK)
  end
end
