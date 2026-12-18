#!/usr/bin/env bash
# mise self-update + global tool upgrade, run by launchd (macOS) or systemd
# user timer (Linux). Scheduled jobs start with a minimal environment, so PATH
# is set explicitly here instead of relying on the shell.
set -uo pipefail

export PATH="$HOME/.local/share/mise/shims:/home/linuxbrew/.linuxbrew/bin:/home/linuxbrew/.linuxbrew/sbin:/opt/homebrew/bin:$HOME/.local/bin:/usr/local/bin:/usr/bin:/bin"

log() { printf '%s %s\n' "$(date '+%Y-%m-%dT%H:%M:%S%z')" "$*"; }

log "mise-autoupdate start"
mise self-update --yes || log "self-update failed: exit $?"
mise upgrade --global --yes || log "upgrade failed: exit $?"
mise prune --yes || log "prune failed: exit $?"
if command -v bun >/dev/null 2>&1; then
  bun pm cache rm || log "bun cache rm failed: exit $?"
fi
if command -v uv >/dev/null 2>&1; then
  uv cache prune || log "uv cache prune failed: exit $?"
fi
log "mise-autoupdate done"
