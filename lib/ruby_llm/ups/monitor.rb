# frozen_string_literal: true

module RubyLLM
  module Ups
    class Monitor
      attr_reader :component_id, :client

      def initialize(target, component_id:, client:, async_reporter: nil)
        @chat = extract_chat(target)
        @component_id = component_id
        @client = client
        @async_reporter = async_reporter
        @request_start = nil
        install_callbacks
        install_incident_methods(target)
      end

      def mark_start
        @request_start = Process.clock_gettime(Process::CLOCK_MONOTONIC)
      end

      def report(_message)
        if @async_reporter
          @async_reporter.enqueue(@component_id, status: :operational, agent_metadata: build_metadata)
        else
          @client.update_component(@component_id, status: :operational, agent_metadata: build_metadata)
        end
      rescue => e
        handle_error(e)
      end

      def build_metadata
        metadata = {
          model: @chat.model.id,
          provider: @chat.model.provider.to_s,
          tool_count: @chat.tools.size
        }

        if @request_start
          elapsed = Process.clock_gettime(Process::CLOCK_MONOTONIC) - @request_start
          metadata[:last_response_time_ms] = (elapsed * 1000).round
        end

        metadata
      end

      private

      def extract_chat(target)
        target.respond_to?(:chat) ? target.chat : target
      end

      def install_callbacks
        monitor = self

        @chat.on_new_message do
          monitor.mark_start
        end

        @chat.on_end_message do |msg|
          monitor.report(msg) if msg.role == :assistant
        end
      end

      def install_incident_methods(target)
        target.instance_variable_set(:@_ups_monitor, self)
        target.define_singleton_method(:_ups_monitor) { @_ups_monitor } unless target.respond_to?(:_ups_monitor)
        target.extend(IncidentMethods)
      end

      def handle_error(error)
        Ups.config.on_error.call(error)
      end
    end
  end
end
