#!/bin/bash
# Hetzner cron collector for the Lao / Hanoi feeds (same reason as
# collect-thai-results.sh: GitHub ran their schedules 7-9 h late).
#   collect-foreign.sh lao|hanoi
# GitHub workflows stay as a late backup; they find nothing to change.
set -u
case "${1:-}" in
  lao)   REPO=/root/huaycheck-lao-data;   FILE=data/lao.json;   TIMEOUT=120 ;;
  hanoi) REPO=/root/huaycheck-hanoi-data; FILE=data/hanoi.json; TIMEOUT=240 ;;
  *) echo "usage: $0 lao|hanoi" >&2; exit 2 ;;
esac
LOG=/var/log/huaycheck-$1.log
export GIT_SSH_COMMAND="ssh -i /root/.ssh/huaycheck_$1_deploy -o IdentitiesOnly=yes -o StrictHostKeyChecking=accept-new"

exec 9>"/tmp/huaycheck-$1.lock"
flock -n 9 || exit 0
cd "$REPO" || exit 1
git fetch -q origin main && git reset -q --hard origin/main || { echo "$(date -Is) fetch failed" >>"$LOG"; exit 1; }

out=$(timeout "$TIMEOUT" python3 scrape.py 2>&1 >/dev/null); rc=$?
echo "$(date -Is) rc=$rc $(echo "$out" | tail -2 | tr '\n' ' ')" | cut -c1-400 >>"$LOG"

# generatedAt changes every run — only commit when the draws themselves changed.
python3 - "$FILE" <<'EOF' && exit 0
import json, subprocess, sys
f = sys.argv[1]
new = json.load(open(f))
try:
    old = json.loads(subprocess.check_output(["git", "show", f"HEAD:{f}"]))
except Exception:
    sys.exit(1)
drop = lambda d: {k: v for k, v in d.items() if k != "generatedAt"}
sys.exit(0 if drop(new) == drop(old) else 1)
EOF

git -c user.name="hetzner-collector" -c user.email="noreply@panphondee.com" \
  commit -q -m "data: $1 results $(date -u +%Y-%m-%dT%H:%MZ) (hetzner)" -- "$FILE"
for attempt in 1 2 3; do
  git push -q origin HEAD:main && { echo "$(date -Is) pushed" >>"$LOG"; exit 0; }
  git pull -q --rebase origin main
done
echo "$(date -Is) push failed" >>"$LOG"
exit 1
