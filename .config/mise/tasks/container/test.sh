#!/usr/bin/env bash

#MISE description = "Smoke test the built container image"
#MISE depends = ["container:build"]
#MISE env.COMMIT_SHA = "{{vars.commit_sha}}"

set -euo pipefail

image="${IMAGE_NAME}:${COMMIT_SHA}"

podman run --rm "${image}" /bin/zsh -lc "true"

# System packages declared for mise bootstrap are all installed (the Alpine and Nix ones are skipped).
# shellcheck disable=SC2016
podman run --rm "${image}" /bin/sh -c '
status="$(mise bootstrap packages status)"
if printf "%s\n" "$status" | grep -vE "[[:space:]]installed$|^(apk|nix) .*skipped"; then
	echo "FAIL: some bootstrap packages are not installed" >&2
	exit 1
fi
'

# Per-user dotfiles are applied, for the user and for root.
# shellcheck disable=SC2016
check_dotfiles='
set -eu
grep -q ">>> mise:devcontainer-base >>>" ~/.zshrc || { echo "FAIL: zshrc block missing in ~/.zshrc" >&2; exit 1; }
grep -qx "skip_global_compinit=1" ~/.zshenv || { echo "FAIL: skip_global_compinit missing in ~/.zshenv" >&2; exit 1; }
[ -s ~/.config/starship.toml ] || { echo "FAIL: ~/.config/starship.toml missing" >&2; exit 1; }
starship print-config 2>/dev/null | grep -qx "add_newline = false" ||
	{ echo "FAIL: starship config not used" >&2; exit 1; }
'
podman run --rm "${image}" /bin/sh -c "${check_dotfiles}"
podman run --rm --user root "${image}" /bin/sh -c "${check_dotfiles}"

# Global mise tools: reachable without `mise activate`, as the user, as root and via sudo,
# and exposed as mise shims in /usr/local/bin.
tools="hx starship zoxide atuin jj jjui rg fd eza bat fzf btm rtk gtrash gh omp"
# shellcheck disable=SC2016
check_tools='
set -eu
for tool in '"${tools}"'; do
	"$tool" --version >/dev/null || { echo "FAIL: $tool --version" >&2; exit 1; }
done
'
podman run --rm "${image}" /bin/sh -c "${check_tools}"
podman run --rm --user root "${image}" /bin/sh -c "${check_tools}"
podman run --rm "${image}" sudo -n /bin/sh -c "${check_tools}"

# shellcheck disable=SC2016
podman run --rm "${image}" /bin/sh -c '
set -eu
for tool in '"${tools}"'; do
	target="$(readlink "/usr/local/bin/$tool" || true)"
	[ "$target" = /usr/local/bin/mise ] || { echo "FAIL: /usr/local/bin/$tool is not a mise shim ($target)" >&2; exit 1; }
done
'

# Agent skills declared in /etc/mise/conf.d/020_skills.toml are linked for the user,
# in ~/.agents/skills and through the ~/.claude/skills link.
# shellcheck disable=SC2016
podman run --rm "${image}" /bin/sh -c '
set -eu
skills="$(sed -n "s/^\[skills\.\(.*\)\]$/\1/p" /etc/mise/conf.d/020_skills.toml)"
[ -n "$skills" ] || { echo "FAIL: no skills declared" >&2; exit 1; }
for skill in $skills; do
	for dir in ~/.agents/skills ~/.claude/skills; do
		[ -f "$dir/$skill/SKILL.md" ] || { echo "FAIL: skill $skill not linked in $dir" >&2; exit 1; }
	done
done
'

# Interactive zsh (needs a tty for zle): plugins load and nothing is printed on stderr.
# shellcheck disable=SC2016
podman run --rm -t "${image}" /bin/sh -c '
zsh -ic '\''
whence -w extract fzf-tab-complete >/dev/null || { echo "FAIL: zsh plugin functions missing" >&2; exit 1; }
(( ${fpath[(I)*zsh-completions*]} )) || { echo "FAIL: zsh-completions not in fpath" >&2; exit 1; }
'\'' >/dev/null 2>/tmp/stderr
status=$?
if [ -s /tmp/stderr ]; then
	echo "FAIL: interactive zsh printed on stderr:"
	cat /tmp/stderr
	exit 1
fi
exit "$status"
'

# The zsh plugins still load from a directory with an untrusted mise.toml (mise itself then
# complains on stderr, so only the plugin functions are checked).
# shellcheck disable=SC2016
podman run --rm -t "${image}" /bin/sh -c '
mkdir -p /tmp/untrusted && cd /tmp/untrusted && printf "[env]\nFOO = \"bar\"\n" > mise.toml
zsh -ic '\''
whence -w extract fzf-tab-complete >/dev/null ||
	{ echo "FAIL: zsh plugins not loaded in an untrusted directory"; exit 1; }
'\'' 2>/dev/null
'
