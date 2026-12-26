#!/usr/bin/env bash
# Deploy the CarLife automatic-connection Wi-Fi discovery fallback to an MGU.
# Only touches native-menu-runtime.js and carlife-auto-reconnect.js.
#
# Usage:
#   MGU_HOST=169.254.x.x MGU_SSH_KEY=$HOME/.ssh/your_key bash deploy-auto-connect.sh
# Optional:
#   MGU_SSH_USER=root (default), MGU_DIR=/var/opt/owner-carlife-native-menu
set -euo pipefail

HERE="$(cd "$(dirname "$0")" && pwd)"
SRC="$HERE/../receiver/src"
DST="${MGU_DIR:-/var/opt/owner-carlife-native-menu}"
HOST="${MGU_HOST:-}"
KEY="${MGU_SSH_KEY:-}"
USER="${MGU_SSH_USER:-root}"
FILES=(native-menu-runtime.js carlife-auto-reconnect.js)

if [ -z "$HOST" ] || [ -z "$KEY" ]; then
  echo 'Set MGU_HOST and MGU_SSH_KEY first.' >&2
  exit 2
fi

BAK="$DST/.bak_$(date -u +%Y%m%dT%H%M%SZ)"
ssh -i "$KEY" -o StrictHostKeyChecking=accept-new "$USER@$HOST" \
  "mkdir -p '$BAK' && cp -a $DST/native-menu-runtime.js $DST/carlife-auto-reconnect.js '$BAK/'"
echo "backup: $BAK"

for f in "${FILES[@]}"; do
  scp -i "$KEY" "$SRC/$f" "$USER@$HOST:$DST/$f"
done

ssh -i "$KEY" "$USER@$HOST" \
  "node --check '$DST/native-menu-runtime.js' && node --check '$DST/carlife-auto-reconnect.js' && \
   grep -n 'Wi-Fi phone discovered' '$DST/native-menu-runtime.js' && \
   grep -n 'directRetryMs = ' '$DST/carlife-auto-reconnect.js' && \
   systemctl restart carlife.service && sleep 16 && \
   systemctl is-active carlife.service && tail -8 /run/owner-carlife-wireless/menu.log"

echo "DONE (backup: $BAK)"
echo "Rollback: cp -a '$BAK/'*.js '$DST/' && systemctl restart carlife.service"
