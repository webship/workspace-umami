Feature: A website added and counted
  As the keeper of the project's website statistics
  I want to add a website, give it its tracking code and see its visits counted
  So that each site is counted under its own name

  Scenario: Page views sent to a new website are counted
    Given I am signed in to the web analytics as its admin
    When I add the website "Seed Swap" for the domain "seeds.example"
    Then the website "Seed Swap" should show its icon
    And the tracking code of the website "Seed Swap" should load the tracker
    When I send page views of "/", "/swaps" and "/swaps" to the website "Seed Swap"
    Then the website "Seed Swap" should count 3 views
    And the pages of the website "Seed Swap" should list "/swaps" with 2 visitors

  Scenario: A website renamed, then deleted
    Given I am signed in to the web analytics as its admin
    When I add the website "Garden Club" for the domain "garden.example"
    And I change the name of the website "Garden Club" to "Garden Club News"
    Then the web analytics should list the website "Garden Club News"
    When I delete the website "Garden Club News"
    Then the web analytics should not list the website "Garden Club News"
