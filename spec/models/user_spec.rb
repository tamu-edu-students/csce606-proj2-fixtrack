
require 'rails_helper'

RSpec.describe User, type: :model do
  let(:company) { Company.create!(name: "User model test") }

  describe 'validations' do
    it 'is valid with valid attributes' do
      user = User.new(
        name: 'Bruce Wayne',
        email: 'batman@example.com',
        password: 'password123',
        role: 'technician',
        company: company
      )

      expect(user).to be_valid
    end

    it 'is invalid without a name' do
      user = User.new(
        name: nil,
        email: 'batman@example.com',
        role: 'technician',
        company: company
      )

      expect(user).not_to be_valid
      expect(user.errors[:name]).to include("can't be blank")
    end

    it 'is invalid without an email' do
      user = User.new(
        name: 'Bruce Wayne',
        email: nil,
        role: 'technician',
        company: company
      )

      expect(user).not_to be_valid
    end

    it 'is valid with the admin role' do
      user = User.new(
        name: 'Bruce Wayne',
        email: 'batman@example.com',
        password: 'password123',
        role: 'admin',
        company: company
      )

      expect(user).to be_valid
    end

    it 'is invalid with an unsupported role' do
      user = User.new(
        name: 'Bruce Wayne',
        email: 'batman@example.com',
        password: 'password123',
        role: 'owner',
        company: company
      )

      expect(user).not_to be_valid
    end

    it 'allows the reporter role' do
      user = User.new(
        name: 'Clark Kent',
        email: 'superman@example.com',
        password: 'password123',
        role: 'reporter',
        company: company
      )

      expect(user).to be_valid
    end
  end

  describe '#manager?' do
    it 'returns true for managers only' do
      expect(User.new(role: 'manager')).to be_manager
      expect(User.new(role: 'technician')).not_to be_manager
      expect(User.new(role: 'reporter')).not_to be_manager
    end

    describe "Admin safety" do
      let!(:admin) do
        User.create!(
          name: "Admin",
          email: "admin-user-model@example.com",
          password: "password123",
          role: "admin",
          company: company
        )
      end

      it "prevents demoting the last Admin" do
        expect(admin.update(role: "manager")).to be(false)
        expect(admin.reload.role).to eq("admin")
        expect(admin.errors[:base]).to include("The last Admin cannot be demoted or removed.")
      end

      it "prevents deleting the last Admin" do
        expect(admin.destroy).to be(false)
        expect(User.exists?(admin.id)).to be(true)
      end

      it "allows demotion when another Admin remains" do
        User.create!(
          name: "Second Admin",
          email: "second-admin-user-model@example.com",
          password: "password123",
          role: "admin",
          company: company
        )

        expect(admin.update(role: "manager")).to be(true)
      end
    end
  end
end
