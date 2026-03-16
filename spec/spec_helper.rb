# frozen_string_literal: true

require "webmock/rspec"
require "ruby_llm-ups"

WebMock.disable_net_connect!

RSpec.configure do |config|
  config.expect_with :rspec do |expectations|
    expectations.include_chain_clauses_in_custom_matcher_descriptions = true
  end

  config.mock_with :rspec do |mocks|
    mocks.verify_partial_doubles = true
  end

  config.filter_run_when_matching :focus
  config.order = :random

  config.before do
    RubyLLM::Ups.reset!
    RubyLLM::Ups.configure do |c|
      c.api_key = "ups_test_abc123"
      c.status_page_id = "test-page"
      c.component_id = "test-component"
      c.async = false
    end
  end
end
