Given("a manager exists") do
  @company = Company.create!(name: "ABC Company")
  @manager = User.create!(
    name: "Bruce Wayne",
    email: "manager@example.com",
    password: "password123",
    password_confirmation: "password123",
    role: "manager",
    company: @company
  )
end

Given("I am logged in as a manager") do
  login_as(@manager)
end

Given("I am on the user creation page") do
  visit new_user_path
  expect(page).to have_content("Add Team Member")
end

When("I select {string} with {string}") do |field, value|
  select(value, from: field)
end

Given("a user with email {string} already exists") do |email|
  @company.users.create!(
    name: "Existing User",
    email: email,
    password: "password123",
    password_confirmation: "password123",
    role: "technician"
  )
end