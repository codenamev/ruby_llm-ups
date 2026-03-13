# frozen_string_literal: true

module RubyLLM
  module Ups
    class AsyncReporter
      CLOSED = :closed
      OPEN = :open
      HALF_OPEN = :half_open

      def initialize(client, config)
        @client = client
        @config = config
        @buffer = {}
        @mutex = Mutex.new
        @signal = Queue.new
        @thread = nil
        @shutdown = false
        @at_exit_registered = false

        # Circuit breaker state
        @cb_state = CLOSED
        @consecutive_failures = 0
        @opened_at = nil
      end

      def enqueue(component_id, status:, agent_metadata:)
        @mutex.synchronize do
          @buffer[component_id] = { status: status, agent_metadata: agent_metadata }
        end
        ensure_running
        @signal.push(:enqueue) rescue nil # wake the worker
      end

      def shutdown(timeout: 2)
        @mutex.synchronize { @shutdown = true }
        @signal.push(:shutdown) rescue nil
        @thread&.join(timeout)
      end

      def running?
        @thread&.alive? == true
      end

      def flush_now
        entries = drain_buffer
        flush_entries(entries) unless entries.empty?
      end

      private

      def ensure_running
        return if @thread&.alive?

        @mutex.synchronize do
          return if @thread&.alive?
          @shutdown = false

          @thread = Thread.new { worker_loop }
          @thread.abort_on_exception = false

          unless @at_exit_registered
            at_exit { shutdown }
            @at_exit_registered = true
          end
        end
      end

      def worker_loop
        loop do
          # Wait for signal or flush interval timeout
          wait_for_signal

          break if @mutex.synchronize { @shutdown }

          entries = drain_buffer
          flush_entries(entries) unless entries.empty?
        end

        # Final drain on shutdown
        entries = drain_buffer
        flush_entries(entries) unless entries.empty?
      end

      def wait_for_signal
        deadline = Time.now + @config.flush_interval
        loop do
          remaining = deadline - Time.now
          break if remaining <= 0

          begin
            # Non-blocking pop with short sleep fallback
            @signal.pop(true)
            break
          rescue ThreadError
            sleep(0.1)
          end
        end
      end

      def drain_buffer
        @mutex.synchronize do
          entries = @buffer.dup
          @buffer.clear
          entries
        end
      end

      def flush_entries(entries)
        return if circuit_open?

        entries.each do |component_id, payload|
          begin
            @client.update_component(component_id, status: payload[:status],
                                                   agent_metadata: payload[:agent_metadata])
            record_success
          rescue => e
            record_failure
            break if circuit_open?
            @config.on_error&.call(e)
          end
        end
      end

      def circuit_open?
        case @cb_state
        when CLOSED
          false
        when OPEN
          if Time.now - @opened_at >= @config.circuit_breaker_timeout
            @cb_state = HALF_OPEN
            false
          else
            true
          end
        when HALF_OPEN
          false
        end
      end

      def record_success
        @consecutive_failures = 0
        @cb_state = CLOSED
      end

      def record_failure
        @consecutive_failures += 1
        if @consecutive_failures >= @config.circuit_breaker_threshold
          @cb_state = OPEN
          @opened_at = Time.now
        end
      end
    end
  end
end
