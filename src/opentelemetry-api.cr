# The OpenTelemetry API for creating and propagating traces.
# Concurrency: process-wide configuration is atomic and active contexts are fiber-local.
module OpenTelemetry
end

require "./api/version"
require "./api/error_handler"
require "./api/any_value"
require "./api/attributes"
require "./api/context"
require "./api/ext/fiber"
require "./api/instrumentation_scope"
require "./api/trace"
require "./api/baggage"
require "./api/propagation/getter_setter"
require "./api/propagation/text_map_propagator"
require "./api/propagation/noop"
require "./api/propagation/composite"
require "./api/propagation/trace_context"
require "./api/propagation/w3c_baggage"
require "./api/propagation/b3"
require "./api/globals"
