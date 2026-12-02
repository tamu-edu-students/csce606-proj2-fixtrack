
Feature: User login

  As a registered user
  I want to log into FixTrack
  So that I can access my maintenance tickets

  Scenario: Successfully log in
    Given a manager account exists with email "john@example.com"
    And I am on the login page
    When I fill in "Email" with "john@example.com"
    And I fill in "Password" with "password123"
    And I click "Log in"
    Then I should see "Team Members"

  Scenario: Reject login with incorrect password
    Given a manager account exists with email "john@example.com"
    And I am on the login page
    When I fill in "Email" with "john@example.com"
    And I fill in "Password" with "wrongpassword"
    And I click "Log in"
    Then I should see "Invalid email or password."
