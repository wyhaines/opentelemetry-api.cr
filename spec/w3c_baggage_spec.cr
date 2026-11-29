require "./spec_helper"
require "http/headers"

private struct FirstBaggageGetter
  def get(carrier : String?, key : String) : String?
    carrier if key == "baggage"
  end
end

describe OpenTelemetry::Propagation::W3CBaggage do
  it "round-trips percent, reserved characters and UTF-8 values" do
    propagator = OpenTelemetry::Propagation::W3CBaggage.new
    baggage = OpenTelemetry::Baggage.new.set("account", "a%20b+,;\\\" é")
    root = OpenTelemetry::Context.root
    target = {} of String => String
    propagator.inject(target, OpenTelemetry::Baggage.with(baggage, root))

    target["baggage"].should eq("account=a%2520b+%2C%3B%5C%22%20%C3%A9")
    OpenTelemetry::Baggage.from(propagator.extract(target, root)).to_h.should eq(baggage.to_h)
  end

  it "joins headers in wire order, merges entries, and scrubs decoded UTF-8" do
    propagator = OpenTelemetry::Propagation::W3CBaggage.new
    headers = HTTP::Headers.new
    headers.add("baggage", "a=first, empty=, badutf=%FF")
    headers.add("baggage", "a = last=one+two, escaped=%20")
    base = OpenTelemetry::Baggage.with(OpenTelemetry::Baggage.new.set("a", "old").set("carry", "yes"), OpenTelemetry::Context.root)

    result = propagator.extract(headers, base)
    OpenTelemetry::Baggage.from(result).to_h.should eq({"a" => "last=one+two", "empty" => "", "badutf" => "�", "escaped" => " ", "carry" => "yes"})
    OpenTelemetry::Baggage.from(base)["a"]?.should eq("old")
  end

  it "skips malformed members and uses first-value getters when necessary" do
    propagator = OpenTelemetry::Propagation::W3CBaggage.new
    base = OpenTelemetry::Context.root
    APISpec.diagnostics do |reports|
      malformed = "broken, bad key=x, badvalue=a b, badescape=%2q, badprop=v;no good, raw=é"
      getter = FirstBaggageGetter.new
      propagator.extract(nil, base, getter).should eq(base)
      propagator.extract(malformed, base, getter).should eq(base)
      mixed = propagator.extract("#{malformed}, good=a%2Bb", base, getter)
      OpenTelemetry::Baggage.from(mixed).to_h.should eq({"good" => "a+b"})
      reports.size.should eq(2)
    end
  end

  it "keeps the first 64 list members of a 2,048-member header and reports once" do
    propagator = OpenTelemetry::Propagation::W3CBaggage.new
    members = Array.new(2048) { |i| "k#{i}=v" }
    members[0] = "malformed"
    carrier = {"baggage" => members.join(',')}

    APISpec.diagnostics do |reports|
      result = propagator.extract(carrier, APISpec::Context.root)
      OpenTelemetry::Baggage.from(result).map(&.[0]).should eq((1...64).map { |i| "k#{i}" })
      reports.size.should eq(1)
    end
  end

  it "allocates a bounded amount when extracting 64 distinct members" do
    propagator = OpenTelemetry::Propagation::W3CBaggage.new
    carrier = {"baggage" => (0...64).join(',') { |i| "k#{i}=v" }}
    root = APISpec::Context.root
    before = GC.stats.total_bytes
    result = propagator.extract(carrier, root)
    allocated = GC.stats.total_bytes - before

    allocated.should be < 64 * 1024
    OpenTelemetry::Baggage.from(result).size.should eq(64)
  end

  it "counts the wire bytes and the delimiter between fields and keeps only complete members" do
    propagator = OpenTelemetry::Propagation::W3CBaggage.new
    root = APISpec::Context.root
    fits = "b=#{"x" * 8184};p"
    APISpec.diagnostics do |reports|
      exact = propagator.extract({"baggage" => ["a=x", fits]}, root)
      OpenTelemetry::Baggage.from(exact).entry?("b").try(&.metadata).should eq("p")
      reports.should be_empty

      extra_field = propagator.extract({"baggage" => ["a=x", fits, "c=x"]}, root)
      OpenTelemetry::Baggage.from(extra_field).map(&.[0]).should eq(["a", "b"])

      split_member = propagator.extract({"baggage" => ["a=x", "#{fits}q,c=x"]}, root)
      OpenTelemetry::Baggage.from(split_member).to_h.should eq({"a" => "x"})
      reports.size.should eq(2)
    end
  end

  it "reports unrepresentable names once, keeps legal metadata, and omits invalid metadata" do
    propagator = OpenTelemetry::Propagation::W3CBaggage.new
    root = OpenTelemetry::Context.root
    extracted = propagator.extract({"baggage" => "ok=on; region = eu%20west;flag;k=a=b"}, root)
    baggage = OpenTelemetry::Baggage.from(extracted)
    baggage.entry?("ok").try(&.metadata).should eq(" region = eu%20west;flag;k=a=b")
    baggage = baggage.set("équipe", "ignored").set("bad key", "ignored").set("keep", "yes", "bad,metadata")
    target = {} of String => String
    APISpec.diagnostics do |reports|
      OpenTelemetry::Baggage.with(baggage) do
        propagator.inject(target, root)
        target.should be_empty
        propagator.inject(target, OpenTelemetry::Baggage.with(baggage, root))
      end
      reports.size.should eq(1)
    end
    target["baggage"].should eq("ok=on; region = eu%20west;flag;k=a=b,keep=yes")
    propagator.fields.should eq(["baggage"])
  end

  it "counts escaped bytes, metadata, and delimiters at the 8192-byte boundary" do
    propagator = OpenTelemetry::Propagation::W3CBaggage.new
    root = OpenTelemetry::Context.root
    baggage = OpenTelemetry::Baggage.new.set("a", "%").set("b", "x" * 8182, "p").set("c", "overflow")
    target = {} of String => String
    propagator.inject(target, OpenTelemetry::Baggage.with(baggage, root))
    target["baggage"].bytesize.should eq(8192)
    target["baggage"].should eq("a=%25,b=#{"x" * 8182};p")

    target.clear
    baggage = OpenTelemetry::Baggage.new.set("a", "%" * 2731)
    propagator.inject(target, OpenTelemetry::Baggage.with(baggage, root))
    target.should be_empty
  end

  it "caps injection at 64 whole members across the serialized header" do
    propagator = OpenTelemetry::Propagation::W3CBaggage.new
    root = OpenTelemetry::Context.root
    baggage = OpenTelemetry::Baggage.new.set("too_big", "x" * 8192)
    65.times { |i| baggage = baggage.set("key#{i}", "v") }
    target = {} of String => String
    propagator.inject(target, OpenTelemetry::Baggage.with(baggage, root))
    entries = target["baggage"].split(',')
    entries.size.should eq(64)
    entries.should eq(Array.new(64) { |i| "key#{i}=v" })
  end
end
