# Invalid input → 422 with field errors (ADR-0006).
class InvalidRequest < StandardError
  attr_reader :errors

  def initialize(errors, message = "Invalid request")
    @errors = errors.transform_keys(&:to_s)
    super(message)
  end
end
