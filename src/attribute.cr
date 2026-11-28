require "./anyvalue"

module OpenTelemetry
  alias ValueType = String | Bool | Float64 | Int64 | Int32
  alias ValueArrays = Array(String) | Array(Bool) | Array(Float64) | Array(Int64) | Array(Int32)
  alias ValueTypes = ValueType | ValueArrays

  struct Attribute(K)
    getter key : String
    getter value : K

    def self.to_anyvalue(attribute)
      {% if parse_type("OpenTelemetry::Proto::Common::V1::AnyValue").resolve? %}
        case val = attribute.value
        when String
          Proto::Common::V1::AnyValue.new(string_value: val)
        when Bool
          Proto::Common::V1::AnyValue.new(bool_value: val)
        when Int
          Proto::Common::V1::AnyValue.new(int_value: val.to_i64)
        when Float
          Proto::Common::V1::AnyValue.new(double_value: val.to_f64)
        when Time
          Proto::Common::V1::AnyValue.new(string_value: val.to_rfc3339)
        else
          Proto::Common::V1::AnyValue.new
        end
      {% else %}
        raise NotImplementedError.new("Protobuf conversion requires the OpenTelemetry SDK")
      {% end %}
    end

    def self.from_h(hash)
      from_a({hash["key"], hash["value"]})
    end

    def self.from_a(ary)
      key = ary[0].as(String)
      value = ary[1]
      {% if @type == Attribute %}
        new(key, value)
      {% else %}
        new(key, value.as(K))
      {% end %}
    end

    def initialize(@value)
      @key = ""
    end

    def initialize(@key, @value)
    end

    def to_h
      {key => value}
    end

    def to_s(io : IO) : Nil
      io << value
    end

    def to_i
      value.to_i64
    end

    def to_f
      value.to_f64
    end

    def to_bool
      !!value
    end
  end
end
