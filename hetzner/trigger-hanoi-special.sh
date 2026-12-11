#!/bin/bash
# ฮานอยพิเศษ (4-digit) only comes from press.in.th, which 403s Hetzner, and
# GitHub's schedule runs hours late. So after the draw, push .trigger to
# huaycheck-hanoi-data (deploy key) — scrape.yml runs on that push within a
# minute from a GitHub IP that press accepts. No-op once today's special is in.
set -u
LOG=/var/log/huaycheck-hanoi.log
today=$(TZ=Asia/Bangkok date +%F)
have=$(curl -s -m 20 https://raw.githubusercontent.com/nipitphand-maker/huaycheck-hanoi-data/main/data/hanoi.json \
  | python3 -c 'import json,sys; print(json.load(sys.stdin)["draws"]["vn_hanoi_special"]["date"])' 2>/dev/null)
[ "$have" = "$today" ] && exit 0
export GIT_SSH_COMMAND="ssh -i /root/.ssh/huaycheck_hanoi_deploy -o IdentitiesOnly=yes -o StrictHostKeyChecking=accept-new"
exec 9>/tmp/huaycheck-hanoi.lock
flock -w 120 9 || exit 0
cd /root/huaycheck-hanoi-data || exit 1
git fetch -q origin main && git reset -q --hard origin/main || exit 1
date -u +%FT%TZ > .trigger
git -c user.name="hetzner-collector" -c user.email="noreply@panphondee.com" \
  commit -q -m "trigger: scrape special (hetzner)" -- .trigger \
  && git push -q origin HEAD:main \
  && echo "$(date -Is) special $have != $today -> triggered GitHub scrape" >>"$LOG"
