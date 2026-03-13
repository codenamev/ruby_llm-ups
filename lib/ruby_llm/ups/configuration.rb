# frozen_string_literal: true

module RubyLLM
  module Ups
    class Configuration
      attr_accessor :api_key, :base_url, :status_page_id, :component_id,
                    :request_timeout, :on_error,
                    :async, :flush_interval,
                    :circuit_breaker_threshold, :circuit_breaker_timeout

      def initialize
        @base_url = "https://ups.dev"
        @request_timeout = 30
        @on_error = ->(e) { $stderr.puts("[ruby_llm-ups] #{e.message}") }
        @async = true
        @flush_interval = 5
        @circuit_breaker_threshold = 5
        @circuit_breaker_timeout = 60
      end

      def validate!
        raise ConfigurationError, "api_key is required" if api_key.nil? || api_key.empty?
        raise ConfigurationError, "status_page_id is required" if status_page_id.nil? || status_page_id.empty?
      end
    end
  end
end
