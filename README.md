# RubyLLM::Ups

Connect your RubyLLM-powered agent to its [ups.dev](https://ups.dev) status page.

After each LLM response, the gem sends a lightweight metadata update to ups.dev so your status page always reflects the current state of your agent. **No message content is ever sent** — only operational metadata.

## What gets reported

Every successful LLM response triggers a `PATCH` to your ups.dev component with this metadata:

```ruby
{
  model: "claude-sonnet-4-20250514",   # which model handled the request
  provider: "anthropic",                # the LLM provider
  last_response_time_ms: 1230,          # end-to-end response time
  tool_count: 3                         # number of tools available to the agent
}
```

The component status is set to `operational`. That's it — a heartbeat with timing data. No prompts, no completions, no user data.

## What is NOT automatic

- **Status degradation is not automatic.** If an LLM call fails (raises an exception), nothing is reported — the monitor only fires on successful responses. To mark your agent as degraded, you call `report_status` yourself.
- **Incidents are not automatic.** You create and resolve incidents manually via the API. This is intentional — only you know whether a slow response or a failed call is an incident worth communicating to your users.

## Installation

Add to your Gemfile:

```ruby
gem "ruby_llm-ups"
```

## Quick Start

```ruby
require "ruby_llm-ups"

# 1. Configure — point to your ups.dev status page and component
RubyLLM::Ups.configure do |c|
  c.api_key = "ups_live_abc123_xyz789"
  c.status_page_id = "my-page-id"
  c.component_id = "my-agent-id"     # the component representing this agent
end

# 2. Monitor a Chat — each successful response updates your status page
chat = RubyLLM.chat(model: "claude-sonnet-4-20250514")
RubyLLM::Ups.monitor(chat)
chat.ask("Hello")  # → PATCH /api/v1/.../components/:id with status + metadata

# 3. Or monitor an Agent — same API, hooks into the agent's inner chat
class ResearchAgent < RubyLLM::Agent
  model "claude-sonnet-4-20250514"
  tools SearchTool, SummarizeTool
  instructions "You are a research assistant."
end

agent = ResearchAgent.new
RubyLLM::Ups.monitor(agent)
agent.ask("Find recent papers on...")  # same heartbeat update to ups.dev
```

## Manual Status Updates

When you detect a problem (high error rates, degraded quality, provider outage), update your component status explicitly:

```ruby
# Mark the agent as degraded — your status page updates immediately
RubyLLM::Ups.report_status(:degraded_performance)

# Include context for your dashboard
RubyLLM::Ups.report_status(:major_outage, agent_metadata: {
  reason: "anthropic_api_down",
  error_rate: 100.0
})

# Valid statuses: :operational, :degraded_performance, :partial_outage,
#                 :major_outage, :under_maintenance
```

## Incident Management

Incidents are always created manually — you decide when something is worth telling your users about:

```ruby
# Open an incident (visible on your public status page)
incident = RubyLLM::Ups.create_incident(
  title: "Agent responding slowly",
  impact: :minor,               # :none, :minor, :major, :critical
  status: :investigating        # :investigating, :identified, :monitoring, :resolved
)

# Post progress updates
RubyLLM::Ups.update_incident(incident["incident"]["id"],
  status: :identified,
  update_message: "Root cause identified: Anthropic API degradation"
)

# Resolve when fixed
RubyLLM::Ups.resolve_incident(incident["incident"]["id"])
```

## Configuration

| Option | Default | Description |
|---|---|---|
| `api_key` | required | Your ups.dev API key |
| `status_page_id` | required | Status page to update |
| `component_id` | — | Default component for `monitor` and `report_status` |
| `base_url` | `https://ups.dev` | API base URL |
| `request_timeout` | `30` | HTTP timeout in seconds |
| `on_error` | `nil` | Error handler proc (see below) |

### Error Handling

Monitoring errors never interrupt your LLM workflows. By default they print to `$stderr`. To route them elsewhere:

```ruby
RubyLLM::Ups.configure do |c|
  c.on_error = ->(e) { Rails.logger.warn("[ups.dev] #{e.message}") }
end
```

### Rails

In Rails, credentials are auto-loaded if not configured explicitly:

```yaml
# config/credentials.yml.enc
ups:
  api_key: ups_live_abc123_xyz789
  status_page_id: my-page-id
  component_id: my-agent-id
```

## Direct Client Access

For advanced usage, access the API client directly:

```ruby
client = RubyLLM::Ups.client

client.list_components
client.create_component(name: "New Agent", component_type: "agent")
client.update_component("comp-id", status: :operational, agent_metadata: { model: "gpt-4" })
```

## License

MIT
