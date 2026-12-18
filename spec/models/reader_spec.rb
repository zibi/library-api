require "rails_helper"

RSpec.describe Reader do
  it_behaves_like "a six-digit identifier", attribute: :card_number, sequence: "reader_card_seq"

  describe "validations (AC-9.3)" do
    subject { build(:reader) }

    it { is_expected.to validate_presence_of(:full_name) }
    it { is_expected.to validate_presence_of(:email) }

    %w[plainaddress @example.com user@ user@@example.com].each do |bad|
      it "rejects email #{bad.inspect}" do
        expect(build(:reader, email: bad)).not_to be_valid
      end
    end
  end

  describe "email (OQ-17)" do
    it "is stripped and lowercased" do
      expect(build(:reader, email: "  Ada@Example.COM ").email).to eq("ada@example.com")
    end

    it "is unique case-insensitively (AC-9.2)" do
      create(:reader, email: "ada@example.com")
      reader = build(:reader, email: "ADA@example.com")
      expect(reader).not_to be_valid
      expect(reader.errors[:email]).to include("has already been taken")
    end

    it "is unique case-insensitively in the database" do
      create(:reader, email: "ada@example.com")
      other = create(:reader)
      expect { other.update_column(:email, "Ada@Example.com") }.to raise_error(ActiveRecord::RecordNotUnique)
    end
  end

  describe "time_zone (OQ-08a)" do
    it "accepts an IANA name" do
      expect(build(:reader, time_zone: "America/Los_Angeles")).to be_valid
    end

    it "rejects an unknown zone" do
      reader = build(:reader, time_zone: "Mars/Olympus_Mons")
      expect(reader).not_to be_valid
      expect(reader.errors[:time_zone]).to include("is not a valid IANA time zone")
    end

    it "rejects a Rails-only zone name that is not IANA" do
      expect(build(:reader, time_zone: "Central Time (US & Canada)")).not_to be_valid
    end

    it "defaults to the system time zone when never assigned (AC-9.1c)" do
      expect(described_class.new.time_zone).to eq("Etc/UTC")
    end

    [ nil, "", "  " ].each do |missing|
      it "defaults #{missing.inspect} to the system time zone (AC-9.1c, OQ-08c)" do
        expect(build(:reader, time_zone: missing).time_zone).to eq("Etc/UTC")
      end
    end

    {
      "US/Eastern" => "America/New_York",
      "Europe/Kiev" => "Europe/Kyiv",
      "Asia/Calcutta" => "Asia/Kolkata",
      "UTC" => "Etc/UTC"
    }.each do |alias_name, canonical|
      it "AC-9.1d stores the alias #{alias_name} as its canonical name #{canonical} (OQ-08d)" do
        reader = build(:reader, time_zone: alias_name)
        expect(reader).to be_valid
        expect(reader.time_zone).to eq(canonical)
      end
    end

    it "AC-9.1d is case-sensitive, like IANA names" do
      expect(build(:reader, time_zone: "us/eastern")).not_to be_valid
    end

    # INV-5: the reminder sweep evaluates `AT TIME ZONE readers.time_zone` for every reader at once.
    it "INV-5 accepts only names PostgreSQL can use in AT TIME ZONE" do
      unusable = Reader.valid_time_zones.reject do |name|
        described_class.transaction(requires_new: true) do
          described_class.connection.select_value(
            described_class.sanitize_sql_array([ "SELECT now() AT TIME ZONE ?", name ])
          )
          true
        rescue ActiveRecord::StatementInvalid
          raise ActiveRecord::Rollback
        end
      end

      expect(unusable).to be_empty
    end

    it "INV-5 rejects, in the database, a name PostgreSQL does not accept" do
      reader = create(:reader)
      # Raw SQL: `normalizes` would canonicalise the alias first, even in update_all(hash).
      expect { described_class.where(id: reader.id).update_all("time_zone = 'US/Eastern'") }
        .to raise_error(ActiveRecord::StatementInvalid, /time zone "US\/Eastern" not recognized/)
    end

    it "rejects a NULL in the database" do
      reader = create(:reader)
      # Raw SQL: `normalizes` would turn nil into the default before it reaches the database.
      expect { described_class.where(id: reader.id).update_all("time_zone = NULL") }
        .to raise_error(ActiveRecord::NotNullViolation)
    end
  end

  describe "database constraints (NFR-7)" do
    it "rejects a blank full name" do
      reader = create(:reader)
      expect { reader.update_column(:full_name, " ") }.to raise_error(ActiveRecord::CheckViolation)
    end
  end
end
