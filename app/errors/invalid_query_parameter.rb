# A query-string parameter outside its allowed values → 422.
class InvalidQueryParameter < StandardError
  attr_reader :param

  def initialize(param, message)
    @param = param.to_s
    super(message)
  end
end
