#!/usr/bin/env bash

# Local override of the boilerplate `container:build` task (.config/mise/tasks is included last, so it wins).
# Same as the boilerplate script (but not hidden), plus an optional GitHub token passed as a build secret so that
# `mise install --system` in src/Dockerfile does not hit the anonymous GitHub API rate limit.

#MISE description = "Build the container image"
#MISE env.COMMIT_SHA = "{{vars.commit_sha}}"
#MISE env.REPO_URL = "{{vars.repo_url}}"
#MISE env.REPO_NAME = "{{vars.repo_name}}"
#MISE env.REPO_OWNER = "{{vars.repo_owner}}"
#MISE env.IMAGE_DESCRIPTION = "{{vars.image_description}}"
#MISE env.IMAGE_LICENSES = "{{vars.image_licenses}}"

set -euo pipefail

secret_args=()
MISE_GITHUB_TOKEN="${MISE_GITHUB_TOKEN:-${GITHUB_TOKEN:-}}"
if [ -n "${MISE_GITHUB_TOKEN}" ]; then
	export MISE_GITHUB_TOKEN
	secret_args+=(--secret "id=MISE_GITHUB_TOKEN,env=MISE_GITHUB_TOKEN")
fi

podman build --format docker --isolation chroot --ulimit nofile=65536:65536 --cache-from "${IMAGE_NAME}" \
	"${secret_args[@]}" \
	-t "${IMAGE_NAME}:${COMMIT_SHA}" \
	--label "org.opencontainers.image.source=${REPO_URL}" \
	--label "org.opencontainers.image.title=${REPO_NAME}" \
	--label "org.opencontainers.image.vendor=${REPO_OWNER}" \
	--label "org.opencontainers.image.description=${IMAGE_DESCRIPTION}" \
	--label "org.opencontainers.image.licenses=${IMAGE_LICENSES}" \
	./src
