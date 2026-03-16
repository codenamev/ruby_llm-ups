# Changelog

All notable changes to this project will be documented in this file.

## [0.1.0] - 2026-03-16

### Added

- Automatic heartbeat reporting after each successful LLM response (model, provider, response time, tool count)
- `Monitored` mixin for automatic per-agent component creation on ups.dev
- `ComponentRegistry` for find-or-create component semantics
- Manual status reporting via `report_status` (operational, degraded, partial/major outage, maintenance)
- Incident lifecycle management: create, update, resolve
- Async background reporter with debouncing and circuit breaker
- Rails integration via Railtie with auto-configuration from credentials
- Configurable error handling — monitoring failures never interrupt LLM workflows
