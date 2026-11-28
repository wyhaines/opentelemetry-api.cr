module OpenTelemetry::Trace
  # The outcome of a span. Only Error carries a description.
  # Concurrency: immutable and safe to share.
  struct Status
    # The outcome code of a span.
    # Concurrency: immutable.
    enum Code
      Unset
      Ok
      Error
    end

    UNSET = new(Code::Unset)
    OK    = new(Code::Ok)

    getter code : Code
    getter description : String

    def initialize(@code : Code, description : String = "")
      @description = @code.error? ? description : ""
    end

    def self.error(description : String = "") : Status
      new(Code::Error, description)
    end

    def_equals_and_hash @code, @description
  end
end
