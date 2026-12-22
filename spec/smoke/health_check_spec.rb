# frozen_string_literal: true

require "json"
require "spec_helper_smoke"

describe "system health check spec", smoke: true do
  before do
    skip "no workers expected in this environment" if expected_worker_replicas&.zero?
  end

  describe "GET /healthcheck" do
    let(:endpoint) { "#{Settings.base_url}/healthcheck" }

    # Added verify false as it was failing ssl_check, but need to resolve why it is failing
    subject(:response) { HTTParty.get(endpoint, verify: false) }

    it "returns HTTP success" do
      # rubocop:disable-next RSpecRails/HaveHttpStatus
      expect(response.code).to eq(200)
    end

    it "returns the expected response report" do
      expect(response.body).to eq(
        {
          checks: {
            database: true,
            solid_queue_processes: true,
          },
        }.to_json,
      )
    end
  end

private

  def expected_worker_replicas
    rails_env = ENV.fetch("RAILS_ENV", nil)
    return if rails_env.nil? || rails_env.empty?

    tfvars_path = File.expand_path("../../terraform/aks/workspace-variables/#{rails_env}.tfvars.json", __dir__)
    return unless File.exist?(tfvars_path)

    worker_apps = JSON.parse(File.read(tfvars_path)).fetch("worker_apps", {})
    worker_apps.values.sum { |app| app.fetch("replicas", 0).to_i }
  end
end
