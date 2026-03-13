# frozen_string_literal: true

RSpec.describe RubyLLM::Ups::IncidentMethods do
  let(:api_base) { "https://ups.dev/api/v1/status_pages/test-page" }
  let(:model) { double("Model", id: "claude-sonnet-4-20250514", provider: "anthropic") }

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
    end
  end

  let(:chat) { fake_chat_class.new(model: model) }

  before do
    RubyLLM::Ups.config.async = false

    stub_request(:patch, "#{api_base}/components/test-component")
      .to_return(status: 200, body: { component: {} }.to_json)
  end

  it "adds incident methods to a monitored Chat" do
    RubyLLM::Ups.monitor(chat, component_id: "test-component")

    expect(chat).to respond_to(:create_incident)
    expect(chat).to respond_to(:update_incident)
    expect(chat).to respond_to(:resolve_incident)
  end

  it "does not add incident methods to unmonitored objects" do
    other_chat = fake_chat_class.new(model: model)

    expect(other_chat).not_to respond_to(:create_incident)
    expect(other_chat).not_to respond_to(:update_incident)
    expect(other_chat).not_to respond_to(:resolve_incident)
  end

  it "creates an incident with auto-inferred metadata" do
    stub = stub_request(:post, "#{api_base}/incidents")
      .with(body: hash_including(
        "incident" => hash_including(
          "title" => "LLM down",
          "impact" => "major",
          "status" => "investigating",
          "agent_metadata" => hash_including(
            "model" => "claude-sonnet-4-20250514",
            "provider" => "anthropic",
            "component_id" => "test-component"
          )
        )
      ))
      .to_return(status: 201, body: { incident: { id: "inc-1" } }.to_json)

    RubyLLM::Ups.monitor(chat, component_id: "test-component")

    chat.create_incident(title: "LLM down", impact: :major)

    expect(stub).to have_been_requested
  end

  it "updates an incident with merged metadata" do
    stub = stub_request(:patch, "#{api_base}/incidents/inc-1")
      .with(body: hash_including(
        "incident" => hash_including(
          "status" => "identified",
          "agent_metadata" => hash_including(
            "model" => "claude-sonnet-4-20250514"
          )
        )
      ))
      .to_return(status: 200, body: { incident: {} }.to_json)

    RubyLLM::Ups.monitor(chat, component_id: "test-component")

    chat.update_incident("inc-1", status: :identified)

    expect(stub).to have_been_requested
  end

  it "resolves an incident" do
    stub = stub_request(:patch, "#{api_base}/incidents/inc-1")
      .with(body: hash_including(
        "incident" => hash_including("status" => "resolved")
      ))
      .to_return(status: 200, body: { incident: {} }.to_json)

    RubyLLM::Ups.monitor(chat, component_id: "test-component")

    chat.resolve_incident("inc-1")

    expect(stub).to have_been_requested
  end

  it "does not swallow errors from incident methods" do
    stub_request(:post, "#{api_base}/incidents")
      .to_return(status: 500, body: "boom")

    RubyLLM::Ups.monitor(chat, component_id: "test-component")

    expect { chat.create_incident(title: "fail", impact: :major) }
      .to raise_error(RubyLLM::Ups::ApiError)
  end

  describe "with Agent-like objects" do
    let(:agent) do
      inner_chat = chat
      fake = Object.new
      fake.define_singleton_method(:chat) { inner_chat }
      fake
    end

    it "extends the Agent (not the inner chat) with incident methods" do
      RubyLLM::Ups.monitor(agent, component_id: "test-component")

      expect(agent).to respond_to(:create_incident)
      expect(chat).not_to respond_to(:create_incident)
    end
  end
end
