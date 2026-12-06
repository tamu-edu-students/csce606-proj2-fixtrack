require "rails_helper"

RSpec.describe "Equipment customer and location", type: :request do
  include Devise::Test::IntegrationHelpers
  let(:company) { Company.create!(name: "Location test") }
  let(:user) { User.create!(name: "Manager", email: "location@example.test", password: "Equipment-test-123!", role: "manager", company: company) }
  let(:attributes) { { name: "Shuttle", asset_identifier: "AS-001", location: "123 Airport Rd, Austin, TX & Dock #2", status: "Available", model_number: "M-1", serial_number: "SN-1", equipment_year: 2020, customer_name: " Example Customer " } }
  before { sign_in user }

  it "saves customer information and displays encoded map links with a copy fallback" do
    post equipment_index_path, params: { equipment: attributes }
    equipment = Equipment.find_by!(asset_identifier: "AS-001")
    expect(equipment.customer_name).to eq("Example Customer")
    get equipment_path(equipment)
    html = Nokogiri::HTML(response.body)
    expect(response.body).to include("Example Customer")
    expect(html.css(".equipment-location a").map(&:text)).to eq([ "Google Maps", "Apple Maps", "Waze" ])
    html.css(".equipment-location a").each do |link|
      parsed = URI.parse(link["href"])
      expect(URI.decode_www_form(parsed.query).to_h.values).to include(equipment.location)
      expect(link["rel"]).to include("noopener")
    end
    expect(html.at_css(".equipment-location input")["value"]).to eq(equipment.location)
    expect(html.at_css("[data-copy-address]").text).to eq("Copy address")
  end

  %i[model_number serial_number equipment_year].each do |field|
    it "requires #{field} on create, including when browser validation is bypassed" do
      expect { post equipment_index_path, params: { equipment: attributes.merge(field => "") } }.not_to change(Equipment, :count)
      expect(response).to have_http_status(:unprocessable_content)
    end
  end

  it "requires complete identification when editing a legacy record without blocking lock actions" do
    legacy = Equipment.create!(attributes.except(:model_number, :serial_number, :equipment_year))
    get equipment_path(legacy)
    expect(response).to have_http_status(:ok)
    patch equipment_path(legacy), params: { equipment: { name: "Changed" } }
    expect(response).to have_http_status(:unprocessable_content)
    expect(legacy.reload.name).to eq("Shuttle")
    patch lock_equipment_path(legacy)
    expect(legacy.reload.status).to eq("Out of Service")
  end

  it "marks identification inputs as required" do
    get new_equipment_path
    html = Nokogiri::HTML(response.body)
    %w[model_number serial_number equipment_year].each do |field|
      expect(html.at_css("input[name='equipment[#{field}]']")["required"]).not_to be_nil
    end
    expect(html.at_css("input[name='equipment[customer_name]']")).to be_present
  end
end
