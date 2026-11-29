# Changelog

## 1.0.0 (unreleased)

SDK 1.0.0 pairs with API `~> 1.0`. This release implements the stable trace API, Context, Baggage, and propagation from OpenTelemetry Specification v1.63.0. The companion SDK uses OTLP proto v1.11.1, and instruments use Semantic Conventions v1.45.0. Logs and metrics are unimplemented in 1.0.

- **Tracing.** Named instrumentation scopes and proxy tracers follow the registered provider. The no-op API preserves a valid parent span context without an SDK. Spans use typed IDs, immutable span context and trace state, and explicit lifetime and mutation APIs.
- **Context and propagation.** Typed keys, fiber-local activation, inheritance at fiber creation, and explicit context capture replace mutable fiber state. The API includes W3C Trace Context and Baggage, B3, composite, and no-op propagators. Incoming W3C baggage is limited to 64 members and 8192 bytes.
- **Attributes and error handling.** Immutable `Attributes` and `AnyValue` replace legacy attribute wrappers. Telemetry failures go through a configurable diagnostic handler. Event builder failures skip the event, and span blocks still propagate application exceptions.
- **Packaging.** `require "opentelemetry-api"` loads the API and no-op implementations. The standalone API has no shard dependencies. Legacy abstract types, serialization hooks, and mutable span setters were removed.

See [Upgrading from 0.x](UPGRADING.md).
