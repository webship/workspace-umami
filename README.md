<p align="center"><img src="https://raw.githubusercontent.com/webship/workspace-umami/1.0.x/assets/logo.svg" alt="Umami logo: this plugin supports Umami" width="96"></p>

# @webship.co/workspace-umami

<!-- links:start -->
**Links:** [npm](https://www.npmjs.com/package/@webship.co/workspace-umami) · [GitHub](https://github.com/webship/workspace-umami) · [Issues](https://github.com/webship/workspace-umami/issues) · [Releases](https://github.com/webship/workspace-umami/releases) · [Docs](https://webship.co/docs/webship-workspace/1.0.x/plugins/umami) · [Webship Workspace](https://webship.co/docs/webship-workspace/1.0.x)
<!-- links:end -->

Umami for the [Webship Workspace](https://github.com/webship/workspace) dashboard: a builder that runs Umami
(privacy-friendly web analytics) from its official image, with the project's PostgreSQL; the
[step pack for Umami](https://github.com/webship/umami-steps) wired into the testing setup of such a project; and its AI
items (two agents, a skill, a command and two prompts for building and testing Umami projects), each listed in the
workspace folder of its kind.

- **Umami from GHCR, by digest:**

  | Release | Image |
  | --- | --- |
  | 3.5.1 | `ghcr.io/umami-software/umami@sha256:3a7d6bc4a873db874c0674fd38cddb2507d416dc7beccacd19e2d196d02222a0` |

- **The project's PostgreSQL 17** (the core's own, db/db/db) is its database: the row's Backup and Restore dump and load
  it as for any project, and the [PostgreSQL plugin](https://github.com/webship/workspace-postgresql) adds its DATABASE
  menu.
- **No default password.** The app seeds its admin as admin / umami. At the first start the plugin replaces that
  password through the app's own API with the one in `.webship-umami/admin-password` (0600), read on the script's input,
  never on a command line; a build that cannot replace it stops and says not to leave the project running.
- **No request elsewhere.** Its telemetry and update check are off (`DISABLE_TELEMETRY`, `DISABLE_UPDATES`), and the
  icons of its websites come from the app itself (`FAVICON_URL=/favicon-32x32.png`): by default it loads each website's
  icon from a favicon service elsewhere. Its PNG icon, not `/favicon.ico`: an image of that exact address drew nothing
  in Chromium (a broken icon beside each website). The first feature checks the icon is drawn and is the app's own.
- **Every container capped** through the core's runtime layer: Umami 768 MB, PostgreSQL 384 MB, and DDEV's web container
  512 MB on DDEV or the stack's mail catcher 128 MB elsewhere.
- **On DDEV,** Umami runs as a service of the project (`.ddev/docker-compose.umami.yaml`), and DDEV's nginx sends the
  project's address to it (the plugin's own `.ddev/nginx_full/nginx-site.conf`, with the scheme in `X-Forwarded-Proto`).
- **On Docker Compose, Podman and Kubernetes,** the image is the runtime layer's generic stack (its web container), and
  its own start (`scripts/start-docker.sh`: the database's migrations, then its server) is the server, as the stack's
  user (what the start writes is given to that user at the build).

### A newer release

The builder pins one release, in one place: `UMAMI_IMAGE` in `scripts/functions/fun-umami.sh`. To take a newer one:
read its digest (`docker buildx imagetools inspect ghcr.io/umami-software/umami:<version>`), put it and its name there
(and in the step pack's demo), and run the proofs of the Runtimes table again.

## Security

- **The sign-in token is not a cookie.** Umami keeps it in the browser's localStorage (`umami.auth`), where its page's
  script reads it; it sets no cookie, so there is no cookie flag to set behind TLS. The first feature checks what really
  exists: `Then the web analytics' sign-in should be kept safe for its scheme` (a token after a sign-in, never in an
  address, carried by no cookie, and on https no cookie of the app without Secure). Signing out clears the token.
- **Passwords** only in 0600 files of the project's folder, given to the plugin's script on its input.

## Licence of the platform

Umami is MIT. The plugin carries no code of it: the image comes from GHCR, and the plugin's own script only talks to
its API.

## Install

```bash
cd ~/workspace
bash core/scripts/plugins.sh --require umami --with-needs     # npm install into the dashboard
bash core/scripts/plugins.sh --activate umami --with-needs    # plugins.umami in settings.yml
bash core/scripts/plugins.sh --install umami                  # the builder, functions, args, AI items
bash core/scripts/plugins.sh --configure umami                # nothing to configure: it has no settings file
```

Or the same steps with the core's command line, from the workspace: `webship-workspace plugin require umami --with-needs`, then `plugin activate`, `plugin install` (and `plugin configure`) with the same name.

The same four steps are buttons on the dashboard's **Settings → Plugins** page.

| What | Lands in |
| --- | --- |
| `cmd-umami-project.sh` | every active sites folder: `dev/`, `test/`, `sandboxes/`, `demos/` |
| The agents `umami-builder`, `umami-tester` | `ai-agents/` |
| The skill `umami-scenarios` | `ai-skills/` |
| The command `/umami-test` | `ai-commands/` |
| The prompts `umami-build-and-test`, `umami-scenarios-for-a-project` | `ai-prompts/` |

## What it needs

A workspace starts empty, so the manifest says what else this plugin needs (`needs`):

- one sites folder, for the builder: `dev`, `test`, `sandboxes`, `demos` (`dev` is the one added when none is there).
- `ai-agents`, `ai-skills`, `ai-commands` and `ai-prompts`: the AI folders its items are placed in.
- Webship Workspace 1.0.60 or newer: the containers are capped through the core's runtime layer (`rt_memory`). An older
  workspace is told so before anything is made.
- Python 3 on this machine, for the plugin's script against the app's API (its standard library only).

Everything else Umami does runs in its containers, through the container tool the workspace already needs.

## What the package holds

| Path | What it is |
| --- | --- |
| `commands/cmd-umami-project.sh` | The builder, in the Build list as **Umami (web analytics)** |
| `scripts/functions/fun-umami.sh` | The bash functions behind it; the names the core's tools look for (`set_umami_users`, `add_umami_users`, `cancel_umami_users`, `testing_configure_umami`, `umami_is_project`) |
| `scripts/args/arg-umami.sh` | Its argparse (`--runtime`, `--install`, `--launch`); the Build form draws the builder's flags from it |
| `scripts/umami-admin.py` | Replaces the default admin password, makes or removes a user, through the app's API, its passwords on the input |
| `testing/site.feature` | The first feature a project gets when testing is set up |
| `ai/` | The agents, the skill, the command and the prompts |
| `src/index.ts` | `register(api)`: what the assistant is told about Umami here |
| `features/umami.feature`, `features/umami-runtimes.feature` | Scenarios for the dashboard's own browser suite |

## Users and roles

None yet: the plugin makes no test account today.

More roles: planned (`admin`, `viewer`).

Roles as Umami documents them: https://docs.umami.is/docs/add-a-user

## The commands

### Build and serve

```bash
cd ~/workspace/dev
bash cmd-umami-project.sh stats --install                   # Umami 3.5.1 with PostgreSQL 17, at https://stats.ddev.site
bash cmd-umami-project.sh stats --install --runtime docker  # on Docker Compose (or podman, kubernetes)
bash cmd-umami-project.sh stats --install --launch          # and open it in a browser
```

The builder deletes a project of the same name first. The project's folder holds `.webship-umami/` (0700): `umami.env`
(the app's settings and secret, 0600), `admin-password` (0600), `app-secret` and `two-factor-key` (0600),
`umami-admin.py`.

### Backup and restore

The database is the project's PostgreSQL: the row's Backup archives the folder and dumps the database with the core's
own PostgreSQL dump; Restore loads it back.

### Test a project

```bash
bash cmd-tools-testing.sh stats          # webship-js, the step pack, the admin and the file of its password, a first feature
bash cmd-tools-testing.sh stats --run
```

The testing hook (`testing_configure_umami`) adds `@webship-js/umami-steps` to the project's `package.json`, its step
definitions to `cucumber.js` after webship-js's own, the project's address as the launch URL, the admin's name and the
path of the project's password file (read at the run, never written into `cucumber.js`), and
`tests/features/site.feature`.

### Runtimes

| Runtime | The address | Proven with this builder |
| --- | --- | --- |
| DDEV (the default) | `https://<name>.ddev.site` | Yes: built from nothing with `--install` in 36 s (the default admin password replaced through the API); the step pack 5/5 (`not @demo`); the testing hook, its first feature 2/2 twice (the sign-in kept safe on https); the viewer made and removed; a backup with the core's PostgreSQL dump; a stop (10.7 s) and start (28 s), the admin signing in after it. memory.peak: Umami 373 MiB of 768 MiB, PostgreSQL 99 MiB of 384 MiB, DDEV's web 512 MiB of 512 MiB (its page cache: 53 MiB in use, no OOM) |
| Docker Compose (`--runtime docker`) | `http://127.0.0.1:<port>` | Yes: the default password replaced, the step pack 5/5, the viewer made and removed, a backup restored (the admin signs in after it), a stop (0.5 s); memory.peak: Umami 337 MiB of 768 MiB, PostgreSQL 117 MiB of 384 MiB, the mail catcher 42 MiB of 128 MiB |
| Podman (`--runtime podman`) | `http://127.0.0.1:<port>` | Yes: the same; a stop in 1.1 s; memory.peak: Umami 388 MiB of 768 MiB, PostgreSQL 154 MiB of 384 MiB, the mail catcher 36 MiB of 128 MiB |
| Kubernetes (`--runtime kubernetes`) | `http://<node address>:<NodePort>` | Yes (kind, its node capped at 3500 MB): the same, no error of the browser and none in the app's log; memory.peak: Umami 451 MiB of 768 MiB, PostgreSQL 149 MiB of 384 MiB, the mail catcher 34 MiB of 128 MiB |

Each proof ran Umami 3.5.1 on core 1.0.67, the step pack's `not @demo` lane (the admin's session and its token, a wrong
password, a view-only user, a website added, renamed and deleted, page views sent and counted) from this machine
against the project's address, with no request outside it and no OOM kill (`journalctl -k`) in any.

Lando and Docksal are runtimes of the workspace too, not proven with this builder yet: it says so and stops, before
anything is made.

### Users

`cmd-tools-add-users.sh <name> umami` makes the user `webship-viewer` (View only: it reads the statistics and changes
nothing); its password is in `.webship-umami/webship-viewer-password` (0600, never shown). `cmd-tools-cancel-users.sh
<name> umami` removes it and its file. The step pack makes the users a scenario needs through the admin's dialog, and
removes them.

## The AI items

| Item | Kind | What it is for |
| --- | --- | --- |
| `umami-builder` | agent | Builds and keeps Umami projects: their admin, users, backups |
| `umami-tester` | agent | Writes and runs scenarios with the step pack |
| `umami-scenarios` | skill | The step pack's phrases, the rules that keep a suite green, three example features |
| `/umami-test <project>` | command | Sets the pack up when missing, matches every step, runs, reports |
| `umami-build-and-test` | prompt | Builds an Umami project and proves it |
| `umami-scenarios-for-a-project` | prompt | Writes and runs scenarios for its websites and people |

Every item says the workspace is container-based (DDEV by default), and the agents and the skill send the reader to
the book *Automated Functional Testing Recipes* first.

```gherkin
Feature: A website added and counted

  Scenario: Page views sent to a new website are counted
    Given I am signed in to the web analytics as its admin
    When I add the website "Seed Swap" for the domain "seeds.example"
    And I send page views of "/", "/swaps" and "/swaps" to the website "Seed Swap"
    Then the website "Seed Swap" should count 3 views
    And the pages of the website "Seed Swap" should list "/swaps" with 2 visitors
```

## Develop it

```bash
npm install
npm test        # builds, then the unit tests: the manifest, the scripts, the AI items, the needs
npm run lint    # the TypeScript compiler, no output
```

CI runs the same on Node.js 24 and 26, checks that every shell script parses, and runs the plugin's webship-js
features against a dashboard with the plugin installed (`featuresSite`:
`cmd-umami-project.sh ci-umami --install --runtime docker`).

## Sponsor

Webship-js, its step packs, Webship Workspace and its plugins are free and open source. If they help your team, please [sponsor Webship](https://webship.co/sponsor). Sponsorship keeps them working with every new release of the platforms they test.

## License

ISC (see `LICENSE`). The package carries no code of Umami.

## Logo

The Umami logo in this README comes from Simple Icons 16.37.0, filled with the colour the set lists for the brand; the
set is CC0-1.0. The Umami name and logo are their owner's; this plugin is not affiliated with or endorsed by them.

## Languages

The strings this plugin draws are in `i18n/en.json`, written from the sources by the core's extractor, and translated in `i18n/ar.json`, which the manifest's `translations` ships. On a dashboard drawn in Arabic the plugin's menus, pages and settings labels are in Arabic; an older dashboard shows the English text.

After changing a text a person reads, run `WORKSPACE_APP=<core>/core/workspace-app npm run i18n` and add its translation to each catalog: `npm test` fails on a string that is not in the catalogs.
