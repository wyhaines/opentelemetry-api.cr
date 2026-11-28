require "./spec_helper"

describe OpenTelemetry::Trace::TraceState do
  it "parses Level 2 keys, preserves leading value spaces and accepts empty members" do
    state = OpenTelemetry::Trace::TraceState.parse("  vendor=  alpha beta \t, ,\t,9a@sys-_/x*=z  ,")
    state.to_header.should eq("vendor=  alpha beta,9a@sys-_/x*=z")
    state["vendor"]?.should eq("  alpha beta")
    state["missing"]?.should be_nil
    OpenTelemetry::Trace::TraceState.parse("").empty?.should be_true
    OpenTelemetry::Trace::TraceState.parse(", \t,").empty?.should be_true
  end

  it "caps lists at 32 members and evicts the rightmost entry on set" do
    header = (0...32).map { |i| "v#{i}=a" }.join(',')
    state = OpenTelemetry::Trace::TraceState.parse(header)
    state.size.should eq(32)
    updated = state.set("new", "entry")
    updated.size.should eq(32)
    updated.to_header.starts_with?("new=entry,v0=a").should be_true
    updated["v31"]?.should be_nil
    APISpec.diagnostics do |reports|
      OpenTelemetry::Trace::TraceState.parse(header + ",last=x").empty?.should be_true
      OpenTelemetry::Trace::TraceState.parse(header + ",").empty?.should be_true
      reports.size.should eq(2)
    end
  end

  it "moves an updated key to the front and deletes without editing the original" do
    original = OpenTelemetry::Trace::TraceState.parse("a=1,b=2,c=3")
    updated = original.set("b", "updated")
    updated.to_header.should eq("b=updated,a=1,c=3")
    updated.delete("a").to_header.should eq("b=updated,c=3")
    updated.delete("missing").should eq(updated)
    original.to_header.should eq("a=1,b=2,c=3")
  end

  it "reports invalid members, duplicate keys and invalid mutations" do
    original = OpenTelemetry::Trace::TraceState.parse("a=1")
    invalid = ["A=1", "a =1", "a=", "a=1=2", "a=é", "a=x\ty", "a=1,a=2", "#key=x", "#{"x" * 257}=v", "a=#{"x" * 257}"]
    APISpec.diagnostics do |reports|
      invalid.each { |header| OpenTelemetry::Trace::TraceState.parse(header).empty?.should be_true }
      original.set("a", "trailing ").should eq(original)
      original.set("a", "comma,").should eq(original)
      original.set("A", "x").should eq(original)
      original.delete("A").should eq(original)
      reports.size.should eq(invalid.size + 4)
    end
  end
end
