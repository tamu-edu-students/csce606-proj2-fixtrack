require "rails_helper"

RSpec.describe UserPolicy do
  let(:company) { Company.create!(name: "Policy test") }
  let(:record) { User.new(role: target_role, company: company) }
  let(:user) { User.new(role: actor_role, company: company) }
  let(:actor_role) { "manager" }
  let(:target_role) { "technician" }

  describe "#index?" do
    %w[admin manager].each do |role|
      it "allows #{role}s to list users" do
        expect(described_class.new(User.new(role: role), User).index?).to be(true)
      end
    end

    %w[technician reporter].each do |role|
      it "denies #{role}s access to the user list" do
        expect(described_class.new(User.new(role: role), User).index?).to be(false)
      end
    end

    it "denies unauthenticated access" do
      expect(described_class.new(nil, User).index?).to be(false)
    end
  end

  describe "#create?" do
    it "allows Admins to provision every supported role" do
      User::ROLES.each do |role|
        expect(described_class.new(User.new(role: "admin"), User.new(role: role)).create?).to be(true)
      end
    end

    %w[technician reporter].each do |role|
      it "allows Managers to provision #{role}s" do
        expect(described_class.new(User.new(role: "manager"), User.new(role: role)).create?).to be(true)
      end
    end

    %w[admin manager].each do |role|
      it "denies Managers from provisioning #{role}s" do
        expect(described_class.new(User.new(role: "manager"), User.new(role: role)).create?).to be(false)
      end
    end

    %w[technician reporter].each do |role|
      it "denies #{role}s from provisioning users" do
        expect(described_class.new(User.new(role: role), User.new(role: "reporter")).create?).to be(false)
      end
    end
  end

  describe "#update_role?" do
    it "allows an Admin to change users within their company" do
      expect(described_class.new(User.new(role: "admin", company: company), record).update_role?).to be(true)
    end

    it "allows a Manager to open the creation form without selecting a role yet" do
      expect(described_class.new(User.new(role: "manager"), User.new).new?).to be(true)
    end

    it "denies Managers from changing roles" do
      expect(described_class.new(User.new(role: "manager", company: company), record).update_role?).to be(false)
    end

    it "denies changes across companies" do
      other_company = Company.new(name: "Other company")
      other_user = User.new(role: "admin", company: other_company)

      expect(described_class.new(other_user, record).update_role?).to be(false)
    end
  end
end
