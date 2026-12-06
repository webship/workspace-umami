#!/usr/bin/env bash

# Umami for the Webship Workspace: run the web analytics app from its official image on GHCR, by digest, with the
# project's PostgreSQL, replace its default admin password at once, and wire the step pack for Umami into the testing
# setup of such a project.
#
# Placed by `plugins.sh --install umami` in core/scripts/plugins/umami/functions/, where bootstrap sources it after the
# core's own functions. Everything runs in containers:
#   on DDEV        the image as a service of the project's own (.ddev/docker-compose.umami.yaml: its Next.js server;
#                  its start runs the database's migrations), DDEV's PostgreSQL 17 as its database, and DDEV's nginx
#                  sending the project's address to it (the plugin's own nginx config);
#   elsewhere      the image as the runtime layer's generic stack (its web container), with the stack's PostgreSQL 17;
#                  the image's own start as the server, as the stack's user.
#
# The app seeds its admin as admin / umami. At the first start the plugin replaces that password through the app's own
# API, from this machine (umami-admin.py, Python's standard library), with the one in .webship-umami/admin-password
# (0600), read on the script's input, never on a command line: the default never stays. Its telemetry and update check
# are off, and its websites' icons come from the app itself (FAVICON_URL, its PNG icon), so it makes no request elsewhere.
#
# The project's folder: .webship-umami/ (0700): umami.env (0600: the app's settings and secret), admin-password (0600),
# umami-admin.py, line.
#
# Its database is PostgreSQL, the core's own: the row's Backup and Restore dump and load it as for any project. A project
# of this builder is recognised by its mark (.ddev/config.umami.yaml on DDEV, `platform: umami` in compose.yaml
# elsewhere), and these names are the ones the core's tools look for:
#   set_umami_users          none by default
#   add_umami_users          the user "webship-viewer" (View only), its password in .webship-umami/
#   cancel_umami_users       that user removed
#   testing_configure_umami  the step pack in the testing stack                         (cmd-tools-testing.sh <project>)
#   umami_is_project

readonly UMAMI_STEPS_PACKAGE='@webship-js/umami-steps';
readonly UMAMI_STEPS_VERSION='^2.0.0';

# The release the builder is proven with: the official image on GHCR, by digest. A newer one: put its name and digest
# here (and in the step pack's demo), and run its proofs (README).
readonly UMAMI_LINE='3.5.1';
readonly UMAMI_IMAGE='ghcr.io/umami-software/umami@sha256:3a7d6bc4a873db874c0674fd38cddb2507d416dc7beccacd19e2d196d02222a0';   # 3.5.1
readonly UMAMI_DATABASE='postgres:17';

readonly UMAMI_PORT='3000';
readonly UMAMI_OWN='.webship-umami';
readonly UMAMI_ADMIN='admin';
readonly UMAMI_VIEWER='webship-viewer';
readonly UMAMI_RUNTIMES='ddev docker podman kubernetes';
# The containers' memory limits, through the core's runtime layer (rt_memory); a person's `memory:` in
# core/config/plugin.umami.settings.yml wins. The app peaked near 380 MiB in the step pack's demo runs.
readonly UMAMI_MEMORY='768m';
readonly UMAMI_DB_MEMORY='384m';
readonly UMAMI_MAIL_MEMORY='128m';
readonly UMAMI_DDEV_WEB_MEMORY='512m';

# No default users.
function set_umami_users() {
  users=();
}

function umami_runtime() {
  if declare -f runtime_of > /dev/null ; then runtime_of ; else echo 'ddev' ; fi
}

function umami_url() {
  if declare -f rt_url > /dev/null ; then rt_url ; else echo "https://${PROJECT_NAME}.ddev.site" ; fi
}

function umami_is_project() {
  local project_path="$1";
  [ -f "${project_path}/.ddev/config.umami.yaml" ] && return 0 ;
  declare -f rt_is_platform > /dev/null && rt_is_platform "${project_path}" umami ;
}

function umami_plugin_dir() {
  echo "${WORKSPACE_SCRIPTS}/plugins/umami" ;
}

