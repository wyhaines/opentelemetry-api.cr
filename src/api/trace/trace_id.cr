module OpenTelemetry::Trace
  # A sixteen-byte trace identifier stored by value.
  # Concurrency: immutable.
  struct TraceId
    INVALID = new(0_u64, 0_u64)

    getter high : UInt64
    getter low : UInt64

    def initialize(@high : UInt64, @low : UInt64)
    end

    def self.from_hex(hex : String) : TraceId?
      return unless hex.bytesize == 32

      digits = hex.to_slice
      high = IdHex.decode(digits[0, 16])
      low = IdHex.decode(digits[16, 16])
      new(high, low) if high && low
    end

    def self.from_bytes(bytes : Bytes) : TraceId?
      return unless bytes.size == 16

      format = IO::ByteFormat::BigEndian
      new(format.decode(UInt64, bytes[0, 8]), format.decode(UInt64, bytes[8, 8]))
    end

    def valid? : Bool
      @high != 0 || @low != 0
    end

    def hex : String
      bytes.hexstring
    end

    def bytes : Bytes
      result = Bytes.new(16)
      format = IO::ByteFormat::BigEndian
      format.encode(@high, result[0, 8])
      format.encode(@low, result[8, 8])
      result
    end

    def_equals_and_hash @high, @low

    def to_s(io : IO) : Nil
      io << hex
    rescue ex
      OpenTelemetry.handle_error(ex, "Could not render trace ID")
    end
  end
end
