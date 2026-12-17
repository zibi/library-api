# Shared behaviour of Book#serial_number and Reader#card_number (OQ-02, OQ-03, OQ-03b).
RSpec.shared_examples "a six-digit identifier" do |attribute:, sequence:|
  subject(:record) { build(factory_name) }

  let(:factory_name) { described_class.model_name.singular.to_sym }
  let(:sequence_name) { sequence }

  def restart_sequence_after(value)
    described_class.connection.execute("SELECT setval('#{sequence_name}', #{value})")
  end

  it "accepts six digits with leading zeros" do
    record[attribute] = "000123"
    expect(record).to be_valid
  end

  %w[12345 1234567 12a456 -12345].each do |bad|
    it "rejects #{bad.inspect}" do
      record[attribute] = bad
      expect(record).not_to be_valid
      expect(record.errors[attribute]).to be_present
    end
  end

  it "rejects a duplicate" do
    create(factory_name, attribute => "000777")
    record[attribute] = "000777"
    expect(record).not_to be_valid
    expect(record.errors[attribute]).to include("has already been taken")
  end

  describe "generation when not provided" do
    it "assigns the next sequence value, zero-padded" do
      restart_sequence_after(41)
      created = create(factory_name, attribute => nil)
      expect(created[attribute]).to eq("000042")
    end

    it "skips values that are already taken" do
      restart_sequence_after(41)
      create(factory_name, attribute => "000042")
      created = create(factory_name, attribute => nil)
      expect(created[attribute]).to eq("000043")
    end

    it "fails with a validation error when the sequence is exhausted" do
      restart_sequence_after(999_999)
      record[attribute] = nil
      expect(record.save).to be(false)
      expect(record.errors[attribute]).to include("no free numbers left")
    end
  end

  describe "database constraints (NFR-7)" do
    it "rejects a malformed value" do
      created = create(factory_name)
      expect { created.update_column(attribute, "12345") }.to raise_error(ActiveRecord::CheckViolation)
    end

    it "rejects a duplicate" do
      a = create(factory_name)
      b = create(factory_name)
      expect { b.update_column(attribute, a[attribute]) }.to raise_error(ActiveRecord::RecordNotUnique)
    end
  end
end
