
When("I fill in {string} with {string}") do |field, value|
  fill_in field, with: value
end

When("I click {string}") do |button|
  click_button button
end

Then("I should see {string}") do |message|
  expect(page).to have_content(message)
end

Then("a user with email {string} should exist") do |email|
  expect(User.find_by(email: email)).to be_present
end

Then("the user {string} should belong to the company {string}") do |email, company_name|
  expect(User.find_by!(email: email).company.name).to eq(company_name)
end

Then("the self-registration route is unavailable") do
  expect do
    Rails.application.routes.recognize_path("/users/sign_up", method: :get)
  end.to raise_error(ActionController::RoutingError)
end
