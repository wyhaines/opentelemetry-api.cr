require "log"

module OpenTelemetry
  # Receives suppressed API and SDK errors and warnings.
  # Concurrency: implementations must be safe to call from any fiber and thread.
  abstract class ErrorHandler
    # Handles one diagnostic. OpenTelemetry discards any exception this hook raises.
    abstract def handle(exception : Exception?, message : String?, severity : ::Log::Severity) : Nil
  end

  # Reports diagnostics through Crystal's logger at or above the supplied level.
  # Concurrency: safe for concurrent use with a concurrency-safe log backend.
  class LogErrorHandler < ErrorHandler
    def initialize(@log : ::Log = ::Log.for("opentelemetry"), @level : ::Log::Severity = :info)
    end

    def handle(exception : Exception?, message : String?, severity : ::Log::Severity) : Nil
      return if severity < @level

      case severity
      when .trace?  then @log.trace(exception: exception) { message }
      when .debug?  then @log.debug(exception: exception) { message }
      when .info?   then @log.info(exception: exception) { message }
      when .notice? then @log.notice(exception: exception) { message }
      when .warn?   then @log.warn(exception: exception) { message }
      when .error?  then @log.error(exception: exception) { message }
      when .fatal?  then @log.fatal(exception: exception) { message }
      end
    end
  end

  # Adapts a proc to the error handler interface.
  # Concurrency: the proc must be safe to call from any fiber and thread.
  class ProcErrorHandler < ErrorHandler
    def initialize(&@proc : Exception?, String?, ::Log::Severity -> Nil)
    end

    def handle(exception : Exception?, message : String?, severity : ::Log::Severity) : Nil
      @proc.call(exception, message, severity)
    end
  end

  private ERROR_HANDLER = Atomic(ErrorHandler).new(LogErrorHandler.new)

  # Returns the installed error handler.
  def self.error_handler : ErrorHandler
    ERROR_HANDLER.get
  end

  # Installs a process-wide error handler.
  def self.error_handler=(handler : ErrorHandler) : ErrorHandler
    ERROR_HANDLER.set(handler)
    handler
  end

  # Reports a diagnostic and swallows exceptions from the installed handler. Drops
  # nested diagnostics on the same fiber while the handler runs.
  def self.handle_error(exception : Exception? = nil, message : String? = nil,
                        severity : ::Log::Severity = :error) : Nil
    fiber = Fiber.current
    return if fiber.otel_handling_error

    fiber.otel_handling_error = true
    begin
      error_handler.handle(exception, message, severity)
    rescue
      nil
    ensure
      fiber.otel_handling_error = false
    end
  end
end