# The app's settings (0600), read by its image's own start: the project's database (db/db/db, the core's), its secret
# and its two-factor key (made once), no telemetry, no update check, its websites' icons from itself.
#   umami_write_env <project folder>
function umami_write_env() {
  local project_path="$1" own ;
  own="${project_path}/${UMAMI_OWN}" ;
  ( umask 077
    [ -s "${own}/app-secret" ] || python3 -c 'import secrets; print(secrets.token_hex(32), end="")' > "${own}/app-secret" ;
    [ -s "${own}/two-factor-key" ] || python3 -c 'import secrets; print(secrets.token_hex(32), end="")' > "${own}/two-factor-key" ;
    {
      echo "# The settings of the project's Umami, written by the Umami builder of the workspace; build again rather than"
      echo "# editing by hand."
      echo "DATABASE_URL=postgresql://db:db@db:5432/db"
      echo "APP_SECRET=$(cat "${own}/app-secret")"
      echo "TWO_FACTOR_ENCRYPTION_KEY=$(cat "${own}/two-factor-key")"
      echo "PORT=${UMAMI_PORT}"
      # No request elsewhere: no telemetry, no update check, and the websites' icons from the app itself: its PNG icon,
      # which a browser draws (an image of its /favicon.ico drew nothing in Chromium: a broken icon).
      echo "DISABLE_TELEMETRY=1"
      echo "DISABLE_UPDATES=1"
      echo "FAVICON_URL=/favicon-32x32.png"
    } > "${own}/umami.env"
  ) ;
}

# The builder's own files: the admin's password (made once, kept on later builds), the line, the admin's script.
function umami_write_own() {
  local project_path="$1" own from ;
  own="${project_path}/${UMAMI_OWN}" ; from="$(umami_plugin_dir)" ;
  mkdir -p -m 700 "${own}" && chmod 700 "${own}" || return 1 ;
  ( umask 077
    [ -s "${own}/admin-password" ] || python3 -c 'import secrets; print("Ws-" + secrets.token_urlsafe(18), end="")' > "${own}/admin-password" ;
    printf '%s\n' "${UMAMI_LINE}" > "${own}/line" ;
  ) || return 1 ;
  cp "${from}/umami-admin.py" "${own}/" || return 1 ;
}

