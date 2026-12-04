require 'rails_helper'

RSpec.describe "MaintenanceTickets", type: :request do
  let!(:company) { Company.create!(name: "Maintenance tickets page test") }
  let!(:reporter) do
    User.create!(
      name: "Reporter",
      email: "maintenance-tickets-page@example.com",
      password: "password",
      role: "reporter",
      company: company
    )
  end

  describe "GET /index" do
    before { sign_in reporter }

    it "renders the ticket page without the Issues heading" do
      get "/issues"

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("No issues have been reported.")
      expect(Nokogiri::HTML(response.body).at_css("main > h1")).to be_nil
    end
  end
end
