require "rails_helper"

RSpec.describe PreventiveMaintenanceSchedulePolicy do
  [ "admin", "manager", "technician", "reporter", nil ].each do |role|
    it "enforces scheduling and reading permissions for #{role || 'anonymous'} users" do
      user = role && User.new(role: role)
      policy = described_class.new(user, PreventiveMaintenanceSchedule)
      expect(!!policy.create?).to eq(%w[admin manager].include?(role))
      expect(!!policy.new?).to eq(%w[admin manager].include?(role))
      expect(policy.index?).to eq(!role.nil?)
    end
  end
end
