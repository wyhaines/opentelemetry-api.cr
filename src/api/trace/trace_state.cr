module OpenTelemetry::Trace
  # An ordered collection of validated W3C tracestate members.
  # Concurrency: immutable and safe to share.
  struct TraceState
    include Enumerable({String, String})

    MAX_MEMBERS = 32
    EMPTY       = new([] of {String, String})

    protected def initialize(@entries : Array({String, String}))
    end

    # Parses a W3C Trace Context Level 2 header. Invalid headers yield an empty state.
    def self.parse(header : String) : TraceState
      members = header.split(',', MAX_MEMBERS + 1)
      if members.size > MAX_MEMBERS
        OpenTelemetry.handle_error(message: "Tracestate exceeds #{MAX_MEMBERS} members", severity: :debug)
        return EMPTY
      end

      entries = [] of {String, String}
      members.each do |member|
        member = member.strip(" \t")
        next if member.empty?

        key, _, value = member.partition('=')
        unless valid_key?(key) && valid_value?(value) && entries.none? { |entry| entry[0] == key }
          OpenTelemetry.handle_error(message: "Invalid or duplicate tracestate member", severity: :debug)
          return EMPTY
        end
        entries << {key, value}
      end
      entries.empty? ? EMPTY : new(entries)
    end

    def []?(key : String) : String?
      @entries.find { |entry| entry[0] == key }.try(&.[1])
    end

    # Places a member first, removing the rightmost member if necessary.
    def set(key : String, value : String) : TraceState
      unless TraceState.valid_key?(key) && TraceState.valid_value?(value)
        OpenTelemetry.handle_error(message: "Invalid tracestate key or value", severity: :warn)
        return self
      end

      entries = [{key, value}]
      @entries.each do |entry|
        break if entries.size == MAX_MEMBERS
        entries << entry unless entry[0] == key
      end
      TraceState.new(entries)
    end

    def delete(key : String) : TraceState
      unless TraceState.valid_key?(key)
        OpenTelemetry.handle_error(message: "Invalid tracestate key", severity: :warn)
        return self
      end
      return self unless self[key]?

      TraceState.new(@entries.reject { |entry| entry[0] == key })
    end

    def size : Int32
      @entries.size
    end

    def empty? : Bool
      @entries.empty?
    end

    def each(& : {String, String} ->) : Nil
      @entries.each { |entry| yield entry }
    end

    def to_header : String
      String.build do |io|
        @entries.join(io, ',') { |(key, value), buffer| buffer << key << '=' << value }
      end
    end

    def_equals_and_hash @entries

    protected def self.valid_key?(key : String) : Bool
      return false unless 1 <= key.bytesize <= 256

      first = key.byte_at(0)
      return false unless (0x61..0x7a).includes?(first) || (0x30..0x39).includes?(first)

      key.to_slice.all? do |byte|
        case byte
        when 0x61..0x7a, 0x30..0x39, '_'.ord, '-'.ord, '*'.ord, '/'.ord, '@'.ord then true
        else                                                                          false
        end
      end
    end

    protected def self.valid_value?(value : String) : Bool
      return false unless 1 <= value.bytesize <= 256
      return false if value.byte_at(value.bytesize - 1) == 0x20

      value.to_slice.all? { |byte| 0x20 <= byte <= 0x7e && byte != ','.ord && byte != '='.ord }
    end
  end
end
