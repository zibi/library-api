# A query-string parameter outside its allowed values → 422.
class InvalidQueryParameter < InvalidRequest
  def initialize(param, message)
    super({ param => [ message ] }, "Invalid query parameter")
  end
end
