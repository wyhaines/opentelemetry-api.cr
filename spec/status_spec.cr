require "./spec_helper"

describe OpenTelemetry::API::Status do
  it "defines #a constructor that takes a status code and message" do
    status = OpenTelemetry::API::Status.new(OpenTelemetry::API::Status::StatusCode::Ok, "OK")
    status.code.should eq OpenTelemetry::API::Status::StatusCode::Ok
    status.message.should eq "OK"
  end

  it "defines #ok!" do
    status = OpenTelemetry::API::Status.new(OpenTelemetry::API::Status::StatusCode::Ok, "OK")
    status.ok!.should be_nil
  end

  it "defines #error!" do
    status = OpenTelemetry::API::Status.new(OpenTelemetry::API::Status::StatusCode::Ok, "OK")
    status.error!.should be_nil
  end

  it "defines #unset!" do
    status = OpenTelemetry::API::Status.new(OpenTelemetry::API::Status::StatusCode::Ok, "OK")
    status.unset!.should be_nil
  end

  it "defines #pb_status_code" do
    status = OpenTelemetry::API::Status.new(OpenTelemetry::API::Status::StatusCode::Ok, "OK")
    status.pb_status_code.should be_nil
  end

  it "defines #to_protobuf" do
    status = OpenTelemetry::API::Status.new(OpenTelemetry::API::Status::StatusCode::Ok, "OK")
    status.to_protobuf.should be_nil
  end

  it "defines #to_json" do
    status = OpenTelemetry::API::Status.new(OpenTelemetry::API::Status::StatusCode::Ok, "OK")
    status.to_json.should be_nil
    status.to_json(JSON::Builder.new(IO::Memory.new)).should be_nil
  end

  it "defaults to Unset with an empty message and allows explicit property updates" do
    status = OpenTelemetry::API::Status.new
    status.code.should eq OpenTelemetry::API::Status::StatusCode::Unset
    status.message.should eq ""
    status.code = OpenTelemetry::API::Status::StatusCode::Error
    status.message = "timeout"
    status.ok!("recovered").should be_nil
    status.error!("retry").should be_nil
    status.unset!("cleared").should be_nil
    status.code.should eq OpenTelemetry::API::Status::StatusCode::Error
    status.message.should eq "timeout"
  end

  it "exposes the status codes and their wire values" do
    OpenTelemetry::API::Status::StatusCode.should eq OpenTelemetry::API::AbstractStatus::StatusCode
    OpenTelemetry::API::Status::StatusCode.values.map { |code| {code.to_s, code.value} }.should eq [
      {"Unset", 0}, {"Ok", 1}, {"Error", 2},
    ]
  end
end
