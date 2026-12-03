Feature: Team Members page

  As a manager
  I want to view my company's team members
  So that I can manage the users in my company

  Background:
    Given a manager exists
    And I am logged in as a manager

  Scenario: Display team members belonging to my company
    Given a technician with email "tech@example.com" exists
    And a reporter with email "reporter@example.com" exists
    When I visit the Team Members page
    Then I should see "Bruce Wayne"
    And I should see "tech@example.com"
    And I should see "reporter@example.com"