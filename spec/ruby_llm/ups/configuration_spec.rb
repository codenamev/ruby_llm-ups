# frozen_string_literal: true

RSpec.describe RubyLLM::Ups::Configuration do
  subject(:config) { described_class.new }

  it "has sensible defaults" do
    expect(config.base_url).to eq("https://ups.dev")
    expect(config.request_timeout).to eq(30)
    expect(config.on_error).to respond_to(:call)
  end

  describe "#validate!" do
    it "raises when api_key is missing" do
      config.status_page_id = "page-1"
      expect { config.validate! }.to raise_error(RubyLLM::Ups::ConfigurationError, /api_key/)
    end

    it "raises when status_page_id is missing" do
      config.api_key = "ups_test_key"
      expect { config.validate! }.to raise_error(RubyLLM::Ups::ConfigurationError, /status_page_id/)
    end

    it "passes when both are present" do
      config.api_key = "ups_test_key"
      config.status_page_id = "page-1"
      expect { config.validate! }.not_to raise_error
    end
  end

  describe "module-level configure" do
    it "yields configuration" do
      RubyLLM::Ups.configure do |c|
        c.api_key = "my_key"
        c.status_page_id = "my_page"
      end

      expect(RubyLLM::Ups.config.api_key).to eq("my_key")
      expect(RubyLLM::Ups.config.status_page_id).to eq("my_page")
    end
  end
end
