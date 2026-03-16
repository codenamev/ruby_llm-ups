# frozen_string_literal: true

RSpec.describe RubyLLM::Ups::ComponentRegistry do
  let(:api_base) { "https://ups.dev/api/v1/status_pages/test-page" }
  let(:registry) { RubyLLM::Ups.component_registry }

  describe "#find_or_create" do
    it "returns an existing component when found by name" do
      stub_request(:get, "#{api_base}/components")
        .to_return(status: 200, body: {
          components: [
            { "id" => "comp-1", "name" => "Research Agent" },
            { "id" => "comp-2", "name" => "Other Agent" }
          ]
        }.to_json)

      result = registry.find_or_create("Research Agent")

      expect(result["id"]).to eq("comp-1")
      expect(result["name"]).to eq("Research Agent")
    end

    it "creates a new component when not found" do
      stub_request(:get, "#{api_base}/components")
        .to_return(status: 200, body: { components: [] }.to_json)

      create_stub = stub_request(:post, "#{api_base}/components")
        .with(body: hash_including("component" => hash_including("name" => "New Agent", "component_type" => "agent")))
        .to_return(status: 201, body: {
          component: { "id" => "comp-new", "name" => "New Agent" }
        }.to_json)

      result = registry.find_or_create("New Agent")

      expect(create_stub).to have_been_requested
      expect(result["id"]).to eq("comp-new")
    end

    it "caches the result so subsequent calls skip the API" do
      list_stub = stub_request(:get, "#{api_base}/components")
        .to_return(status: 200, body: {
          components: [{ "id" => "comp-1", "name" => "Cached Agent" }]
        }.to_json)

      registry.find_or_create("Cached Agent")
      registry.find_or_create("Cached Agent")

      expect(list_stub).to have_been_requested.once
    end
  end

  describe "#clear_cache" do
    it "forces the next call to hit the API again" do
      list_stub = stub_request(:get, "#{api_base}/components")
        .to_return(status: 200, body: {
          components: [{ "id" => "comp-1", "name" => "Agent" }]
        }.to_json)

      registry.find_or_create("Agent")
      registry.clear_cache
      registry.find_or_create("Agent")

      expect(list_stub).to have_been_requested.twice
    end
  end
end
