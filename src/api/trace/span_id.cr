module OpenTelemetry::Trace
  private module IdHex
    # Decodes up to 16 lowercase hex digits into one word.
    def self.decode(hex : Bytes) : UInt64?
      result = 0_u64
      hex.each do |byte|
        digit = case byte
                when 0x30..0x39 then byte - 0x30
                when 0x61..0x66 then byte - 0x61 + 10
                else                 return
                end
        result = (result << 4) | digit.to_u64
      end
      result
    end
  end

  # An eight-byte span identifier stored by value.
  # Concurrency: immutable.
  struct SpanId
    INVALID = new(0_u64)

    def initialize(@value : UInt64)
    end

    def self.from_hex(hex : String) : SpanId?
      return unless hex.bytesize == 16

      IdHex.decode(hex.to_slice).try { |value| new(value) }
    end

    def self.from_bytes(bytes : Bytes) : SpanId?
      return unless bytes.size == 8

      new(IO::ByteFormat::BigEndian.decode(UInt64, bytes))
    end

    def valid? : Bool
      @value != 0
    end

    def hex : String
      bytes.hexstring
    end

    def bytes : Bytes
      result = Bytes.new(8)
      IO::ByteFormat::BigEndian.encode(@value, result)
      result
    end

    def to_u64 : UInt64
      @value
    end

    def_equals_and_hash @value

    def to_s(io : IO) : Nil
      io << hex
    rescue ex
      OpenTelemetry.handle_error(ex, "Could not render span ID")
    end
  end
end
