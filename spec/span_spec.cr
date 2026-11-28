require "./spec_helper"

describe OpenTelemetry::API::Span do
  it "defines #initialize" do
    span = OpenTelemetry::API::Span.new("span")
    span.@name.should eq "span"
  end

  it "defines Span.builder" do
    span = OpenTelemetry::API::Span.build("span") do |spn|
      spn.@name.should eq "span"
      spn.name = "span2"
    end

    span.@name.should eq "span2"
  end

  it "builds an unnamed span and returns the object yielded to the block" do
    yielded = nil
    span = OpenTelemetry::API::Span.build do |building|
      building.name.should eq ""
      yielded = building
    end
    span.should be yielded
  end

  it "defines #name" do
    span = OpenTelemetry::API::Span.new("span")
    span.name.should eq "span"
  end

  it "defines #name=" do
    span = OpenTelemetry::API::Span.new("span")
    span.name = "span2"
    span.name.should eq "span2"
  end

  it "sets #start from the monotonic clock for each span" do
    before = Time.instant
    span = OpenTelemetry::API::Span.new("span")
    later_span = OpenTelemetry::API::Span.new("later span")
    after = Time.instant

    span.start.should be_a(Time::Instant)
    span.start.should be >= before
    later_span.start.should be >= span.start
    later_span.start.should be <= after
  end

  it "defines #start=" do
    span = OpenTelemetry::API::Span.new("span")
    actual_start = Time.instant
    span.start = actual_start
    span.start.should eq actual_start
  end

  it "defines #wall_start" do
    span = OpenTelemetry::API::Span.new("span")
    span.wall_start.should be_a(Time)
    span.wall_start.should be < Time.utc
  end

  it "defines #wall_start=" do
    span = OpenTelemetry::API::Span.new("span")
    actual_start = Time.utc
    span.wall_start = actual_start
    span.wall_start.should be_a(Time)
    span.wall_start.should eq actual_start
  end

  it "defines #finish" do
    span = OpenTelemetry::API::Span.new("span")
    span.finish.should be_nil
  end

  it "defines #finish=" do
    span = OpenTelemetry::API::Span.new("span")
    actual_finish = Time.instant
    span.finish = actual_finish
    span.finish.should be_a(Time::Instant)
    span.finish.should eq actual_finish

    span.finish = nil
    span.finish.should be_nil
  end

  it "measures a non-negative duration from #start to #finish" do
    span = OpenTelemetry::API::Span.new("span")
    span.finish = Time.instant

    finish = span.finish || fail("Expected a span finish time")
    duration = finish - span.start
    duration.should be_a(Time::Span)
    duration.should be >= Time::Span.zero
  end

  it "defines #wall_finish" do
    span = OpenTelemetry::API::Span.new("span")
    span.wall_finish.should be_nil
  end

  it "defines #wall_finish=" do
    span = OpenTelemetry::API::Span.new("span")
    actual_finish = Time.utc
    span.wall_finish = actual_finish
    span.wall_finish.should be_a(Time)
    span.wall_finish.should eq actual_finish
  end

  it "defines #events" do
    span = OpenTelemetry::API::Span.new("span")
    span.events.should be_a(Array(OpenTelemetry::API::Event))
    span.events.size.should eq 0
  end

  it "defines #events=" do
    span = OpenTelemetry::API::Span.new("span")
    span.events = [OpenTelemetry::API::Event.new("event")]
    span.events.should be_a(Array(OpenTelemetry::API::Event))
  end

  it "defines #attributes" do
    span = OpenTelemetry::API::Span.new("span")
    span.attributes.should be_a(Hash(String, OpenTelemetry::AnyAttribute))
    span.attributes.size.should eq 0
  end

  it "defines #attributes=" do
    attr = Hash(String, OpenTelemetry::AnyAttribute).new
    span = OpenTelemetry::API::Span.new("span")
    span.attributes = attr
    span.attributes.should be_a(Hash(String, OpenTelemetry::AnyAttribute))
    span.attributes.should eq attr
  end

  it "defines #parent" do
    span = OpenTelemetry::API::Span.new("span")
    span.parent.should be_nil
  end

  it "defines #parent=" do
    span = OpenTelemetry::API::Span.new("span")
    span.parent = OpenTelemetry::API::Span.new("span2")
    span.parent.should be_a(OpenTelemetry::API::Span)
    span.name.should eq "span"
    if span_parent = span.parent
      span_parent.name.should eq "span2"
    end
  end

  it "defines #children" do
    span = OpenTelemetry::API::Span.new("span")
    span.children.should be_a(Array(OpenTelemetry::API::Span))
    span.children.size.should eq 0
  end

  it "defines #children=" do
    span = OpenTelemetry::API::Span.new("span")
    span.children = [OpenTelemetry::API::Span.new("span2")]
    span.children.should be_a(Array(OpenTelemetry::API::Span))
    span.children.size.should eq 1
    if span_child = span.children[0]
      span_child.name.should eq "span2"
    end
  end

  it "defines #context" do
    span = OpenTelemetry::API::Span.new("span")
    span.context.should be_a(OpenTelemetry::API::SpanContext)
  end

  it "defines #context=" do
    ctx = OpenTelemetry::API::SpanContext.new
    span = OpenTelemetry::API::Span.new("span")
    span.context = ctx
    span.context.should be_a(OpenTelemetry::API::SpanContext)
    span.context.should eq ctx
  end

  it "defines #kind" do
    span = OpenTelemetry::API::Span.new("span")
    span.kind.should be_a(OpenTelemetry::API::Span::Kind)
    span.kind.should eq OpenTelemetry::API::Span::Kind::Internal
  end

  it "defines #kind=" do
    span = OpenTelemetry::API::Span.new("span")
    span.kind = OpenTelemetry::API::Span::Kind::Server
    span.kind.should be_a(OpenTelemetry::API::Span::Kind)
    span.kind.should eq OpenTelemetry::API::Span::Kind::Server
  end

  it "defines #status" do
    span = OpenTelemetry::API::Span.new("span")
    span.status.should be_a(OpenTelemetry::API::Status)
    span.status.code.value.should eq 0
  end

  it "defines #status=" do
    span = OpenTelemetry::API::Span.new("span")
    new_status = OpenTelemetry::API::Status.new
    new_status.code = OpenTelemetry::API::Status::StatusCode::Ok
    span.status = new_status
    span.status.should be_a(OpenTelemetry::API::Status)
    span.status.code.value.should eq 1
  end

  it "defines #is_recording" do
    span = OpenTelemetry::API::Span.new("span")
    span.is_recording.should be_true
  end

  it "defines #is_recording=" do
    span = OpenTelemetry::API::Span.new("span")
    span.is_recording = false
    span.is_recording.should be_false
  end

  it "defines #recording?" do
    span = OpenTelemetry::API::Span.new("span")
    span.recording?.should be_nil
  end

  it "defines #[]" do
    span = OpenTelemetry::API::Span.new("span")
    span["key"].should be_nil
  end

  it "defines #get_attribute" do
    span = OpenTelemetry::API::Span.new("span")
    span.get_attribute("key").should be_nil
  end

  it "defines #[]=" do
    span = OpenTelemetry::API::Span.new("span")
    (span["key"] = "value").should be_nil
  end

  it "defines #set_attribute" do
    span = OpenTelemetry::API::Span.new("span")
    span.set_attribute("key", "value").should be_nil
  end

  it "defines #add_event" do
    span = OpenTelemetry::API::Span.new("span")
    span.add_event("event").should be_nil

    span.add_event("event2") do |event|
      event.@name.should eq "event2"
    end
  end

  it "recognizes a 16-digit hex span ID in both MATCH constants" do
    {OpenTelemetry::API::AbstractSpan::MATCH, OpenTelemetry::API::Span::MATCH}.each do |pattern|
      pattern.match!("span=abCDef0123456789")["span_id"].should eq "abCDef0123456789"
      pattern.matches?("abcdef012345678").should be_false
    end
  end

  it "validates span IDs given as bytes or hex strings" do
    OpenTelemetry::API::AbstractSpan.validate_id(Bytes.new(8, 1)).should be_true
    OpenTelemetry::API::AbstractSpan.validate_id(Bytes.new(8, 0)).should be_false
    OpenTelemetry::API::AbstractSpan.validate_id(Bytes.new(16, 1)).should be_false
    OpenTelemetry::API::AbstractSpan.validate_id("abCDef0123456789").should be_true
    OpenTelemetry::API::AbstractSpan.validate_id("0000000000000000").should be_false
    OpenTelemetry::API::AbstractSpan.validate_id("abcdef012345678").should be_false
    OpenTelemetry::API::AbstractSpan.validate_id("span=abCDef0123456789").should be_false
    OpenTelemetry::API::Span.validate_id("abCDef0123456789").should be_true
  end

  it "leaves IDs, kind shortcuts, and export methods as no-ops" do
    span = OpenTelemetry::API::Span.new
    span.name.should eq ""
    span.id.should be_nil
    span.span_id.should be_nil
    span.client!.should be_nil
    span.server!.should be_nil
    span.producer!.should be_nil
    span.consumer!.should be_nil
    span.internal!.should be_nil
    span.kind.should eq OpenTelemetry::API::Span::Kind::Internal
    span.can_export?.should be_nil
    span.to_protobuf.should be_nil
    span.to_json.should be_nil
    io = IO::Memory.new
    span.to_json(JSON::Builder.new(io)).should be_nil
    io.to_s.should be_empty
  end

  it "yields a temporary event and ignores supplied event attributes" do
    span = OpenTelemetry::API::Span.new
    attributes = {"count" => OpenTelemetry::AnyAttribute.new("count", 2)}
    span.add_event("counted", attributes).should be_nil
    result = span.add_event do |event|
      event.name.should eq ""
      event.name = "temporary"
    end
    result.should eq "temporary"
    span.events.should be_empty
  end
end
