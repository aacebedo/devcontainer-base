FROM ubuntu:26.10 AS mise

ARG MISE_VERSION=2026.12.14

SHELL ["/bin/bash", "-eux", "-o", "pipefail", "-c"]

# Download mise and strip its symbols (~40 MB), keeping binutils out of the final image.
# hadolint ignore=DL3008
RUN <<EOF
apt-get update
apt-get install -y --no-install-recommends binutils ca-certificates wget
# editorconfig-checker-disable
wget -nv -O /usr/local/bin/mise "https://github.com/jdx/mise/releases/download/v${MISE_VERSION}/mise-v${MISE_VERSION}-linux-x64-musl"
# editorconfig-checker-enable
strip /usr/local/bin/mise
chmod +x /usr/local/bin/mise
EOF

FROM ubuntu:26.10

COPY --from=mise /usr/local/bin/mise /usr/local/bin/mise
COPY --chmod=0644 99_apt_no_recommends /etc/apt/apt.conf.d/99_apt_no_recommends
COPY --chmod=644 001_common_config.toml 005_packages.toml 006_zshrc.toml 007_starship.toml /etc/mise/conf.d/
COPY --chmod=755 entrypoint.sh /usr/local/bin/entrypoint.sh

SHELL ["/bin/bash", "-eux", "-o", "pipefail", "-c"]

RUN <<EOF
mise bootstrap --only packages,dotfiles --yes
locale-gen en_US.UTF-8
update-locale LANG=en_US.UTF-8 LC_ALL=en_US.UTF-8
rm -rf /usr/share/i18n /var/lib/apt/lists/* /root/.cache/mise /root/.local/share/mise /root/.local/state/mise
EOF

# hadolint ignore=DL3064
ENV DEVCONTAINER_USERNAME=devcontaineruser \
    DEVCONTAINER_UID=1000 \
    DEVCONTAINER_GID=1000 \
    LANG="en_US.UTF-8" \
    LC_ALL="en_US.UTF-8"

# Create/configure non-root user
# hadolint ignore=SC2016
RUN <<EOF
# Ubuntu noble ships with a built-in 'ubuntu' user/group at UID/GID 1000;
# rename them instead of creating new ones to avoid GID/UID collision.
groupmod -n "${DEVCONTAINER_USERNAME}" ubuntu
usermod -l "${DEVCONTAINER_USERNAME}" -d "/home/${DEVCONTAINER_USERNAME}" -m -s /bin/zsh ubuntu
echo "${DEVCONTAINER_USERNAME} ALL=(ALL) NOPASSWD:ALL" > "/etc/sudoers.d/${DEVCONTAINER_USERNAME}"
chmod 0440 "/etc/sudoers.d/${DEVCONTAINER_USERNAME}"
sed -i 's/^ubuntu:/'"${DEVCONTAINER_USERNAME}"':/g' /etc/subuid /etc/subgid
EOF

COPY --chmod=644 010_tools.toml /etc/mise/conf.d/010_tools.toml
# Install the global tools system-wide (/usr/local/share/mise), shims in /usr/local/bin.
# hadolint ignore=SC2155
RUN --mount=type=secret,id=MISE_GITHUB_TOKEN <<EOF
if [ -s /run/secrets/MISE_GITHUB_TOKEN ]; then
  export MISE_GITHUB_TOKEN="$(cat /run/secrets/MISE_GITHUB_TOKEN)"
fi
mise install --system --yes
rm -rf /root/.cache/mise /root/.local/share/mise /root/.local/state/mise
EOF

# hadolint ignore=DL3066
USER ${DEVCONTAINER_USERNAME}

WORKDIR /home/${DEVCONTAINER_USERNAME}

# The user's dotfiles (~/.zshrc block, ~/.zshenv, ~/.config/starship.toml), declared in /etc/mise/conf.d.
RUN mise bootstrap --only dotfiles --yes

COPY --chmod=644 020_skills.toml /etc/mise/conf.d/020_skills.toml
# hadolint ignore=SC2155
RUN --mount=type=secret,id=MISE_GITHUB_TOKEN,mode=0444 <<EOF
if [ -s /run/secrets/MISE_GITHUB_TOKEN ]; then
  export MISE_GITHUB_TOKEN="$(cat /run/secrets/MISE_GITHUB_TOKEN)"
fi
mise install --yes
rm -rf ~/.cache/mise
EOF

# editorconfig-checker-disable
# hadolint ignore=SC2155
ONBUILD RUN --mount=type=secret,id=MISE_GITHUB_TOKEN \
    --mount=type=bind,source=.,target=/workspaces/project \
    export MISE_GITHUB_TOKEN="$(cat /run/secrets/MISE_GITHUB_TOKEN)" && \
    export MISE_TRUSTED_CONFIG_PATHS="/workspaces/project" && \
    cd /workspaces/project && \
    eval "$(mise env --shell zsh)" && \
    mise bootstrap -y
# editorconfig-checker-enable

HEALTHCHECK NONE
ENTRYPOINT ["/usr/local/bin/entrypoint.sh"]
CMD ["/bin/zsh", "-l"]
