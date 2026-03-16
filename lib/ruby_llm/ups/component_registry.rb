# frozen_string_literal: true

module RubyLLM
  module Ups
    class ComponentRegistry
      def initialize(client)
        @client = client
        @cache = {}
        @mutex = Mutex.new
      end

      def find_or_create(name)
        @mutex.synchronize { return @cache[name] if @cache[name] }

        component = find_by_name(name) || create_component(name)

        @mutex.synchronize { @cache[name] = component }
        component
      end

      def clear_cache
        @mutex.synchronize { @cache.clear }
      end

      private

      def find_by_name(name)
        response = @client.list_components
        components = response["components"] || response
        components = [components] if components.is_a?(Hash)

        components.find { |c| c["name"] == name }
      end

      def create_component(name)
        response = @client.create_component(name: name, component_type: "agent")
        response["component"] || response
      end
    end
  end
end
