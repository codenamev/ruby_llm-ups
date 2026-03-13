# frozen_string_literal: true

RSpec.describe RubyLLM::Ups::Monitor do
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
  let(:api_base) { "https://ups.dev/api/v1/status_pages/test-page" }
  let(:model) { double("Model", id: "claude-sonnet-4-20250514", provider: "anthropic") }
  let(:chat) { fake_chat_class.new(model: model) }

  before do
    stub_request(:patch, "#{api_base}/components/test-component")
      .to_return(status: 200, body: { component: { status: "operational" } }.to_json)
  end

  it "installs callbacks on a Chat object" do
    RubyLLM::Ups::Monitor.new(chat, component_id: "test-component", client: RubyLLM::Ups.client)

    expect { chat.trigger_new_message }.not_to raise_error
  end

  it "reports status on assistant message" do
    stub = stub_request(:patch, "#{api_base}/components/test-component")
      .with(body: hash_including("component" => hash_including("status" => "operational")))
      .to_return(status: 200, body: { component: {} }.to_json)

    RubyLLM::Ups::Monitor.new(chat, component_id: "test-component", client: RubyLLM::Ups.client)

    chat.trigger_new_message
    chat.trigger_end_message(double("Message", role: :assistant))

    expect(stub).to have_been_requested
  end

  it "skips reporting for tool messages" do
    stub = stub_request(:patch, "#{api_base}/components/test-component")
      .to_return(status: 200, body: { component: {} }.to_json)

    RubyLLM::Ups::Monitor.new(chat, component_id: "test-component", client: RubyLLM::Ups.client)

    chat.trigger_new_message
    chat.trigger_end_message(double("Message", role: :tool))

    expect(stub).not_to have_been_requested
  end

  it "monitors until user replaces callbacks" do
    stub = stub_request(:patch, "#{api_base}/components/test-component")
      .with(body: hash_including("component" => hash_including("status" => "operational")))
      .to_return(status: 200, body: { component: {} }.to_json)

    RubyLLM::Ups::Monitor.new(chat, component_id: "test-component", client: RubyLLM::Ups.client)

    # Monitor is active
    chat.trigger_new_message
    chat.trigger_end_message(double("Message", role: :assistant))
    expect(stub).to have_been_requested

    # User replaces both callbacks
    WebMock.reset!
    new_stub = stub_request(:patch, "#{api_base}/components/test-component")
      .to_return(status: 200, body: { component: {} }.to_json)

    user_called = false
    chat.on_new_message { user_called = true }
    chat.on_end_message { |_msg| } # user takes over end_message too

    chat.trigger_new_message
    chat.trigger_end_message(double("Message", role: :assistant))

    expect(user_called).to be true
    expect(new_stub).not_to have_been_requested
  end

  it "swallows API errors without raising" do
    stub_request(:patch, "#{api_base}/components/test-component")
      .to_return(status: 500, body: "boom")

    RubyLLM::Ups::Monitor.new(chat, component_id: "test-component", client: RubyLLM::Ups.client)

    chat.trigger_new_message

    expect { chat.trigger_end_message(double("Message", role: :assistant)) }.not_to raise_error
  end

  it "routes errors to on_error callback when configured" do
    captured_error = nil
    RubyLLM::Ups.config.on_error = ->(e) { captured_error = e }

    stub_request(:patch, "#{api_base}/components/test-component")
      .to_return(status: 500, body: "boom")

    RubyLLM::Ups::Monitor.new(chat, component_id: "test-component", client: RubyLLM::Ups.client)

    chat.trigger_new_message
    chat.trigger_end_message(double("Message", role: :assistant))

    expect(captured_error).to be_a(RubyLLM::Ups::ApiError)
  end

  it "includes response time in metadata" do
    request_body = nil
    stub_request(:patch, "#{api_base}/components/test-component")
      .with { |req| request_body = JSON.parse(req.body); true }
      .to_return(status: 200, body: { component: {} }.to_json)

    RubyLLM::Ups::Monitor.new(chat, component_id: "test-component", client: RubyLLM::Ups.client)

    chat.trigger_new_message
    chat.trigger_end_message(double("Message", role: :assistant))

    metadata = request_body.dig("component", "agent_metadata")
    expect(metadata["model"]).to eq("claude-sonnet-4-20250514")
    expect(metadata["provider"]).to eq("anthropic")
    expect(metadata["last_response_time_ms"]).to be_a(Integer)
    expect(metadata["tool_count"]).to eq(0)
  end

  describe "with async_reporter" do
    let(:async_reporter) { instance_double(RubyLLM::Ups::AsyncReporter) }

    it "enqueues instead of calling client directly" do
      allow(async_reporter).to receive(:enqueue)

      RubyLLM::Ups::Monitor.new(chat, component_id: "test-component",
                                       client: RubyLLM::Ups.client,
                                       async_reporter: async_reporter)

      chat.trigger_new_message
      chat.trigger_end_message(double("Message", role: :assistant))

      expect(async_reporter).to have_received(:enqueue)
        .with("test-component", status: :operational, agent_metadata: hash_including(:model, :provider))
    end
  end

  it "extends the target with incident methods" do
    RubyLLM::Ups::Monitor.new(chat, component_id: "test-component", client: RubyLLM::Ups.client)

    expect(chat).to respond_to(:create_incident)
    expect(chat).to respond_to(:update_incident)
    expect(chat).to respond_to(:resolve_incident)
  end

  it "exposes component_id and client" do
    monitor = RubyLLM::Ups::Monitor.new(chat, component_id: "test-component", client: RubyLLM::Ups.client)

    expect(monitor.component_id).to eq("test-component")
    expect(monitor.client).to eq(RubyLLM::Ups.client)
  end

  describe "with Agent-like objects" do
    let(:agent) do
      inner_chat = chat
      fake = Object.new
      fake.define_singleton_method(:chat) { inner_chat }
      fake
    end

    it "extracts the inner chat from an Agent" do
      stub = stub_request(:patch, "#{api_base}/components/test-component")
        .to_return(status: 200, body: { component: {} }.to_json)

      RubyLLM::Ups::Monitor.new(agent, component_id: "test-component", client: RubyLLM::Ups.client)

      chat.trigger_new_message
      chat.trigger_end_message(double("Message", role: :assistant))

      expect(stub).to have_been_requested
    end
  end
end
