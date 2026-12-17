# A request that contradicts the current state of a resource → 409 (ADR-0006).
class ConflictError < StandardError; end
