# frozen_string_literal: true

module RubyLLM
  module Ups
    class Error < StandardError; end
    class ConfigurationError < Error; end

    class ApiError < Error
      attr_reader :status, :body

      def initialize(message = nil, status: nil, body: nil)
        @status = status
        @body = body
        super(message || "API error (#{status})")
      end
    end

    class AuthenticationError < ApiError; end
    class NotFoundError < ApiError; end
    class RateLimitError < ApiError; end
  end
end
