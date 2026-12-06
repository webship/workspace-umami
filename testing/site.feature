Feature: The project's Umami
  As the keeper of the project's website statistics
  I want to sign in, add a website and see it counted
  So that I know the app works for its people

  Scenario: The admin signs in, its sign-in is kept safe, and it signs out
    Given I am signed in to the web analytics as its admin
    Then the web analytics' sign-in should be kept safe for its scheme
    And the web analytics should offer "Add website"
    When I sign out of the web analytics
    Then I should be signed out of the web analytics
    And the web analytics should make no outside requests

  Scenario: A website added and counted
    Given I am signed in to the web analytics as its admin
    When I add the website "First Site" for the domain "first.example"
    Then the website "First Site" should show its icon
    When I send page views of "/" and "/about" to the website "First Site"
    Then the website "First Site" should count 2 views
