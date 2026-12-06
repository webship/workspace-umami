#!/usr/bin/env bash

# workspace-name: Umami (web analytics)

# Installed by the Umami plugin (plugins.sh --install umami); __WORKSPACE__ is the workspace it was installed into.
#
# Run Umami 3.5.1 from its official image on GHCR, by digest, with the project's PostgreSQL 17. With --install its
# default admin password (admin / umami) is replaced at the first start with the one in .webship-umami/admin-password
# (0600). The workspace is container-based (DDEV by default, at https://<name>.ddev.site); --runtime docker, podman or
# kubernetes builds it on Docker Compose, Podman or a Kubernetes cluster instead.

# Bootstrap.
# Find the workspace tooling from this script, so a fresh clone needs no setup.
WORKSPACE_SCRIPTS="${WORKSPACE_SCRIPTS:-$(cd "$(dirname "${BASH_SOURCE[0]}")/../core/scripts" && pwd)}";
source ${WORKSPACE_SCRIPTS}/bootstrap.sh || exit 1 ;

# Load workspace settings.
eval $(parse_yaml ${WORKSPACE_CONFIG}/workspace.__WORKSPACE__.settings.yml);

# Distribution.
distribution_name="umami";
distribution_title="Umami";
distribution_webroot="";

ARGPARSE_DESCRIPTION="Build a ${distribution_title} project in __WORKSPACE__"
# The args file comes with the plugin: core/scripts/plugins/umami/ is where plugins.sh --install puts it.
source ${WORKSPACE_SCRIPTS}/plugins/umami/args/arg-umami.sh || exit 1 ;

shift $#;

umami_build ;
