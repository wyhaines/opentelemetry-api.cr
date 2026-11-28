require "./spec_helper"

describe "tracer names" do
  it "warns for nil and empty names and still supplies working tracers named empty" do
    provider = APISpec::RecordingProvider.new
    APISpec.diagnostics do |reports|
      {nil, ""}.each do |name|
        provider.tracer(name, "1.0", schema_url: "schema", attributes: {key: "value"}).start_span("span").recording?.should be_true
        provider.scopes.receive.should eq(OpenTelemetry::InstrumentationScope.new("", "1.0", "schema", {key: "value"}))
      end
      reports.map(&.[2]).should eq([Log::Severity::Warn, Log::Severity::Warn])
    end
  end
end
