require "rails_helper"

RSpec.describe "Equipment photos and identification", type: :request do
  include Devise::Test::IntegrationHelpers

  let(:company) { Company.create!(name: "Photo test company") }
  let(:user) { User.create!(name: "Photo user", email: "photo@example.test", password: "Equipment-test-123!", role: "admin", company: company) }
  let(:attributes) { { name: "Robot", asset_identifier: "R-001", location: "Bay", status: "Available", model_number: " M-100 ", serial_number: " SN-123 ", equipment_year: 2020 } }
  let(:photo) { fixture_file_upload("equipment.png", "image/png") }
  let!(:equipment) { Equipment.create!(attributes) }

  before { sign_in user }

  it "renders a multipart upload form and identification fields" do
    get new_equipment_path
    html = Nokogiri::HTML(response.body)
    expect(html.at_css("form.equipment-form")["enctype"]).to eq("multipart/form-data")
    %w[photo model_number serial_number equipment_year].each do |field|
      expect(html.at_css("input[name='equipment[#{field}]']")).to be_present
    end
  end

  it "creates and reloads a photo with model, serial number, and year" do
    post equipment_index_path, params: { equipment: attributes.merge(asset_identifier: "R-002", photo: photo) }
    expect(response).to have_http_status(:redirect)
    saved = Equipment.find_by!(asset_identifier: "R-002")
    expect(saved.attributes).to include("model_number" => "M-100", "serial_number" => "SN-123", "equipment_year" => 2020)
    get photo_equipment_path(saved)
    expect(response.media_type).to eq("image/png")
    expect(response.body.b).to eq(File.binread(Rails.root.join("spec/fixtures/files/equipment.png")))
    expect(response.headers["X-Content-Type-Options"]).to eq("nosniff")
    get equipment_path(saved)
    expect(response.body).to include("M-100", "SN-123", "2020", photo_equipment_path(saved))
  end

  it "retains the photo when editing other details with a blank file field" do
    patch equipment_path(equipment), params: { equipment: { photo: photo } }
    original = equipment.reload.photo_data
    patch equipment_path(equipment), params: { equipment: { photo: "", model_number: "Updated" } }
    expect(equipment.reload.photo_data).to eq(original)
    expect(equipment.model_number).to eq("Updated")
  end

  it "rejects disguised non-image uploads without replacing the saved photo" do
    patch equipment_path(equipment), params: { equipment: { photo: photo } }
    original = equipment.reload.photo_data
    fake = Rack::Test::UploadedFile.new(StringIO.new("<script>alert(1)</script>"), "image/png", original_filename: "fake.png")
    patch equipment_path(equipment), params: { equipment: { photo: fake, model_number: "Bad" } }
    expect(response).to have_http_status(:unprocessable_content)
    expect(equipment.reload.photo_data).to eq(original)
    expect(equipment.model_number).to eq("M-100")
  end

  it "rejects oversized photos and invalid years" do
    oversized = Rack::Test::UploadedFile.new(StringIO.new("x" * (Equipment::MAX_PHOTO_SIZE + 1)), "image/png", original_filename: "large.png")
    patch equipment_path(equipment), params: { equipment: { photo: oversized, equipment_year: "1899" } }
    expect(response).to have_http_status(:unprocessable_content)
    expect(response.body).to include("2 MB or smaller")
    expect(equipment.reload.equipment_year).to eq(2020)
    expect(equipment.photo?).to be false
  end

  it "does not allow read-only users to change photos or identification" do
    technician = User.create!(name: "Photo technician", email: "photo-tech@example.test", password: "Equipment-test-123!", role: "technician", company: company)
    sign_in technician
    patch equipment_path(equipment), params: { equipment: { photo: photo, serial_number: "Changed" } }
    expect(response).to have_http_status(:forbidden)
    expect(equipment.reload.serial_number).to eq("SN-123")
    expect(equipment.photo?).to be false
  end

  it "returns not found for a missing photo and requires sign-in to view photos" do
    get photo_equipment_path(equipment)
    expect(response).to have_http_status(:not_found)
    sign_out user
    get photo_equipment_path(equipment)
    expect(response).to redirect_to(new_user_session_path)
  end
end
