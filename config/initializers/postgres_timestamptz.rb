# NFR-10 / INV-4: store every timestamp as `timestamptz` (an absolute instant, UTC on output),
# so loan ranges (`tstzrange`) and reader-local date maths never depend on the session time zone.
ActiveSupport.on_load(:active_record_postgresqladapter) do
  self.datetime_type = :timestamptz
end
