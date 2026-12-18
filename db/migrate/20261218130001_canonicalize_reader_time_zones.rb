# INV-5 / OQ-08d: reader time zones must be names PostgreSQL accepts in AT TIME ZONE.
# PostgreSQL 17 rejects many IANA aliases (US/Eastern, Europe/Kiev, ...) that TZInfo accepts,
# and one such reader stopped the reminder sweep for everyone.
class CanonicalizeReaderTimeZones < ActiveRecord::Migration[8.1]
  def up
    # Existing aliases become their canonical name (US/Eastern → America/New_York).
    select_values("SELECT DISTINCT time_zone FROM readers").each do |name|
      canonical = TZInfo::Timezone.get(name).canonical_identifier
      next if canonical == name

      execute(sanitize([ "UPDATE readers SET time_zone = ? WHERE time_zone = ?", canonical, name ]))
    end

    # timezone(text, timestamptz) is immutable and raises for a name PostgreSQL does not know.
    add_check_constraint :readers, "timezone(time_zone, '2000-01-01 00:00:00+00'::timestamptz) IS NOT NULL",
                         name: "readers_time_zone_known"
  end

  def down
    remove_check_constraint :readers, name: "readers_time_zone_known"
  end

  private

  def sanitize(sql)
    ActiveRecord::Base.sanitize_sql_array(sql)
  end
end
