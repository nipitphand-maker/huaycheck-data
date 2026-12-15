#!/bin/bash
# Runs on Hetzner from cron (every minute in the draw window). Replaces the
# GitHub schedule as the primary collector: GitHub ran its */5 cron about once
# per draw day, often hours late, so data/thai-latest.json went stale.
#
#   collect-thai-results.sh          collect + push if the result changed
#   collect-thai-results.sh --check  alert on Telegram if today's draw is missing
set -u
REPO=/root/huaycheck-data
LOG=/var/log/huaycheck-results.log
export GIT_SSH_COMMAND="ssh -i /root/.ssh/huaycheck_data_deploy -o IdentitiesOnly=yes -o StrictHostKeyChecking=accept-new"

alert() {
  set -a; . /root/youtube-bot/.env; set +a
  curl -s -m 20 "https://api.telegram.org/bot$TELEGRAM_BOT_TOKEN/sendMessage" \
    -d chat_id="$TELEGRAM_CHAT_ID" --data-urlencode text="🎫 HuayCheck results: $1" >/dev/null
}

exec 9>/tmp/huaycheck-results.lock
flock -n 9 || exit 0 # previous run still going
cd "$REPO" || exit 1
# This checkout is a mirror — never edit by hand, it is reset every run.
git fetch -q origin main && git reset -q --hard origin/main || { echo "$(date -Is) fetch failed" >>"$LOG"; exit 1; }

today=$(TZ=Asia/Bangkok date +%F)
if [ "${1:-}" = "--check" ]; then
  # GLO moves these draws (16 Jan→17, 1 May→2, 1 Jan→30 Dec): no draw on the nominal day.
  case "${today:5}" in 01-16|05-01|01-01) exit 0 ;; esac
  # One-off GLO moves (royal cremation 16 Dec 2569 → 17; checked by their own cron lines).
  case "$today" in 2026-12-16) exit 0 ;; esac
  got=$(node -e "console.log(require('./data/thai-latest.json').drawDate)")
  [ "$got" = "$today" ] || alert "no verified result for $today yet (latest file: $got). App falls back to on-device scraping."
  exit 0
fi

out=$(timeout 50 node thai-results.mjs 2>&1); rc=$?
echo "$(date -Is) rc=$rc $out" | tail -c 400 >>"$LOG"
[ $rc -eq 0 ] || exit $rc
git diff --quiet -- data/thai-latest.json && exit 0

git -c user.name="hetzner-collector" -c user.email="noreply@panphondee.com" \
  commit -q -m "Update verified Thai result ($(date -u +%Y-%m-%dT%H:%MZ), hetzner)" -- data/thai-latest.json
for attempt in 1 2 3; do
  git push -q origin HEAD:main && { echo "$(date -Is) pushed" >>"$LOG"; exit 0; }
  git pull -q --rebase origin main
done
echo "$(date -Is) push failed" >>"$LOG"
alert "push failed — check $LOG"
exit 1
