# Offset pagination for list endpoints (DEF OQ-15). Invalid values → 422, never silently clamped.
module Paginated
  DEFAULT_PER_PAGE = 50
  MAX_PER_PAGE = 200

  private

  def paginate(scope)
    page = integer_param(:page, default: 1)
    per_page = integer_param(:per_page, default: DEFAULT_PER_PAGE, max: MAX_PER_PAGE)
    records = scope.offset((page - 1) * per_page).limit(per_page)

    [ records, { page:, per_page:, total: scope.count } ]
  end

  def integer_param(name, default:, max: nil)
    raw = params[name]
    return default if raw.blank?

    value = Integer(raw.to_s, 10, exception: false)
    return value if value && value >= 1 && (max.nil? || value <= max)

    range = max ? "between 1 and #{max}" : "of at least 1"
    raise InvalidQueryParameter.new(name, "must be an integer #{range}")
  end
end
