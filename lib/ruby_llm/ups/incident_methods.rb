# frozen_string_literal: true

module RubyLLM
  module Ups
    module IncidentMethods
      def create_incident(title:, impact:, status: :investigating, **attrs)
        meta = _ups_monitor.build_metadata
        meta[:component_id] ||= _ups_monitor.component_id
        _ups_monitor.client.create_incident(title: title, impact: impact, status: status,
                                            agent_metadata: meta, **attrs)
      end

      def update_incident(id, **attrs)
        caller_meta = attrs.delete(:agent_metadata) || {}
        meta = _ups_monitor.build_metadata.merge(caller_meta)
        _ups_monitor.client.update_incident(id, agent_metadata: meta, **attrs)
      end

      def resolve_incident(id)
        update_incident(id, status: :resolved)
      end
    end
  end
end
