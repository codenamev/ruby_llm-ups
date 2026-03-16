# frozen_string_literal: true

module RubyLLM
  module Ups
    module Monitored
      def self.included(base)
        base.extend(ClassMethods)
        base.prepend(Initializer)
      end

      module ClassMethods
        def ups_component(name = nil)
          if name
            @_ups_component_name = name
          else
            @_ups_component_name
          end
        end

        def inherited(subclass)
          super
          subclass.instance_variable_set(:@_ups_component_name, @_ups_component_name)
        end
      end

      module Initializer
        def initialize(*, **kwargs, &block)
          super
          _ups_auto_monitor
        end

        private

        def _ups_auto_monitor
          return unless _ups_configured?

          name = self.class.ups_component || _ups_derive_name
          component = RubyLLM::Ups.component_registry.find_or_create(name)
          component_id = component["id"]

          RubyLLM::Ups.monitor(self, component_id: component_id)
        rescue => e
          RubyLLM::Ups.config.on_error&.call(e)
        end

        def _ups_configured?
          config = RubyLLM::Ups.config
          config.api_key && !config.api_key.to_s.empty? &&
            config.status_page_id && !config.status_page_id.to_s.empty?
        end

        def _ups_derive_name
          class_name = self.class.name&.split("::")&.last || self.class.to_s
          # Insert space before capitals: "ResearchAgent" -> "Research Agent"
          name = class_name.gsub(/([a-z])([A-Z])/, '\1 \2')
          # Append "Agent" if not already present
          name += " Agent" unless name =~ /Agent\s*$/i
          name
        end
      end
    end
  end
end
