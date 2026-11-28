require "./spec_helper"

describe OpenTelemetry::Baggage do
  it "stores one case-sensitive UTF-8 value and opaque metadata per name" do
    original = OpenTelemetry::Baggage::EMPTY
    updated = original.set("équipe", "B% 💼", "opaque").set("Équipe", "")
    replaced = updated.set("équipe", "next")

    original.should be_empty
    updated.size.should eq(2)
    updated["équipe"]?.should eq("B% 💼")
    updated["Équipe"]?.should eq("")
    updated["unknown"]?.should be_nil
    updated.entry?("équipe").should eq(OpenTelemetry::Baggage::Entry.new("B% 💼", "opaque"))
    replaced.entry?("équipe").should eq(OpenTelemetry::Baggage::Entry.new("next"))
    updated.to_a.should contain({"équipe", OpenTelemetry::Baggage::Entry.new("B% 💼", "opaque")})
  end

  it "deletes from a copy and hands out an independent hash" do
    baggage = OpenTelemetry::Baggage.new.set("first", "1").set("second", "2")
    exported = baggage.to_h
    exported.delete("first")
    exported["second"] = "changed"

    baggage.delete("first").to_h.should eq({"second" => "2"})
    baggage.delete("unknown").to_h.should eq(baggage.to_h)
    baggage.to_h.should eq({"first" => "1", "second" => "2"})
  end

  it "reports invalid names and keeps the existing baggage" do
    baggage = OpenTelemetry::Baggage.new.set("existing", "value")
    APISpec.diagnostics do |reports|
      baggage.set("", "ignored").to_h.should eq(baggage.to_h)
      baggage.set("\xFF", "ignored").to_h.should eq(baggage.to_h)
      baggage.set("invalid", "\xFF").to_h.should eq(baggage.to_h)
      reports.size.should eq(3)
      reports.map(&.[2]).should eq([Log::Severity::Warn] * 3)
    end
  end

  it "inserts and clears baggage while preserving other context values" do
    key = OpenTelemetry::Context.create_key("other", Int32)
    base = OpenTelemetry::Context.root.with_value(key, 7)
    baggage = OpenTelemetry::Baggage.new.set("a", "1")
    attached = OpenTelemetry::Baggage.with(baggage, base)
    cleared = OpenTelemetry::Baggage.clear(attached)

    OpenTelemetry::Baggage.from(base).should be_empty
    OpenTelemetry::Baggage.from(attached).to_h.should eq(baggage.to_h)
    OpenTelemetry::Baggage.from(cleared).should be_empty
    cleared[key]?.should eq(7)
  end

  it "activates baggage for a block and restores it when the block fails" do
    outer = OpenTelemetry::Baggage.new.set("a", "outer")
    inner = OpenTelemetry::Baggage.new.set("a", "inner")
    result = OpenTelemetry::Baggage.with(outer) do
      expect_raises(Exception, "block failed") do
        OpenTelemetry::Baggage.with(inner) do
          OpenTelemetry::Baggage.current["a"]?.should eq("inner")
          OpenTelemetry::Baggage.from(OpenTelemetry::Baggage.clear).should be_empty
          raise "block failed"
        end
      end
      OpenTelemetry::Baggage.current["a"]?
    end
    result.should eq("outer")
    OpenTelemetry::Baggage.current.should be_empty
  end
end
