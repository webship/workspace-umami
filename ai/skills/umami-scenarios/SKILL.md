---
name: umami-scenarios
description: The phrases of the step pack for Umami (@webship-js/umami-steps) for webship-js scenarios of an Umami project built in the container-based Webship Workspace (DDEV by default) with cmd-umami-project.sh — signing in as the admin or a user the scenario made, a wrong password refused, the sign-in token kept safe for the scheme, users and their roles, websites added, renamed and deleted, their tracking code, page views sent the way the tracker does, the views, visitors, pages and referrers the overview counts, no outside requests. Use when writing or fixing a feature for such a project, or when a step about the web analytics does not match.
---

# Scenarios for an Umami project

A person signs in, adds the website to count, puts its tracking code on the site, and reads how many people came and
what they read. The pack's phrases say "the web analytics", never the platform's name. The workspace is container-based
(DDEV by default). The examples are whole features: `examples/session.feature` (the admin's session, a wrong password),
`examples/websites.feature` (a website added, counted, renamed and deleted) and `examples/people.feature` (a view-only
helper).

## The book

For any automated functional testing in this work (a Gherkin feature, a step definition, choosing a
step, a test run and its failures), read the book *Automated Functional Testing Recipes* first.

- **Where.** Use the first that exists: `.claude/automated-functional-testing-recipes/` in the project,
  `~/.claude/automated-functional-testing-recipes/` (installed by webship/webship-js-ai-agent,
  webship/webship-js-skills or webship/ai-agents), or
  https://github.com/webship/webship-js-ai-agent/tree/2.0.x/automated-functional-testing-recipes
- **How.** Its `README.md` first, then the chapter that matches the task (one file per chapter,
  named by its subject), not the single complete file.
- **Which wins.** The installed webship-js package and the step pack are the source of truth for
  step phrasing. When they differ from the book, follow them and say so.
- **For Umami.** Start with `ch10-authentication-authorization.md` (signing in, a view-only user),
  `ch06-form-testing-recipes.md` (the website and user dialogs), `ch08-modal-dialog-testing.md` (the confirmations)
  and `ch07-waiting-dynamic-content.md` (numbers that count up, a page view that arrives later).

## Keeping a suite green

- The admin is "admin"; its password is read from `.webship-umami/admin-password` (the testing setup names the file).
  Never write a password into a feature. The app's default password never stays: the builder replaces it.
- A new project has no data: a scenario adds its own website and sends its own page views (paths only, to the app
  only); every website and user it makes is removed at its end, by its exact name.
- The sign-in token is in the browser's localStorage (`umami.auth`), not a cookie: the pack keeps it secret, and
  "kept safe for its scheme" checks what really exists.
- The overview's numbers count up when they appear: the steps read them once they have stopped.

## The phrases

21 step definitions; each has five examples in its JSDoc block.

### `umami-session.steps.js` (10)

- `Given I am signed in to the web analytics as its admin`
- `Given I am signed in to the web analytics as "<user>"` (a user the scenario made)
- `When I sign out of the web analytics`
- `Then I should be signed out of the web analytics`
- `Then the web analytics should refuse "<user>" with a wrong password`
- `Then the web analytics' sign-in should be kept safe for its scheme`
- `Given the web analytics has a user "<name>" with the role "<Admin|User|View only>"`
- `Then the web analytics should list the user "<name>" as "<role>"`
- `Then the web analytics should offer "<button>"` / `should not offer`
- `Then the web analytics should make no outside requests`

### `umami-websites.steps.js` (11)

- `When I add the website "<name>" for the domain "<domain>"`
- `Then the web analytics should list the website "<name>"` / `should not list`
- `When I change the name of the website "<name>" to "<new>"` (or `the domain`)
- `Then the website "<name>" should show its icon` (drawn, and from the app itself)
- `Then the tracking code of the website "<name>" should load the tracker`
- `When I delete the website "<name>"`
- `When I send page views of "<path>" and "<path>" to the website "<name>"`
- `Then the website "<name>" should count <n> views` (or `visitors`, `visits`; optionally `at least`)
- `Then the pages of the website "<name>" should list "<path>" with <n> visitors`
- `Then the referrers of the website "<name>" should list "<domain>"`
- `When I filter the stats of the website "<name>" by the path "<path>"`
