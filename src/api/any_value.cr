require "base64"
require "json"

module OpenTelemetry
  # A scalar, byte sequence, array, or map suitable for telemetry attributes.
  # Mutable input is copied and readers receive independent copies.
  # Arrays and maps take more work to convert and render than scalars.
  # Concurrency: immutable and safe to share.
  struct AnyValue
    # The type of an attribute value.
    # Concurrency: immutable.
    enum Kind
      Empty
      Bool
      Int
      Float
      String
      Bytes
      Array
      Map
    end

    EMPTY = new(nil)

    @value : (Bool | Int64 | Float64 | String | Bytes | Array(AnyValue) | Hash(String, AnyValue))?

    def initialize(@value : (Bool | Int64 | Float64 | String)?)
    end

    private def initialize(@value : Bytes | Array(AnyValue) | Hash(String, AnyValue), *, owned : Bool)
    end

    def self.new(value : AnyValue) : AnyValue
      value
    end

    def self.new(value : Bytes) : AnyValue
      new(value.dup, owned: true)
    end

    def self.new(value : Int8 | Int16 | Int32 | UInt8 | UInt16 | UInt32) : AnyValue
      new(value.to_i64)
    end

    def self.new(value : UInt64 | Int128 | UInt128) : AnyValue
      fits = if value.is_a?(Int128)
               Int64::MIN.to_i128 <= value <= Int64::MAX.to_i128
             else
               value <= Int64::MAX.to_u64
             end
      new(fits ? value.to_i64 : value.to_s)
    end

    def self.new(value : Float32) : AnyValue
      new(value.to_f64)
    end

    def self.new(value : Array(T)) : AnyValue forall T
      new(value.map { |element| new(element) }, owned: true)
    end

    def self.new(value : Hash(String, T)) : AnyValue forall T
      new(value.transform_values { |element| new(element) }, owned: true)
    end

    def self.new(value : NamedTuple) : AnyValue
      entries = {} of String => AnyValue
      value.each { |key, element| entries[key.to_s] = new(element) }
      new(entries, owned: true)
    end

    def kind : Kind
      case @value
      when Nil                    then Kind::Empty
      when Bool                   then Kind::Bool
      when Int64                  then Kind::Int
      when Float64                then Kind::Float
      when String                 then Kind::String
      when Bytes                  then Kind::Bytes
      when Array(AnyValue)        then Kind::Array
      when Hash(String, AnyValue) then Kind::Map
      else                             Kind::Empty
      end
    end

    def empty? : Bool
      @value.nil?
    end

    def as_s? : String?
      @value.as?(String)
    end

    def as_bool? : Bool?
      @value.as?(Bool)
    end

    def as_i64? : Int64?
      @value.as?(Int64)
    end

    def as_f64? : Float64?
      @value.as?(Float64)
    end

    def as_bytes? : Bytes?
      @value.as?(Bytes).try(&.dup)
    end

    # Returns the number of elements, entries, or bytes. Scalars have size zero.
    def size : Int32
      case value = @value
      when Bytes, Array(AnyValue), Hash(String, AnyValue)
        value.size
      else
        0
      end
    end

    def []?(index : Int) : AnyValue?
      @value.as?(Array(AnyValue)).try(&.[index]?)
    end

    def []?(key : String) : AnyValue?
      @value.as?(Hash(String, AnyValue)).try(&.[key]?)
    end

    def each_element(& : AnyValue ->) : Nil
      if value = @value.as?(Array(AnyValue))
        value.each { |element| yield element }
      end
    end

    def each_entry(& : String, AnyValue ->) : Nil
      if value = @value.as?(Hash(String, AnyValue))
        value.each { |key, element| yield key, element }
      end
    end

    # Writes an independent byte slice when the value contains bytes.
    def write_bytes(io : IO) : Nil
      if bytes = as_bytes?
        io.write(bytes)
      end
    rescue ex
      OpenTelemetry.handle_error(ex, "Could not write AnyValue bytes")
    end

    def to_a : Array(AnyValue)?
      @value.as?(Array(AnyValue)).try(&.dup)
    end

    def to_h : Hash(String, AnyValue)?
      @value.as?(Hash(String, AnyValue)).try(&.dup)
    end

    def unwrap : (Bool | Int64 | Float64 | String | Bytes | Array(AnyValue) | Hash(String, AnyValue))?
      case value = @value
      when Bytes, Array(AnyValue), Hash(String, AnyValue)
        value.dup
      else
        value
      end
    end

    def ==(other : AnyValue) : Bool
      if (float = as_f64?) && float.nan?
        return other.as_f64?.try(&.nan?) || false
      end

      kind == other.kind && @value == other.@value
    end

    def hash(hasher)
      @value.hash(kind.hash(hasher))
    end

    # Writes the representation for protocols that carry attribute values as strings.
    def to_s(io : IO) : Nil
      case value = @value
      when Nil
        nil
      when Bytes
        io << Base64.strict_encode(value)
      when Float64
        io << float_text(value)
      when Array(AnyValue), Hash(String, AnyValue)
        JSON.build(io) { |json| write_json(json) }
      else
        io << value
      end
    rescue ex
      OpenTelemetry.handle_error(ex, "Could not render AnyValue")
    end

    protected def write_json(json : JSON::Builder) : Nil
      case value = @value
      when Nil
        json.null
      when Bytes
        json.string(Base64.strict_encode(value))
      when String
        json.string(value.scrub)
      when Float64
        value.finite? ? json.number(value) : json.string(float_text(value))
      when Array(AnyValue)
        json.array { value.each(&.write_json(json)) }
      when Hash(String, AnyValue)
        json.object { value.each { |key, element| json.field(key.scrub) { element.write_json(json) } } }
      else
        value.to_json(json)
      end
    end

    private def float_text(value : Float64) : String
      case value.infinite?
      when -1 then "-Infinity"
      when  1 then "Infinity"
      else         value.nan? ? "NaN" : value.to_s
      end
    end
  end
end
