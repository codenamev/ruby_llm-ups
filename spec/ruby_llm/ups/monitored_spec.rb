# frozen_string_literal: true

RSpec.describe RubyLLM::Ups::Monitored do
  let(:api_base) { "https://ups.dev/api/v1/status_pages/test-page" }

  let(:fake_chat_class) do
    Class.new do
      attr_reader :model, :tools

      def initialize(model:, tools: {})
        @model = model
        @tools = tools
        @on = { new_message: nil, end_message: nil }
      end

      def on_new_message(&block)
        @on[:new_message] = block
        self
      end

      def on_end_message(&block)
        @on[:end_message] = block
        self
      end

      def trigger_new_message
        @on[:new_message]&.call
      end

      def trigger_end_message(msg)
        @on[:end_message]&.call(msg)
      end
    end
  end

  let(:model) { double("Model", id: "claude-sonnet-4-20250514", provider: "anthropic") }

  # Build an agent-like class that includes Monitored
  def build_monitored_class(class_name: "TestAgent", custom_name: nil, &block)
    chat_class = fake_chat_class
    m = model

    klass = Class.new do
      include RubyLLM::Ups::Monitored

      define_method(:chat) do
        @_chat ||= chat_class.new(model: m)
      end

      # Minimal Agent-like interface
      define_method(:initialize) do
        # no-op base; Monitored::Initializer prepends and calls super + _ups_auto_monitor
      end
    end

    # Give the class a name for derive_name
    stub_const(class_name, klass)

    klass.ups_component(custom_name) if custom_name
    block&.call(klass)

    klass
  end

  before do
    # Stub the component lookup and creation APIs
    stub_request(:get, "#{api_base}/components")
      .to_return(status: 200, body: { components: [] }.to_json)

    stub_request(:post, "#{api_base}/components")
      .to_return(status: 201, body: {
        component: { "id" => "auto-comp-1", "name" => "Test Agent" }
      }.to_json)

    stub_request(:patch, "#{api_base}/components/auto-comp-1")
      .to_return(status: 200, body: { component: { status: "operational" } }.to_json)
  end

  describe "name derivation" do
    it "derives 'Reflections Agent' from ReflectionsAgent" do
      klass = build_monitored_class(class_name: "ReflectionsAgent")
      agent = klass.new

      # The name should have been used in the API call
      expect(WebMock).to have_requested(:post, "#{api_base}/components")
        .with(body: hash_including("component" => hash_including("name" => "Reflections Agent")))
    end

    it "derives 'My Agent' from MyAgent" do
      klass = build_monitored_class(class_name: "MyAgent")
      agent = klass.new

      expect(WebMock).to have_requested(:post, "#{api_base}/components")
        .with(body: hash_including("component" => hash_including("name" => "My Agent")))
    end

    it "derives 'Data Processor Agent' from DataProcessor" do
      klass = build_monitored_class(class_name: "DataProcessor")
      agent = klass.new

      expect(WebMock).to have_requested(:post, "#{api_base}/components")
        .with(body: hash_including("component" => hash_including("name" => "Data Processor Agent")))
    end
  end

  describe "custom name via ups_component" do
    it "uses the custom name instead of deriving one" do
      klass = build_monitored_class(class_name: "MyAgent", custom_name: "Custom Monitor")
      agent = klass.new

      expect(WebMock).to have_requested(:post, "#{api_base}/components")
        .with(body: hash_including("component" => hash_including("name" => "Custom Monitor")))
    end
  end

  describe "inherited names" do
    it "inherits the parent's custom name" do
      parent = build_monitored_class(class_name: "ParentAgent", custom_name: "Parent Name")
      child = Class.new(parent)
      stub_const("ChildAgent", child)

      agent = child.new

      expect(WebMock).to have_requested(:post, "#{api_base}/components")
        .with(body: hash_including("component" => hash_including("name" => "Parent Name")))
    end

    it "allows child to override the name" do
      parent = build_monitored_class(class_name: "ParentAgent", custom_name: "Parent Name")
      child = Class.new(parent)
      child.ups_component("Child Override")
      stub_const("OverrideChild", child)

      agent = child.new

      expect(WebMock).to have_requested(:post, "#{api_base}/components")
        .with(body: hash_including("component" => hash_including("name" => "Child Override")))
    end
  end

  describe "auto-monitoring" do
    it "installs monitoring callbacks on the chat" do
      klass = build_monitored_class(class_name: "TestAgent")
      agent = klass.new

      report_stub = stub_request(:patch, "#{api_base}/components/auto-comp-1")
        .with(body: hash_including("component" => hash_including("status" => "operational")))
        .to_return(status: 200, body: { component: {} }.to_json)

      agent.chat.trigger_new_message
      agent.chat.trigger_end_message(double("Message", role: :assistant))

      expect(report_stub).to have_been_requested
    end
  end

  describe "skips when unconfigured" do
    it "does not call API when api_key is nil" do
      RubyLLM::Ups.reset!
      RubyLLM::Ups.configure do |c|
        c.api_key = nil
        c.status_page_id = "test-page"
      end

      klass = build_monitored_class(class_name: "UnconfiguredAgent")

      expect { klass.new }.not_to raise_error
      expect(WebMock).not_to have_requested(:get, "#{api_base}/components")
    end
  end

  describe "error handling" do
    it "does not break agent init when API fails" do
      stub_request(:get, "#{api_base}/components")
        .to_return(status: 500, body: "Internal Server Error")

      captured_error = nil
      RubyLLM::Ups.config.on_error = ->(e) { captured_error = e }

      klass = build_monitored_class(class_name: "FailingAgent")

      expect { klass.new }.not_to raise_error
      expect(captured_error).to be_a(RubyLLM::Ups::ApiError)
    end
  end
end
