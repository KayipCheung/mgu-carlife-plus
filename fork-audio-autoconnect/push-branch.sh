#!/usr/bin/env bash
# Push the prepared audio-autoconnect branch to KayipCheung/mgu-carlife-plus.
# Branch is based on upstream v0.4.11 (fa961dc) + both fixes, no conflicts with main (0.4.14).
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
cd "$ROOT"
BRANCH="audio-autoconnect-v0.4.11"

[ "$(git branch --show-current)" = "$BRANCH" ] || git checkout "$BRANCH"
python3 tools/check-store-build.py
node receiver/tests/session.test.js
echo "origin: $(git remote get-url origin)"
echo "About to push branch '$BRANCH' to your public GitHub fork. Press Ctrl-C to abort."
read -r -p 'Continue? [y/N] ' answer
[ "$answer" = "y" ] || [ "$answer" = "Y" ] || { echo 'aborted'; exit 1; }

git push -u origin "$BRANCH"
echo "DONE: https://github.com/KayipCheung/mgu-carlife-plus/tree/$BRANCH"
