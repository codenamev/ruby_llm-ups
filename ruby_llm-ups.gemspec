# frozen_string_literal: true

require_relative "lib/ruby_llm/ups/version"

Gem::Specification.new do |spec|
  spec.name = "ruby_llm-ups"
  spec.version = RubyLLM::Ups::VERSION
  spec.authors = ["Valentino Stoll"]
  spec.email = ["v@codenamev.com"]

  spec.summary = "ups.dev integration for RubyLLM"
  spec.description = "Automatically report AI agent health, response times, and model info to your ups.dev status page."
  spec.homepage = "https://github.com/codenamev/ruby_llm-ups"
  spec.license = "MIT"
  spec.required_ruby_version = ">= 3.1.0"

  spec.metadata["homepage_uri"] = spec.homepage
  spec.metadata["source_code_uri"] = spec.homepage
  spec.metadata["changelog_uri"] = "#{spec.homepage}/blob/main/CHANGELOG.md"

  spec.files = Dir.chdir(__dir__) do
    `git ls-files -z`.split("\x0").reject do |f|
      (File.expand_path(f) == __FILE__) ||
        f.start_with?("spec/", "test/", ".git", ".github", ".claude", "docs/", "Gemfile") ||
        f.match?(/\A\.(?:claude\.json|rspec|ruby-version)\z/)
    end
  end
  spec.require_paths = ["lib"]

  spec.add_dependency "ruby_llm", ">= 1.13.0", "< 3.0"
  spec.add_dependency "faraday", ">= 1.0", "< 3.0"
end
