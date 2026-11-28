module OpenTelemetry
  # Version information for the API shard and the specification it implements.
  # Concurrency: immutable.
  module API
    VERSION      = {{ read_file(__DIR__ + "/../../shard.yml").lines.find(&.starts_with?("version: ")).split[1] }}
    SPEC_VERSION = "1.63.0"
  end
end
