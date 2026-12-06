Feature: The Umami plugin on the dashboard
  Once the plugin is activated and installed, the sites folders offer the Umami builder,
  each AI folder lists the items of its kind the plugin ships, and the Plugins page lists the plugin with what it ships.

  # Settings lists every plugin that was added; the package and what the plugin ships are on its own page.
  Scenario: Settings lists the plugin, and its own page names its package and what it ships
    Given I am on "/settings"
     Then I should see "Umami"
     When I go to "/settings/plugin/umami"
     Then I should see "@webship.co/workspace-umami"
      And I should see "cmd-umami-project.sh"
      And I should see "umami-builder"

  Scenario: A sites folder offers the Umami builder
    Given I am on "/dev"
     Then "option[value='cmd-umami-project.sh']" should be attached

  # The AI folders are searched by name: with every plugin on, a folder lists more than one page of items.
  Scenario: The AI Agents folder lists the agents the plugin ships
    Given I am on "/ai-agents?q=umami-"
     Then I should see "umami-builder"
      And I should see "umami-tester"

  Scenario: The AI Skills folder lists the skill the plugin ships
    Given I am on "/ai-skills?q=umami-scenarios"
     Then I should see "umami-scenarios"

  Scenario: The AI Commands folder lists the command the plugin ships
    Given I am on "/ai-commands?q=umami-test"
     Then I should see "umami-test"

  Scenario: The AI Prompts folder lists the prompts the plugin ships
    Given I am on "/ai-prompts?q=umami-"
     Then I should see "umami-build-and-test"
      And I should see "umami-scenarios-for-a-project"
