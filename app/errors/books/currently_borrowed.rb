module Books
  # OQ-05: a borrowed book cannot be deleted.
  class CurrentlyBorrowed < ConflictError; end
end
