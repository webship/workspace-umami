Feature: A helper who may only read the statistics
  As the keeper of the project's website statistics
  I want to give a helper view-only access
  So that they read the numbers and change nothing

  Scenario: A view-only user may not add a website
    Given I am signed in to the web analytics as its admin
    And the web analytics has a user "plot-keeper" with the role "View only"
    Then the web analytics should list the user "plot-keeper" as "View only"
    When I sign out of the web analytics
    And I am signed in to the web analytics as "plot-keeper"
    Then the web analytics should not offer "Add website"
    When I sign out of the web analytics
    Then I should be signed out of the web analytics
