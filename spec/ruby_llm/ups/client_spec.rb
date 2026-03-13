# frozen_string_literal: true

RSpec.describe RubyLLM::Ups::Client do
  let(:client) { RubyLLM::Ups.client }
  let(:base_url) { "https://ups.dev" }
  let(:api_base) { "#{base_url}/api/v1/status_pages/test-page" }

  describe "#update_component" do
    it "sends PATCH with status and metadata" do
      stub = stub_request(:patch, "#{api_base}/components/comp-1")
        .with(
          body: { component: { status: "operational", agent_metadata: { model: "gpt-4" } } }.to_json,
          headers: { "Authorization" => "Bearer ups_test_abc123", "Content-Type" => "application/json" }
        )
        .to_return(status: 200, body: { component: { id: "comp-1", status: "operational" } }.to_json)

      result = client.update_component("comp-1", status: "operational", agent_metadata: { model: "gpt-4" })
      expect(stub).to have_been_requested
      expect(result["component"]["status"]).to eq("operational")
    end
  end

  describe "#create_component" do
    it "sends POST to create a component" do
      stub = stub_request(:post, "#{api_base}/components")
        .with(body: { component: { name: "My Agent", component_type: "agent" } }.to_json)
        .to_return(status: 201, body: { component: { id: "new-1", name: "My Agent" } }.to_json)

      result = client.create_component(name: "My Agent")
      expect(stub).to have_been_requested
      expect(result["component"]["name"]).to eq("My Agent")
    end
  end

  describe "#list_components" do
    it "sends GET" do
      stub = stub_request(:get, "#{api_base}/components")
        .to_return(status: 200, body: { components: [] }.to_json)

      result = client.list_components
      expect(stub).to have_been_requested
      expect(result["components"]).to eq([])
    end
  end

  describe "#create_incident" do
    it "sends POST with incident data" do
      stub = stub_request(:post, "#{api_base}/incidents")
        .with(body: { incident: { title: "Agent down", impact: "critical", status: "investigating" } }.to_json)
        .to_return(status: 201, body: { incident: { id: "inc-1", title: "Agent down" } }.to_json)

      result = client.create_incident(title: "Agent down", impact: "critical")
      expect(stub).to have_been_requested
      expect(result["incident"]["title"]).to eq("Agent down")
    end
  end

  describe "#update_incident" do
    it "sends PATCH with updated attributes" do
      stub = stub_request(:patch, "#{api_base}/incidents/inc-1")
        .with(body: { incident: { status: "identified" } }.to_json)
        .to_return(status: 200, body: { incident: { id: "inc-1", status: "identified" } }.to_json)

      result = client.update_incident("inc-1", status: "identified")
      expect(stub).to have_been_requested
      expect(result["incident"]["status"]).to eq("identified")
    end
  end

  describe "#resolve_incident" do
    it "updates incident status to resolved" do
      stub = stub_request(:patch, "#{api_base}/incidents/inc-1")
        .with(body: { incident: { status: "resolved" } }.to_json)
        .to_return(status: 200, body: { incident: { id: "inc-1", status: "resolved" } }.to_json)

      client.resolve_incident("inc-1")
      expect(stub).to have_been_requested
    end
  end

  describe "error handling" do
    it "raises AuthenticationError on 401" do
      stub_request(:get, "#{api_base}/components")
        .to_return(status: 401, body: { error: "Invalid API token" }.to_json)

      expect { client.list_components }.to raise_error(RubyLLM::Ups::AuthenticationError)
    end

    it "raises NotFoundError on 404" do
      stub_request(:patch, "#{api_base}/components/missing")
        .to_return(status: 404, body: { error: { code: "not_found" } }.to_json)

      expect { client.update_component("missing", status: :operational) }
        .to raise_error(RubyLLM::Ups::NotFoundError)
    end

    it "raises RateLimitError on 429" do
      stub_request(:get, "#{api_base}/components")
        .to_return(status: 429, body: { error: "Rate limit exceeded" }.to_json)

      expect { client.list_components }.to raise_error(RubyLLM::Ups::RateLimitError)
    end

    it "raises ApiError on other errors" do
      stub_request(:get, "#{api_base}/components")
        .to_return(status: 500, body: "Internal Server Error")

      expect { client.list_components }.to raise_error(RubyLLM::Ups::ApiError)
    end
  end
end
