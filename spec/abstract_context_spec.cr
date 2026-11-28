require "./spec_helper"

describe OpenTelemetry::API::AbstractContext do
  it "requires implementations for stack and key management" do
    api = OpenTelemetry::API::AbstractContext
    expect_raises(NotImplementedError, /self\.stack /) { api.stack }
    expect_raises(NotImplementedError, /self\.current /) { api.current }
    expect_raises(NotImplementedError, /self\.create_key /) { api.create_key }
    expect_raises(NotImplementedError, /self\.create_key /) { api.create_key("tenant") }
    expect_raises(NotImplementedError, /self\.clear /) { api.clear }
  end

  it "requires implementations for each way to attach, detach, or scope a context" do
    api = OpenTelemetry::API::AbstractContext
    context = OpenTelemetry::API::Context.new
    entries = {"tenant" => "blue"}
    expect_raises(NotImplementedError, /self\.attach /) { api.attach(context) }
    expect_raises(NotImplementedError, /self\.attach /) { api.attach(entries) }
    expect_raises(NotImplementedError, /self\.attach /) { api.attach(context) { :attached } }
    expect_raises(NotImplementedError, /self\.attach /) { api.attach(entries) { :attached } }
    expect_raises(NotImplementedError, /self\.detach /) { api.detach(context.object_id) }
    expect_raises(NotImplementedError, /self\.with /) { api.with(context) { :scoped } }
    expect_raises(NotImplementedError, /self\.with /) { api.with(entries) { :scoped } }
    expect_raises(NotImplementedError, /self\.with /) { api.with("tenant", "blue") { :scoped } }
  end

  it "requires implementations for each class reader and writer" do
    api = OpenTelemetry::API::AbstractContext
    expect_raises(NotImplementedError, /self\.\[\] /) { api["tenant"] }
    expect_raises(NotImplementedError, /self\.\[\]\? /) { api["tenant"]? }
    expect_raises(NotImplementedError, /self\.value /) { api.value("tenant") }
    expect_raises(NotImplementedError, /self\.value\? /) { api.value?("tenant") }
    expect_raises(NotImplementedError, /self\.\[\]= /) { api["tenant"] = "blue" }
    expect_raises(NotImplementedError, /self\.set_value /) { api.set_value("tenant", "blue") }
  end
end
