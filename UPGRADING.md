# Upgrading the API from 0.x to 1.0

Use `require "opentelemetry-api"` for interfaces, values, and no-op implementations. Replace `require "opentelemetry-api/src/interfaces"` with that single entry point. Library shards can depend on the API alone. Applications that record traces should install SDK 1.0 with API `~> 1.0`.

## Tracers and span lifetime

`OpenTelemetry::Trace` is now a module for span and context helpers. The old `Trace` class and `Tracer` alias are gone. Replace the 0.x global trace, tracer and `in_span` macro with a named tracer. Choose its scope name for the library or component doing the instrumentation.

0.x, with the SDK loaded

```crystal
# readme: skip
OpenTelemetry.in_span("fetch item") do |span|
  span.client!
  span["cache.hit"] = false
  span.status.error!("item unavailable")
end
```

1.0

```crystal
require "opentelemetry-api"

tracer = OpenTelemetry.tracer("example.inventory")
tracer.in_span("fetch item", kind: :client, attributes: {"cache.hit" => false}) do |span|
  span["cache.retries"] = 1
  span.add_event("lookup completed") { |attrs| attrs["region"] = "west" }
  span.error!("item unavailable")
end
```

`in_span` activates the span and ends it when the block exits. It records and re-raises escaping application exceptions by default. Blocks that always raise are supported. The `add_event` builder receives an `Attributes::Builder`. If the builder raises, the API reports the error and skips the event. Use `record_exception` for exception events.

Pass sampler-relevant attributes at span creation. `span["key"] = value` still works for later writes. Use `tracer.enabled?` to avoid expensive attribute preparation when tracing is disabled. Replace `Span::Kind` with `Trace::SpanKind`. Set kind at creation and use predicates such as `kind.client?` to inspect it. Use `span.ok!`, `span.error!(description)`, or assign a `Trace::Status` value such as `Trace::Status::OK`, `Trace::Status::UNSET` or `Trace::Status.error(description)`.

Use `tracer.start_span` for non-block work and call `span.end` in `ensure`. To make that span current, attach a context carrying it. This replaces the non-block macro and `OpenTelemetry.close_span`.

```crystal
require "opentelemetry-api"

tracer = OpenTelemetry.tracer("example.worker")
span = tracer.start_span("refresh", kind: :internal)
token = OpenTelemetry::Context.attach(OpenTelemetry::Trace.with_span(span))
begin
  span.add_event("refresh started")
ensure
  span.end
  OpenTelemetry::Context.detach(token)
end
```

`OpenTelemetry.current_span` and `OpenTelemetry::Trace.current_span` always return a span. Replace a nil check with `recording?` when deciding whether to add telemetry. To read identity or propagation state, use `span.span_context`. Replace `OpenTelemetry::Span` type annotations with `OpenTelemetry::Trace::Span`.

`Span.new`, `Span.build`, and direct mutation of the span's parent, context, children, recording state, kind, start times, event list, or attribute collection have been removed. Supply `context:`, `kind:`, `start_time:`, `links:` and `attributes:` at creation as needed. Use the span methods for name, status, attributes, events and links, and `span.end(end_time)` for an explicit end time. `Span#[]` is removed. Keep values you need in application code, or use the SDK's read interfaces in a processor.

## Context, identity and propagation

Context values are typed and bindings are immutable. Define one key per value and reuse that key. Keys with the same name are distinct. The old mutable context and the `Fiber#current_span`, `current_trace` and `context_stack` accessors are gone. Use `Context.current`, `Context.with`, and `Trace.current_span` instead.

0.x, with the SDK loaded

```crystal
# readme: skip
key = OpenTelemetry::Context.create_key("account")
OpenTelemetry::Context[key] = "west"
```

1.0

```crystal
require "opentelemetry-api"

key = OpenTelemetry::Context.create_key("account", String)
context = OpenTelemetry::Context.current.with_value(key, "west")
callback = context.wrap do
  puts OpenTelemetry::Context.current[key]?
end
callback.call
```

New fibers inherit their creator's current context. Use `ctx.wrap { ... }` for existing workers and for `Isolated` execution contexts on Crystal 1.19 and 1.20 with `-Dpreview_mt -Dexecution_context`. Manual attachments must detach in reverse order on the same fiber.

Replace mutable `SpanContext` fields and `SpanContext::Config` with a new `Trace::SpanContext` built from `Trace::TraceId`, `Trace::SpanId` and the propagation fields. Use `TraceState#set` or `#delete` to obtain a new trace state, and `#to_header` to serialize it.

0.x, with the SDK loaded

```crystal
# readme: skip
span_context.trace_state["vendor"] = "state"
span_context.remote = true
```

1.0

```crystal
require "opentelemetry-api"

trace_id = OpenTelemetry::Trace::TraceId.from_hex("4bf92f3577b34da6a3ce929d0e0e4736").not_nil!
span_id = OpenTelemetry::Trace::SpanId.from_hex("00f067aa0ba902b7").not_nil!
state = OpenTelemetry::Trace::TraceState::EMPTY.set("vendor", "state")
context = OpenTelemetry::Trace::SpanContext.new(
  trace_id: trace_id,
  span_id: span_id,
  trace_state: state,
  remote: true,
)
puts context.hex_trace_id
```

The old `TraceContext::TraceParent` type is gone. TextMap extraction returns a `Context` carrying the remote span and any other propagated values. Pass that context to your tracer. Injection uses the current context by default and also accepts one explicitly. Use the global propagator if the application selects propagators.

0.x, with the SDK loaded

```crystal
# readme: skip
parent = OpenTelemetry::Propagation::TraceContext.new.extract(request.headers)
```

1.0

```crystal
require "http/request"
require "opentelemetry-api"

request = HTTP::Request.new("GET", "/items")
propagator = OpenTelemetry.propagator
parent = propagator.extract(request.headers, OpenTelemetry::Context.root)
OpenTelemetry.tracer("example.http").in_span("GET", kind: :server, context: parent) do
  outgoing = HTTP::Headers.new
  propagator.inject(outgoing, OpenTelemetry::Context.current)
end
```

## Data and removed interfaces

Use `OpenTelemetry::Attributes` and `OpenTelemetry::AnyValue` for attribute snapshots. Replace `AnyAttribute`, `Attribute(T)` and the old value wrappers with ordinary Crystal values at call sites. An `AnyValue` can be inspected with typed accessors such as `as_s?` or copied out with `unwrap`. Export and serialization of spans belong to the SDK. The old `Abstract*` and `Sendable` interfaces are gone, along with export methods such as `to_protobuf`, `to_json`, and `can_export?` on API tracing interfaces.

See the [SDK migration guide](https://github.com/wyhaines/opentelemetry-sdk.cr/blob/main/UPGRADING.md) for provider, sampler, exporter and environment changes.
