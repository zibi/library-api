require "rails_helper"
require "fugit"

RSpec.describe DispatchDueRemindersJob do
  it "dispatches reminders as of the current time" do
    travel_to(Time.utc(2027, 1, 13, 7, 0)) do
      allow(Reminders::DispatchDue).to receive(:call)

      described_class.perform_now

      expect(Reminders::DispatchDue).to have_received(:call).with(now: Time.current)
    end
  end

  describe "schedule (ADR-0003)" do
    let(:recurring) { YAML.load_file(Rails.root.join("config/recurring.yml")) }

    %w[development production].each do |env|
      it "runs every hour in #{env}" do
        task = recurring.fetch(env).fetch("dispatch_due_reminders")

        expect(task["class"].constantize).to eq(described_class)
        expect(Fugit.parse(task["schedule"]).to_cron_s).to eq("0 * * * *")
      end
    end
  end
end
