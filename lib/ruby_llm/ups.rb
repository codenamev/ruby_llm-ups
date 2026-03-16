# frozen_string_literal: true

require_relative "ups/version"
require_relative "ups/errors"
require_relative "ups/configuration"
require_relative "ups/client"
require_relative "ups/async_reporter"
require_relative "ups/incident_methods"
require_relative "ups/monitor"
require_relative "ups/component_registry"
require_relative "ups/monitored"

module RubyLLM
  module Ups
    class << self
      def configure
        yield config
        @client = nil # reset client on reconfigure
        @async_reporter = nil
        @component_registry = nil
      end

      def config
        @config ||= Configuration.new
      end

      def client
        @client ||= Client.new(config)
      end

      def component_registry
        @component_registry ||= ComponentRegistry.new(client)
      end

      def monitor(chat_or_agent, component_id: nil)
        cid = resolve_component_id!(component_id)
        Monitor.new(chat_or_agent, component_id: cid, client: client,
                                   async_reporter: config.async ? async_reporter : nil)
        chat_or_agent
      end

      def report_status(status, component_id: nil, agent_metadata: {})
        cid = resolve_component_id!(component_id)
        client.update_component(cid, status: status, agent_metadata: agent_metadata)
      end

      def create_incident(title:, impact:, status: :investigating, **attrs)
        client.create_incident(title: title, impact: impact, status: status, **attrs)
      end

      def update_incident(id, **attrs)
        client.update_incident(id, **attrs)
      end

      def resolve_incident(id)
        client.resolve_incident(id)
      end

      def reset!
        @async_reporter&.shutdown
        @config = nil
        @client = nil
        @async_reporter = nil
        @component_registry = nil
      end

      private

      def async_reporter
        @async_reporter ||= AsyncReporter.new(client, config)
      end

      def resolve_component_id!(component_id = nil)
        cid = component_id || config.component_id
        raise ConfigurationError, "component_id is required" if cid.nil? || cid.to_s.empty?

        cid
      end
    end
  end
end

require_relative "ups/railtie" if defined?(Rails::Railtie)
