# frozen_string_literal: true

RSpec.describe RubyLLM::Ups::AsyncReporter do
  let(:client) { instance_double(RubyLLM::Ups::Client) }
  let(:config) { RubyLLM::Ups.config }

  before do
    config.flush_interval = 0.1
    config.circuit_breaker_threshold = 3
    config.circuit_breaker_timeout = 0.5
  end

  after do |example|
    @reporter&.shutdown(timeout: 2)
  end

  def build_reporter
    @reporter = described_class.new(client, config)
  end

  it "enqueues and flushes a status update" do
    reporter = build_reporter

    allow(client).to receive(:update_component)

    reporter.enqueue("comp-1", status: :operational, agent_metadata: { model: "gpt-4" })
    reporter.flush_now

    expect(client).to have_received(:update_component)
      .with("comp-1", status: :operational, agent_metadata: { model: "gpt-4" })
  end

  it "debounces multiple updates to the same component" do
    reporter = build_reporter

    allow(client).to receive(:update_component)

    reporter.enqueue("comp-1", status: :operational, agent_metadata: { v: 1 })
    reporter.enqueue("comp-1", status: :operational, agent_metadata: { v: 2 })
    reporter.enqueue("comp-1", status: :operational, agent_metadata: { v: 3 })
    reporter.flush_now

    expect(client).to have_received(:update_component).once
    expect(client).to have_received(:update_component)
      .with("comp-1", status: :operational, agent_metadata: { v: 3 })
  end

  it "flushes separate components independently" do
    reporter = build_reporter

    allow(client).to receive(:update_component)

    reporter.enqueue("comp-1", status: :operational, agent_metadata: { id: 1 })
    reporter.enqueue("comp-2", status: :operational, agent_metadata: { id: 2 })
    reporter.flush_now

    expect(client).to have_received(:update_component).twice
  end

  it "starts a background thread on first enqueue" do
    reporter = build_reporter

    expect(reporter.running?).to be false

    allow(client).to receive(:update_component)
    reporter.enqueue("comp-1", status: :operational, agent_metadata: {})

    expect(reporter.running?).to be true
  end

  it "trips the circuit breaker after threshold failures" do
    reporter = build_reporter

    allow(client).to receive(:update_component).and_raise(Faraday::ConnectionFailed.new("timeout"))
    config.on_error = ->(_e) {} # suppress stderr

    # Trigger enough failures to trip the breaker
    config.circuit_breaker_threshold.times do |i|
      reporter.enqueue("comp-#{i}", status: :operational, agent_metadata: {})
      reporter.flush_now
    end

    # Now the circuit should be open — next flush should skip
    allow(client).to receive(:update_component)
    reporter.enqueue("comp-new", status: :operational, agent_metadata: {})
    reporter.flush_now

    # The call after circuit opened should not have been made
    expect(client).not_to have_received(:update_component).with("comp-new", anything)
  end

  it "resets the circuit breaker after timeout" do
    reporter = build_reporter

    config.on_error = ->(_e) {}

    allow(client).to receive(:update_component).and_raise(Faraday::ConnectionFailed.new("timeout"))

    config.circuit_breaker_threshold.times do |i|
      reporter.enqueue("comp-#{i}", status: :operational, agent_metadata: {})
      reporter.flush_now
    end

    # Wait for circuit breaker timeout
    sleep(config.circuit_breaker_timeout + 0.1)

    # Now allow success
    allow(client).to receive(:update_component).and_return({})

    reporter.enqueue("comp-recovery", status: :operational, agent_metadata: {})
    reporter.flush_now

    expect(client).to have_received(:update_component)
      .with("comp-recovery", status: :operational, agent_metadata: {})
  end

  it "shuts down cleanly and drains the buffer" do
    reporter = build_reporter

    allow(client).to receive(:update_component)

    reporter.enqueue("comp-1", status: :operational, agent_metadata: {})
    reporter.shutdown(timeout: 2)

    expect(client).to have_received(:update_component).with("comp-1", status: :operational, agent_metadata: {})
    expect(reporter.running?).to be false
  end

  it "self-heals if the worker thread dies" do
    reporter = build_reporter

    allow(client).to receive(:update_component)

    reporter.enqueue("comp-1", status: :operational, agent_metadata: {})
    sleep(0.05) # let thread start

    # Kill the thread
    reporter.instance_variable_get(:@thread)&.kill
    sleep(0.05)

    expect(reporter.running?).to be false

    # Enqueue again — should restart
    reporter.enqueue("comp-2", status: :operational, agent_metadata: {})
    expect(reporter.running?).to be true

    reporter.flush_now
    expect(client).to have_received(:update_component)
      .with("comp-2", status: :operational, agent_metadata: {})
  end
end