function umami_write_ddev_config() {
  local project_path="$1" ;
  mkdir -p "${project_path}/.ddev/nginx_full" || return 1 ;
  {
    echo "# Umami in this project: its official image as a service of the project's own, its database DDEV's PostgreSQL, the"
    echo "# project's address sent to it by DDEV's nginx (nginx_full/nginx-site.conf). Written by the Umami builder of the"
    echo "# workspace; build again rather than editing by hand."
    echo "services:"
    echo "  umami:"
    echo "    container_name: ddev-\${DDEV_SITENAME}-umami"
    echo "    image: ${UMAMI_IMAGE}"
    # Its start checks the database at once and stops when it does not answer yet: it waits for DDEV's database to be
    # healthy, and starts again on a failure (a few times), so the project's address always has it behind it.
    echo "    restart: on-failure:5"
    echo "    init: true"
    echo "    env_file:"
    echo "      - ../${UMAMI_OWN}/umami.env"
    echo "    depends_on:"
    echo "      db:"
    echo "        condition: service_healthy"
    echo "    labels:"
    echo "      com.ddev.site-name: \${DDEV_SITENAME}"
    echo "      com.ddev.approot: \${DDEV_APPROOT}"
  } > "${project_path}/.ddev/docker-compose.umami.yaml" ;
  {
    echo "# Umami in this project (docker-compose.umami.yaml). Written by the Umami builder of the workspace."
    echo "webimage_extra_packages: []"
  } > "${project_path}/.ddev/config.umami.yaml" ;
  cat > "${project_path}/.ddev/nginx_full/nginx-site.conf" <<NGINX
# The project's address sent to Umami (the service umami, port ${UMAMI_PORT}). Written by the Umami builder of the
# workspace (not by DDEV: no generated mark, so DDEV keeps it); build again rather than editing by hand.
server {
    listen 80 default_server;
    listen 443 ssl default_server;

    ssl_certificate /etc/ssl/certs/master.crt;
    ssl_certificate_key /etc/ssl/certs/master.key;

    include /etc/nginx/monitoring.conf;

    client_max_body_size 20m;
    error_log /dev/stdout info;
    access_log /var/log/nginx/access.log;

    # DDEV's router ends TLS and comes here over plain http: the scheme the app is told is the router's own
    # (X-Forwarded-Proto), else this server's.
    set \$forwarded_proto \$scheme;
    if (\$http_x_forwarded_proto) {
        set \$forwarded_proto \$http_x_forwarded_proto;
    }

    location / {
        proxy_pass http://umami:${UMAMI_PORT};
        proxy_http_version 1.1;
        proxy_set_header Upgrade \$http_upgrade;
        proxy_set_header Connection "upgrade";
        proxy_set_header Host \$host;
        proxy_set_header X-Forwarded-For \$proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto \$forwarded_proto;
        proxy_set_header X-Forwarded-Host \$host;
        proxy_read_timeout 300s;
        proxy_max_temp_file_size 0;
    }

    include /etc/nginx/common.d/*.conf;
    include /mnt/ddev_config/nginx/*.conf;
}
NGINX
}

function umami_runtime_config() {
  rt_claim umami || return 1 ;
  rt_stack image "${UMAMI_IMAGE}" || return 1 ;
  # The image's start runs as its own user; on the stack it runs as the stack's user, so what the start writes (the
  # tracker script it names, Next.js's cache) is given to it, and the image's entry point (its init) is not needed.
  printf '%s\n' "# What the image's start writes, for the stack's user; the serve line is the start itself." \
    "RUN chown -R www-data:www-data /app/public /app/.next" 'ENTRYPOINT []' \
    | rt_web_build umami || return 1 ;
  rt_serve "${UMAMI_PORT}" "$(umami_serve_line)" ;
}

# The command the web container runs off DDEV, from the project's root in it: the image's own start, its settings from
# the project's file.
function umami_serve_line() {
  echo "set -a ; . ./${UMAMI_OWN}/umami.env ; set +a ; cd /app && exec sh scripts/start-docker.sh" ;
}

# The containers' memory limits (rt_memory): the app's (the service umami on DDEV, the stack's web container
# elsewhere), the database's and, off DDEV, the stack's mail catcher's.
function umami_memory() {
  if [ "${1:-ddev}" = ddev ] ; then
    rt_memory umami "${UMAMI_MEMORY}" || return 1 ;
    rt_memory web "${UMAMI_DDEV_WEB_MEMORY}" || return 1 ;
  else
    rt_memory web "${UMAMI_MEMORY}" || return 1 ;
    rt_memory mail "${UMAMI_MAIL_MEMORY}" || return 1 ;
  fi
  rt_memory db "${UMAMI_DB_MEMORY}" ;
}

# The plugin's script against the app's own API, from this machine, its input from the caller (a user's name, a role
# and a password, never on a command line).   umami_admin_call <project folder> <command> < input
#   command: admin (replace the default admin password), viewer (make or set again the view-only user), remove
function umami_admin_call() {
  local project_path="$1" command="$2" url ;
  url="$(cd "${project_path}" && PROJECT_NAME="$(basename "${project_path}")" umami_url)" ;
  python3 -I "${project_path}/${UMAMI_OWN}/umami-admin.py" "${url}" "${command}" ;
}

# Replace the default admin password with the one in the project's file (once; a later build keeps it).
function umami_admin_password() {
  local project_path="$1" ;
  umami_admin_call "${project_path}" admin < "${project_path}/${UMAMI_OWN}/admin-password" | grep -qE '^admin (replaced|kept)$' ;
}

# Make (or set again) the view-only user, or remove it: its name and password on the input, the admin's password after.
#   umami_user <project folder> <name> <viewer|remove> [<password file>]
function umami_user() {
  local project_path="$1" name="$2" role="$3" file="${4:-}" ;
  {
    cat "${project_path}/${UMAMI_OWN}/admin-password" ; printf '\n%s\n' "${name}" ;
    if [ -n "${file}" ] ; then cat "${file}" ; fi ; printf '\n' ;
  } | umami_admin_call "${project_path}" "${role}" | grep -qE "^(made|removed) ${name}$" ;
}

# The app answers its heartbeat, from this machine.
function umami_healthy() {
  local project_path="$1" url ;
  url="$(cd "${project_path}" && PROJECT_NAME="$(basename "${project_path}")" umami_url)" ;
  [ "$(curl -ks -o /dev/null -w '%{http_code}' --max-time 10 "${url}/api/heartbeat")" = 200 ] ;
}

# Wait for the app to answer, up to 10 minutes (its first start runs the database's migrations).
function umami_wait() {
  local project_path="$1" attempt ;
  for attempt in $(seq 1 120) ; do
    umami_healthy "${project_path}" && return 0 ;
    sleep 5 ;
  done
  echo "Umami does not answer its heartbeat." ;
  return 1 ;
}

function umami_build() {
  trim_project_name ;
  local base_url runtime ;
  runtime="$(umami_runtime)" ;
  if [ "${RUNTIME:-_none_}" != '_none_' ] && [ "${RUNTIME}" != "${runtime}" ] ; then
    echo "--runtime ${RUNTIME} needs a Webship Workspace with the container runtimes (webship/workspace#694): update the workspace, or build on DDEV." ;
    exit 1 ;
  fi
  case " ${UMAMI_RUNTIMES} " in
    *" ${runtime} "*) ;;
    *) echo "Umami builds on DDEV, Docker Compose, Podman and Kubernetes for now (--runtime ddev, docker, podman or kubernetes), not on ${runtime}: that runtime is not proven for it yet. Nothing was changed." ; exit 1 ;;
  esac
  if ! declare -F rt_memory > /dev/null ; then
    echo "Umami's containers are capped through the core's runtime layer: it needs Webship Workspace 1.0.60 or newer. Update the workspace. Nothing was changed." ;
    exit 1 ;
  fi
  if [ ${#PROJECT_NAME} -gt 40 ] || ! [[ "${PROJECT_NAME}" =~ ^[a-z0-9][a-z0-9-]*$ ]] ; then
    echo "The project name ${PROJECT_NAME} must be small letters, digits and dashes (its address and its containers take it). Nothing was changed." ;
    exit 1 ;
  fi
  local project_path="${WORKSPACE_ROOT}/${doc_name}/${PROJECT_NAME}" ;

  cd ${WORKSPACE_ROOT}/${doc_name} || exit 1 ;
  drop_database ;
  rm -rf "${PROJECT_NAME:?}" ;
  mkdir -p "${PROJECT_NAME}" ;
  cd "${project_path}" || exit 1 ;

  if [ "${runtime}" == 'ddev' ] ; then
    ddev config --project-type=php --docroot="" --database="${UMAMI_DATABASE}" --project-name=${PROJECT_NAME} --auto < /dev/null || exit 1 ;
  else
    ddev config --project-type=generic --webserver-type=generic --docroot="" --database="${UMAMI_DATABASE}" --project-name=${PROJECT_NAME} --auto < /dev/null || exit 1 ;
  fi
  umami_write_own "${project_path}" || { echo "Umami's own files could not be written." ; exit 1 ; } ;
  if [ "${runtime}" == 'ddev' ] ; then
    umami_write_ddev_config "${project_path}" || exit 1 ;
  else
    umami_runtime_config || { echo "Umami's stack could not be written through the runtime layer." ; exit 1 ; } ;
  fi
  base_url="$(umami_url)" ;
  umami_write_env "${project_path}" || { echo "Umami's settings could not be written." ; exit 1 ; } ;
  umami_memory "${runtime}" || { echo "Umami's memory limits could not be written through the runtime layer." ; exit 1 ; } ;

  if [ "${INSTALL}" == 'yes' ] ; then
    echo "Starting the project: Umami ${UMAMI_LINE} with PostgreSQL 17${runtime:+ on ${runtime}}; its first start runs the database's migrations." ;
    ddev_up start -y < /dev/null || exit 1 ;
    umami_wait "${project_path}" || exit 1 ;
    umami_admin_password "${project_path}" || { echo "Umami's default admin password could not be replaced: do not leave the project running with it." ; exit 1 ; } ;
    echo "${doc_name} ${PROJECT_NAME} is served: Umami ${UMAMI_LINE}, its default admin password replaced." ;
    echo "Go to ${base_url}   (sign in as ${UMAMI_ADMIN}; its password is in ${UMAMI_OWN}/admin-password)" ;
  else
    echo "${doc_name} ${PROJECT_NAME} is ready: Umami ${UMAMI_LINE}, at ${base_url} once started; build with --install to replace its default admin password." ;
  fi
  [ "${LAUNCH}" == 'yes' ] && ddev launch ;
  cd ${WORKSPACE_ROOT}/${doc_name};
}

function add_umami_users() {
  local project_path="${WORKSPACE_ROOT}/${doc_name}/${PROJECT_NAME}" own ;
  own="${project_path}/${UMAMI_OWN}" ;
  ( umask 077 ; python3 -c 'import secrets; print("Ws-" + secrets.token_urlsafe(15), end="")' > "${own}/webship-viewer-password" ) || return 1 ;
  umami_user "${project_path}" "${UMAMI_VIEWER}" viewer "${own}/webship-viewer-password" || { echo "  The user ${UMAMI_VIEWER} could not be made." ; return 1 ; } ;
  echo "  The user ${UMAMI_VIEWER} is made (View only: it reads the statistics and changes nothing); its password is in ${UMAMI_OWN}/webship-viewer-password." ;
}

function cancel_umami_users() {
  local project_path="${WORKSPACE_ROOT}/${doc_name}/${PROJECT_NAME}" ;
  umami_user "${project_path}" "${UMAMI_VIEWER}" remove \
    || { echo "  The user ${UMAMI_VIEWER} could not be removed." ; return 1 ; } ;
  rm -f "${project_path}/${UMAMI_OWN}/webship-viewer-password" ;
  echo "  The user ${UMAMI_VIEWER} is removed." ;
}

# ---------------------------------------------------------------------------------------------------------------------
# The step pack in the testing stack
# ---------------------------------------------------------------------------------------------------------------------

# The step pack in the testing stack of a project of this builder: the pack in package.json, its step definitions in
# cucumber.js after webship-js's own, the project's address where the scaffold has its placeholder, and its settings:
# the admin's name and the project's file of its password (read at the run, never written into cucumber.js). Every
# part is skipped when it is already done.
function testing_configure_umami() {
  local project_path="$1" address ;
  umami_is_project "${project_path}" || return 0 ;
  if [ ! -f "${project_path}/cucumber.js" ] || [ ! -f "${project_path}/package.json" ] ; then
    echo "  Umami: cucumber.js is not here yet — run the testing setup again once webship-js is scaffolded." ;
    return 1 ;
  fi
  address="$(cd "${project_path}" && PROJECT_NAME="${PROJECT_NAME:-$(basename "${project_path}")}" umami_url)" ;
  echo "Adding the step pack for Umami (${UMAMI_STEPS_PACKAGE} ${UMAMI_STEPS_VERSION}).";
  python3 - "${project_path}" "${UMAMI_STEPS_PACKAGE}" "${UMAMI_STEPS_VERSION}" "${address}" "${UMAMI_OWN}" "${UMAMI_ADMIN}" <<'PYEOF' || return 1
import json, re, sys

project, pack, version, address, own, admin = sys.argv[1:7]

pkg_file = project + '/package.json'
pkg = json.load(open(pkg_file))
if pack not in pkg.get('dependencies', {}) and pack not in pkg.get('devDependencies', {}):
    pkg.setdefault('devDependencies', {})[pack] = version
    open(pkg_file, 'w').write(json.dumps(pkg, indent=2) + '\n')
    print('  package.json: %s %s' % (pack, version))

cucumber_file = project + '/cucumber.js'
src = open(cucumber_file).read()
before = src

if ('node_modules/%s/' % pack) not in src:
    entry = "'node_modules/%s/tests/step-definitions/*.js'," % pack
    core = re.search(r"^([ \t]*)'node_modules/webship-js/tests/step-definitions/[^']*',.*$", src, re.M)
    opening = re.search(r"^([ \t]*)require:[ \t]*\[[ \t]*$", src, re.M)
    if core:
        src = src[:core.end()] + '\n' + core.group(1) + entry + src[core.end():]
    elif opening:
        src = src[:opening.end()] + '\n' + opening.group(1) + '  ' + entry + src[opening.end():]
    else:
        sys.exit("  cucumber.js has no require list this can add to. Add this line to it:\n    " + entry)
    print('  cucumber.js: the step definitions of %s' % pack)

wp = re.search(r"^([ \t]*)worldParameters:[ \t]*\{[ \t]*$", src, re.M)
if wp and not re.search(r"^\s*webAnalytics:\s*\{", src, re.M):
    indent = wp.group(1) + '  '
    lines = ["// Umami: its admin, and the project's file of the admin's password (read at the run, never written here).",
             "webAnalytics: {",
             "  username: %s," % json.dumps(admin),
             "  passwordFile: process.env.UMAMI_PASSWORD_FILE || require('path').join(__dirname, '%s/admin-password')," % own,
             "},"]
    src = src[:wp.end()] + '\n' + '\n'.join(indent + l for l in lines) + src[wp.end():]
    print("  cucumber.js: the admin and the file of its password")

placeholder = "process.env.LAUNCH_URL || 'http://localhost:8080'"
if address and placeholder in src:
    src = src.replace(placeholder, "process.env.LAUNCH_URL || '%s'" % address)
    print('  cucumber.js: the address of the app (%s)' % address)

if src != before:
    open(cucumber_file, 'w').write(src)
PYEOF
  local feature="$(umami_plugin_dir)/site.feature" ;
  if [ -f "${feature}" ] && [ ! -f "${project_path}/tests/features/site.feature" ] ; then
    mkdir -p "${project_path}/tests/features" && cp "${feature}" "${project_path}/tests/features/site.feature" && echo "  tests/features/site.feature: a first feature" ;
  fi
}
