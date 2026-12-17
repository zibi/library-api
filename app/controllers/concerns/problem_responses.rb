# Maps errors to RFC 9457 problem details in one place (ADR-0006).
module ProblemResponses
  extend ActiveSupport::Concern

  included do
    rescue_from ActiveRecord::RecordNotFound do |error|
      render_problem :not_found, detail: "#{error.model || 'Record'} not found"
    end

    rescue_from ActiveRecord::RecordInvalid do |error|
      render_problem :unprocessable_content, detail: "Validation failed", errors: error.record.errors.to_hash
    end

    # A concurrent request inserted the same unique value between validation and insert.
    rescue_from ActiveRecord::RecordNotUnique do
      render_problem :unprocessable_content, detail: "A record with the same unique value already exists"
    end

    rescue_from ActionController::ParameterMissing do |error|
      render_problem :unprocessable_content, detail: error.message
    end

    rescue_from InvalidQueryParameter do |error|
      render_problem :unprocessable_content, detail: "Invalid query parameter", errors: { error.param => [ error.message ] }
    end

    rescue_from ConflictError do |error|
      render_problem :conflict, detail: error.message
    end
  end

  private

  def render_problem(status, detail:, errors: nil)
    code = Rack::Utils.status_code(status)
    body = { type: "about:blank", title: Rack::Utils::HTTP_STATUS_CODES[code], status: code, detail:, errors: }.compact
    render json: body, status: code, content_type: "application/problem+json"
  end
end
