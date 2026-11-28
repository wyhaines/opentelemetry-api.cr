require "./spec_helper"
require "yaml"

describe OpenTelemetry::API do
  it "declares the OpenTelemetry spec release and matches the shard version" do
    manifest = YAML.parse(File.read(File.join(__DIR__, "..", "shard.yml")))
    OpenTelemetry::API::VERSION.should eq(manifest["version"].as_s)
    OpenTelemetry::API::SPEC_VERSION.should eq("1.63.0")
  end
end
