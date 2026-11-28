module OpenTelemetry::Trace
  # Flags carried in a W3C trace context.
  # Concurrency: immutable.
  @[Flags]
  enum TraceFlags : UInt8
    Sampled = 0x01
    Random  = 0x02

    def to_hex : String
      value.to_s(16).rjust(2, '0')
    end
  end
end
