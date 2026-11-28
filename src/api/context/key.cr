require "./abstract_key"
require "csuuid"

module OpenTelemetry
  module API
    struct Context < AbstractContext
      struct Key < OpenTelemetry::API::AbstractContext::AbstractKey
        include Comparable(Key)

        getter name : String
        getter id : CSUUID
        getter context : Context

        def initialize(@name = CSUUID.unique.to_s, context = Context.current, @id = CSUUID.unique)
          @context = context || Context.new
        end

        def value
        end

        def get(context = Context.current)
        end

        def <=>(other)
          id <=> other.id
        end

        # CSUUID also stores cached timestamps, which don't participate in comparison.
        def_hash id.bytes
      end
    end
  end
end
