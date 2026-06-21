#!/usr/bin/env bash
# bdev-copyguard — install the skill into Claude Code (and Codex if present).
set -euo pipefail
REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CLAUDE_HOME="${CLAUDE_HOME:-$HOME/.claude}"
MODE="${1:-copy}"   # copy (default) | symlink

install_one() {
  local src="$1" dest="$2"
  mkdir -p "$(dirname "$dest")"
  [ -e "$dest" ] && mv "$dest" "$dest.bak.$(date +%s)"
  case "$MODE" in
    symlink) ln -s "$src" "$dest" ;;
    *)       cp -RL "$src" "$dest" ;;
  esac
  echo "installed: $dest"
}

if command -v claude >/dev/null 2>&1 || [ -d "$CLAUDE_HOME" ]; then
  install_one "$REPO/.claude/skills/bdev-copyguard" "$CLAUDE_HOME/skills/bdev-copyguard"
fi
echo "done. New Claude session: /bdev-copyguard <url>"
