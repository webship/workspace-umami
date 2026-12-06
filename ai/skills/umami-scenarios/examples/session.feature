Feature: Signing in to the web analytics
  As the keeper of the project's website statistics
  I want to sign in and out, and keep my sign-in safe
  So that only the people I choose see the statistics

  Scenario: The admin signs in and out
    Given I am signed in to the web analytics as its admin
    Then the web analytics' sign-in should be kept safe for its scheme
    And the web analytics should offer "Add website"
    When I sign out of the web analytics
    Then I should be signed out of the web analytics
    And the web analytics should make no outside requests

  Scenario: A wrong password is refused
    Then the web analytics should refuse "admin" with a wrong password
