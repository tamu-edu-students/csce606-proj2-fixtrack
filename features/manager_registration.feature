
Feature: Account self-registration

  Self-registration is disabled so that only authorized users provision accounts.

  Scenario: Visitors cannot register themselves as a manager
    Then the self-registration route is unavailable
