# frozen_string_literal: true

require "faraday"
require "json"

module RubyLLM
  module Ups
    class Client
      def initialize(config)
        @config = config
        @config.validate!
      end

      def update_component(component_id, status:, agent_metadata: {})
        patch("components/#{component_id}", component: {
          status: status,
          agent_metadata: agent_metadata
        })
      end

      def create_component(name:, component_type: "agent", **attrs)
        post("components", component: { name: name, component_type: component_type, **attrs })
      end

      def list_components
        get("components")
      end

      def create_incident(title:, impact:, status: :investigating, **attrs)
        post("incidents", incident: {
          title: title,
          impact: impact,
          status: status,
          **attrs
        })
      end

      def update_incident(id, **attrs)
        patch("incidents/#{id}", incident: attrs)
      end

      def resolve_incident(id)
        update_incident(id, status: :resolved)
      end

      private

      def get(path)
        handle_response(connection.get(api_path(path)))
      end

      def post(path, body)
        handle_response(connection.post(api_path(path)) do |req|
          req.body = JSON.generate(body)
        end)
      end

      def patch(path, body)
        handle_response(connection.patch(api_path(path)) do |req|
          req.body = JSON.generate(body)
        end)
      end

      def api_path(path)
        "/api/v1/status_pages/#{@config.status_page_id}/#{path}"
      end

      def connection
        @connection ||= Faraday.new(url: @config.base_url) do |f|
          f.headers["Authorization"] = "Bearer #{@config.api_key}"
          f.headers["Content-Type"] = "application/json"
          f.headers["Accept"] = "application/json"
          f.headers["User-Agent"] = "ruby_llm-ups/#{VERSION}"
          f.options.timeout = @config.request_timeout
          f.adapter Faraday.default_adapter
        end
      end

      def handle_response(response)
        body = parse_body(response.body)

        case response.status
        when 200..299
          body
        when 401
          raise AuthenticationError.new("Invalid API token", status: response.status, body: body)
        when 404
          raise NotFoundError.new("Resource not found", status: response.status, body: body)
        when 429
          raise RateLimitError.new("Rate limit exceeded", status: response.status, body: body)
        else
          raise ApiError.new("API error", status: response.status, body: body)
        end
      end

      def parse_body(body)
        return {} if body.nil? || body.empty?

        JSON.parse(body)
      rescue JSON::ParserError
        { "raw" => body }
      end
    end
  end
end
