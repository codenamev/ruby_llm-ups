# frozen_string_literal: true

module RubyLLM
  module Ups
    class Railtie < Rails::Railtie
      initializer "ruby_llm_ups.configure" do
        config = RubyLLM::Ups.config
        creds = Rails.application.credentials.dig(:ups) || {}

        config.api_key ||= creds[:api_key]
        config.status_page_id ||= creds[:status_page_id]
        config.component_id ||= creds[:component_id]
      end
    end
  end
end
