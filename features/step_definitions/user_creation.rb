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
  expect(page).to have_css('form[action="/manage_users"]')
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


When("the manager creates a technician with email {string}") do |email|
  visit new_user_path

  fill_in "Name", with: "Dick Grayson"
  fill_in "Email", with: email
  fill_in "Password", with: "password123"
  fill_in "Password confirmation", with: "password123"
  select "Technician", from: "User Type"

  click_button "Create User"

  expect(page).to have_content("Technician created successfully")
end

Given("a technician with email {string} exists") do |email|
  @company.users.create!(
    name: "Dick Grayson",
    email: email,
    password: "password123",
    password_confirmation: "password123",
    role: "technician"
  )
end

Given("a reporter with email {string} exists") do |email|
  @company.users.create!(
    name: "Barbara Gordon",
    email: email,
    password: "password123",
    password_confirmation: "password123",
    role: "reporter"
  )
end

When("I visit the Team Members page") do
  visit manage_users_path
end
