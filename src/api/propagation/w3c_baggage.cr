require "uri"

module OpenTelemetry::Propagation
  # Propagates Baggage through the W3C baggage header.
  # Extraction processes the first 64 list members and up to 8192 wire bytes.
  # Concurrency: stateless and safe for concurrent use.
  class W3CBaggage < TextMapPropagator
    BAGGAGE     = "baggage"
    MAX_MEMBERS =   64
    MAX_BYTES   = 8192

    private TOKEN_PUNCTUATION = "!#$%&'*+-.^_`|~"

    def inject(carrier, context : Context = Context.current, setter = DEFAULT_SETTER) : Nil
      members = 0
      invalid_name = false
      header = String.build do |io|
        remaining = MAX_BYTES
        Baggage.from(context).each do |name, entry|
          unless token?(name)
            invalid_name = true
            next
          end
          next if members == MAX_MEMBERS

          separator_bytes = members.zero? ? 0 : 1
          member = serialize_member(name, entry, remaining - separator_bytes)
          next unless member

          io << ',' unless members.zero?
          io << member
          remaining -= separator_bytes + member.bytesize
          members += 1
        end
      end
      if invalid_name
        OpenTelemetry.handle_error(message: "Skipped baggage names that are not HTTP tokens", severity: :warn)
      end
      setter.set(carrier, BAGGAGE, header) unless header.empty?
    rescue ex
      OpenTelemetry.handle_error(ex, "Could not inject W3C baggage")
    end

    def extract(carrier, context : Context = Context.current, getter = DEFAULT_GETTER) : Context
      headers = if getter.responds_to?(:get_all)
                  getter.get_all(carrier, BAGGAGE)
                elsif header = getter.get(carrier, BAGGAGE)
                  {header}
                else
                  return context
                end
      entries = nil
      invalid_member = false
      truncated = each_member(headers) do |member|
        if parsed = parse_member(member)
          name, value, metadata = parsed
          entries ||= Baggage.from(context).to_h { |key, entry| {key, entry} }
          entries[name] = Baggage::Entry.new(value, metadata)
        else
          invalid_member = true
        end
      end
      if invalid_member || truncated
        OpenTelemetry.handle_error(message: "Skipped invalid or over-limit W3C baggage members", severity: :debug)
      end
      entries ? Baggage.with(Baggage.new(entries), context) : context
    rescue ex
      OpenTelemetry.handle_error(ex, "Could not extract W3C baggage")
      context
    end

    def fields : Array(String)
      [BAGGAGE]
    end

    # Yields whole members in wire order and returns whether the header was truncated.
    private def each_member(headers, & : String ->) : Bool
      remaining = MAX_BYTES
      members = 0
      headers.each do |header|
        return true if remaining < 0

        # Inspect the boundary byte to recognize a member that fits exactly.
        bytes = header.to_slice[0, Math.min(header.bytesize, remaining + 1)]
        offset = 0
        loop do
          return true if members == MAX_MEMBERS
          delimiter = bytes.index(','.ord.to_u8, offset)
          return true if !delimiter && header.bytesize > remaining

          yield header.byte_slice(offset, (delimiter || header.bytesize) - offset)
          members += 1
          break unless delimiter
          offset = delimiter + 1
        end
        remaining -= header.bytesize + 1 # Count the comma between field values.
      end
      false
    end

    private def parse_member(member : String) : {String, String, String?}?
      pair, semicolon, properties = member.strip(" \t").partition(';')
      name, equals, value = pair.partition('=')
      name = name.strip(" \t")
      value = value.strip(" \t")
      return if equals.empty? || !token?(name) || !encoded_value?(value)

      metadata = nil
      unless semicolon.empty?
        return unless valid_properties?(properties)
        metadata = properties
      end

      {name, URI.decode(value).scrub, metadata}
    end

    private def serialize_member(name : String, entry : Baggage::Entry, budget : Int32) : String?
      return if name.bytesize.to_i64 + 1 + entry.value.bytesize > budget

      metadata = entry.metadata
      member = String.build do |io|
        io << name << '='
        URI.encode(entry.value, io) { |byte| baggage_octet?(byte) && byte != '%'.ord }
        io << ';' << metadata if metadata && valid_properties?(metadata)
      end
      member if member.bytesize <= budget
    end

    private def valid_properties?(properties : String) : Bool
      properties.split(';') do |property|
        name, _, value = property.partition('=')
        return false unless token?(name.strip(" \t")) && encoded_value?(value.strip(" \t"))
      end
      true
    end

    private def token?(value : String) : Bool
      !value.empty? && value.to_slice.all? do |byte|
        char = byte.unsafe_chr
        char.ascii_alphanumeric? || TOKEN_PUNCTUATION.includes?(char)
      end
    end

    private def encoded_value?(value : String) : Bool
      bytes = value.to_slice
      index = 0
      while index < bytes.size
        byte = bytes[index]
        if byte == '%'.ord
          return false if index + 2 >= bytes.size
          return false unless bytes[index + 1].unsafe_chr.hex? && bytes[index + 2].unsafe_chr.hex?
          index += 3
        else
          return false unless baggage_octet?(byte)
          index += 1
        end
      end
      true
    end

    private def baggage_octet?(byte : UInt8) : Bool
      case byte
      when 0x21, 0x23..0x2b, 0x2d..0x3a, 0x3c..0x5b, 0x5d..0x7e then true
      else                                                           false
      end
    end
  end
end
