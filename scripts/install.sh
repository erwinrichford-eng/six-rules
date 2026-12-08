#!/usr/bin/env bash
# Link six-rules into Claude Code (~/.claude/skills) and Codex (~/.agents/skills).
# Existing copies are moved aside to six-rules.bak-<timestamp>, never deleted.
set -euo pipefail

SRC="$(cd "$(dirname "$0")/.." && pwd)/six-rules"
CLAUDE_DIR="${CLAUDE_SKILLS_DIR:-$HOME/.claude/skills}"
AGENTS_DIR="${AGENTS_SKILLS_DIR:-$HOME/.agents/skills}"
STAMP="$(date +%Y%m%d-%H%M%S)"

[ -f "$SRC/SKILL.md" ] || { echo "!! ไม่เจอ $SRC/SKILL.md" >&2; exit 1; }

link() {
  local dir="$1" dest="$1/six-rules"
  mkdir -p "$dir"
  if [ -L "$dest" ]; then
    rm "$dest"
  elif [ -e "$dest" ]; then
    mv "$dest" "$dest.bak-$STAMP"
    echo "   ย้ายของเดิมไป $dest.bak-$STAMP"
  fi
  ln -s "$SRC" "$dest"
  echo "ok $dest -> $SRC"
}

link "$CLAUDE_DIR"
link "$AGENTS_DIR"
echo "เสร็จ — เปิด session ใหม่ของ Claude Code / Codex เพื่อโหลด skill"
