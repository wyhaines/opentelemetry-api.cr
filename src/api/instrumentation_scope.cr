module OpenTelemetry
  # Identifies the library or component producing telemetry.
  # Concurrency: immutable and safe to share.
  struct InstrumentationScope
    getter name : String
    getter version : String?
    getter schema_url : String?
    getter attributes : Attributes

    def initialize(@name : String, @version : String? = nil, @schema_url : String? = nil, attributes = nil)
      @attributes = Attributes.from(attributes)
    end

    def_equals_and_hash @name, @version, @schema_url, @attributes
  end
end
