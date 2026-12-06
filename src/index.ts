/**
 * Umami for Webship Workspace: a plugin for Umami, privacy-friendly web analytics.
 *
 * What the package carries is placed by the installer from the manifest: the builder in the sites folders, its
 * functions, argparse and machine files (the script that replaces the default admin password and makes or removes a
 * user through the app's API, a first feature) under core/scripts/plugins/umami/, and its AI items (ai/) in the AI
 * folders. The builder runs Umami from its official image on GHCR by digest, with the project's PostgreSQL (the core's
 * own: its backup is the core's dump), its default admin password replaced at the first start, and no request
 * elsewhere. The step pack (@webship-js/umami-steps) goes into the testing setup of such a project with the core's
 * `cmd-tools-testing.sh <project>`. What register() adds is what the assistant is told.
 *
 * Everything the dashboard is asked for goes through `api`; this package requires nothing from the dashboard's own
 * files, so it can be installed from npm and removed without a trace.
 */

import type { PluginApi } from '@webship.co/workspace-plugin-api';

/** The plugin's name, which its functions are named after. */
export const PLATFORM = 'umami';

/** The commands the installer places in every sites folder. */
export const COMMANDS = ['cmd-umami-project.sh'];

/** The agents the installer places in the AI Agents folder. */
export const AGENTS = ['umami-builder', 'umami-tester'];

/** The skill the installer places in the AI Skills folder (a folder each, with its SKILL.md). */
export const SKILLS = ['umami-scenarios'];

/** The slash command the installer places in the AI Commands folder. */
export const AI_COMMANDS = ['umami-test'];

/** The prompts the installer places in the AI Prompts folder: whole launch commands for a new session. */
export const PROMPTS = ['umami-build-and-test', 'umami-scenarios-for-a-project'];

/** What the assistant is told about Umami in this workspace. */
export function assistantContext(): string {
  return [
    'Umami (a plugin, @webship.co/workspace-umami): its builder runs Umami 3.5.1 from its official image on GHCR by digest, with the',
    'project\'s PostgreSQL 17, with `bash cmd-umami-project.sh <name> --install` from a sites folder (dev, test, sandboxes, demos), at',
    'https://<name>.ddev.site. The app seeds its admin as admin / umami: the builder replaces that default password at the first start with',
    'the one in <project>/.webship-umami/admin-password, so it never stays. Its telemetry and update check are off and its websites\' icons come',
    'from itself (FAVICON_URL), so it makes no request elsewhere. On DDEV Umami runs as a service of the project and DDEV\'s nginx sends the',
    'project\'s address to it; `--runtime docker`, `podman` or `kubernetes` builds it there instead. Its database is the core\'s PostgreSQL:',
    'the row\'s Backup and Restore dump and load it. `bash cmd-tools-add-users.sh <name> umami` makes the user webship-viewer (View only; its',
    'password in .webship-umami/). `bash cmd-tools-testing.sh <name>` sets up webship-js with the step pack @webship-js/umami-steps: its steps',
    'sign in, add websites and read their tracking code, send page views the way the tracker does (to the app only), read what the overview',
    'counts, make users with a role, and remove what a scenario made.',
    `For building or fixing an Umami project, hand over to the agent \`${AGENTS[0]}\`; for testing one, to \`${AGENTS[1]}\`.`,
    `The plugin also places the skill ${SKILLS.map((a) => `\`${a}\``).join(', ')} (the step pack's phrases) in ai-skills/,`,
    `the command ${AI_COMMANDS.map((a) => `\`/${a} <project>\``).join(', ')} in ai-commands/ and the prompts ${PROMPTS.map((a) => `\`${a}\``).join(' and ')} in ai-prompts/.`,
    'Never print or paste a password or a sign-in token (the app keeps it in the browser\'s localStorage as umami.auth).',
  ].join(' ');
}

export function register(api: PluginApi): void {
  api.addAssistantContext(assistantContext);
}
