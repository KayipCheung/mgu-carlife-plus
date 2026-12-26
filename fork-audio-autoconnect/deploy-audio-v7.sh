#!/usr/bin/env bash
# Deploy the CarLife audio-route v7 factory-bridge.so to an MGU head unit.
# Only touches the bridge .so and install-state.json; backs up first.
#
# Usage:
#   MGU_HOST=169.254.x.x MGU_SSH_KEY=$HOME/.ssh/your_key bash deploy-audio-v7.sh
# Optional:
#   MGU_SSH_USER=root (default), MGU_SO=..., MGU_STATE=..., MGU_BACKUP=...
set -euo pipefail

HERE="$(cd "$(dirname "$0")" && pwd)"
SO_LOCAL="$HERE/../receiver/prebuilt/payload/factory-bridge.so"
SO_REMOTE="${MGU_SO:-/var/opt/owner-carlife-native-menu/factory-bridge.so}"
STATE="${MGU_STATE:-/var/opt/jackiez-carlife-receiver/install-state.json}"
BACKUP="${MGU_BACKUP:-/var/opt/carlife-on-cluster/backups/pre-audio-claim-v7}"
HOST="${MGU_HOST:-}"
KEY="${MGU_SSH_KEY:-}"
USER="${MGU_SSH_USER:-root}"

if [ -z "$HOST" ] || [ -z "$KEY" ]; then
  echo 'Set MGU_HOST and MGU_SSH_KEY first.' >&2
  exit 2
fi
[ -f "$SO_LOCAL" ] || { echo "Missing $SO_LOCAL" >&2; exit 2; }

SHA="$(sha256sum "$SO_LOCAL" | cut -d' ' -f1)"
echo "local v7 so sha256=$SHA"

ssh -i "$KEY" -o StrictHostKeyChecking=accept-new "$USER@$HOST" \
  "mkdir -p '$BACKUP' && cp -a '$SO_REMOTE' '$BACKUP/factory-bridge.so' && cp -a '$STATE' '$BACKUP/install-state.json'"

scp -i "$KEY" "$SO_LOCAL" "$USER@$HOST:$SO_REMOTE.new"
REMOTE_SHA="$(ssh -i "$KEY" "$USER@$HOST" "chmod 644 '$SO_REMOTE.new' && sha256sum '$SO_REMOTE.new' | cut -d' ' -f1")"
[ "$REMOTE_SHA" = "$SHA" ] || { echo "SHA_MISMATCH remote=$REMOTE_SHA local=$SHA" >&2; exit 3; }

ssh -i "$KEY" "$USER@$HOST" \
  "mv -f '$SO_REMOTE.new' '$SO_REMOTE' && \
   /usr/bin/node -e 'const fs=require(\"fs\");const p=\"$STATE\";const s=JSON.parse(fs.readFileSync(p,\"utf8\"));const f=s.files.find(x=>x.path===\"$SO_REMOTE\");if(!f)throw Error(\"entry missing\");f.installed=\"$SHA\";fs.writeFileSync(p,JSON.stringify(s));console.log(\"state synced:\",f.installed);' && \
   systemctl daemon-reload && systemctl restart carlife.service && sleep 3 && \
   systemctl is-active carlife.service && \
   tr '\0' '\n' < /proc/\$(pidof carlife)/environ | grep -E 'LD_PRELOAD|CARLIFE_TAP_FIFO' || true"

echo "DONE sha=$SHA (backup: $BACKUP)"
echo "Rollback: cp -a '$BACKUP/factory-bridge.so' '$SO_REMOTE' && cp -a '$BACKUP/install-state.json' '$STATE' && systemctl restart carlife.service"
