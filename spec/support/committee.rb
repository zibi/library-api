# Contract testing against the hand-written OpenAPI spec (ADR-0004).
# Request specs call `assert_response_schema_confirm(status)` to fail on any drift.
module CommitteeContract
  def committee_options
    @committee_options ||= {
      schema_path: Rails.root.join("docs/spec/openapi.yaml").to_s,
      prefix: "/api/v1",
      strict_reference_validation: true,
      parse_response_by_content_type: true
    }
  end
end

RSpec.configure do |config|
  config.include Committee::Rails::Test::Methods, type: :request
  config.include CommitteeContract, type: :request
end
