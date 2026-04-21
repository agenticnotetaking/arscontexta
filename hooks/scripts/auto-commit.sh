#!/bin/bash
# Ars Contexta — Auto-Commit Hook
# Commits changes after writes to keep the vault in version control.
# Runs as async PostToolUse hook on Write events.
#
# Async hooks don't reliably receive tool input — commit all pending changes.

set -e

# Change to project directory
cd "${CLAUDE_PROJECT_DIR:-$(pwd)}"

# Only run in Ars Contexta vaults
GUARD_DIR="$(cd "$(dirname "$0")" && pwd)"
"$GUARD_DIR/vaultguard.sh" || exit 0

# Check config — skip if git automation is disabled
READ_CONFIG="$(cd "$(dirname "$0")" && pwd)/read_config.sh"
if [ "$(bash "$READ_CONFIG" "git" "true")" != "true" ]; then
  exit 0
fi

# Only commit if inside a git repository
if ! git rev-parse --is-inside-work-tree &>/dev/null; then
  exit 0
fi

# Stage vault directories only — avoid accidentally committing credentials
# or sensitive files placed outside the vault's knowledge space
git add notes/ ops/ self/ inbox/ templates/ .arscontexta 2>/dev/null || true

# Check if there are staged changes
if git diff --cached --quiet 2>/dev/null; then
  exit 0
fi

# Build commit message from changed files
CHANGED_FILES=$(git diff --cached --name-only 2>/dev/null | head -5)
FILE_COUNT=$(git diff --cached --name-only 2>/dev/null | wc -l | tr -d ' ')
STATS=$(git diff --cached --stat 2>/dev/null | tail -1)

if [ "$FILE_COUNT" -eq 1 ]; then
  FILENAME=$(echo "$CHANGED_FILES" | head -1)
  MSG="Auto: $FILENAME"
else
  MSG="Auto: $FILE_COUNT files"
fi

if [ -n "$STATS" ]; then
  MSG="$MSG | $STATS"
fi

git commit -m "$MSG" --no-verify 2>/dev/null || true

exit 0
