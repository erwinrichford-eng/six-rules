#!/usr/bin/env bash
# Link six-rules into Claude Code (~/.claude/skills) and Codex (~/.agents/skills).
# Existing copies are moved to ~/.six-rules-backup/<timestamp>/ (outside the skills
# folders, so they are not loaded as a duplicate skill), never deleted.
set -euo pipefail

SRC="$(cd "$(dirname "$0")/.." && pwd)/six-rules"
CLAUDE_DIR="${CLAUDE_SKILLS_DIR:-$HOME/.claude/skills}"
AGENTS_DIR="${AGENTS_SKILLS_DIR:-$HOME/.agents/skills}"
STAMP="$(date +%Y%m%d-%H%M%S)"
BACKUP="${SIX_RULES_BACKUP_DIR:-$HOME/.six-rules-backup}/$STAMP"

[ -f "$SRC/SKILL.md" ] || { echo "!! ไม่เจอ $SRC/SKILL.md" >&2; exit 1; }

link() {
  local dir="$1" name="$2" dest="$1/six-rules"
  mkdir -p "$dir"
  if [ -L "$dest" ]; then
    rm "$dest"
  elif [ -e "$dest" ]; then
    mkdir -p "$BACKUP"
    mv "$dest" "$BACKUP/$name"
    echo "   ย้ายของเดิมไป $BACKUP/$name"
  fi
  ln -s "$SRC" "$dest"
  echo "ok $dest -> $SRC"
}

link "$CLAUDE_DIR" claude
link "$AGENTS_DIR" agents
echo "เสร็จ — เปิด session ใหม่ของ Claude Code / Codex เพื่อโหลด skill"
