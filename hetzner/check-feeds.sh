#!/bin/bash
# Daily freshness check of the JSON feeds exactly as the HuayCheck app fetches
# them (raw.githubusercontent.com). Telegram alert on anything stale; Monday
# also sends an all-OK heartbeat so silence means "fine", not "monitor dead".
#   check-feeds.sh            alert only on problems (+ Monday heartbeat)
#   check-feeds.sh --report   always print the report (no Telegram)
set -u
report=$(python3 - <<'EOF'
import json, urllib.request
from datetime import datetime, timedelta, timezone
today = datetime.now(timezone(timedelta(hours=7))).date()
RAW = "https://raw.githubusercontent.com/"
def get(path):
    with urllib.request.urlopen(RAW + path, timeout=30) as r:
        return json.load(r)
def age(iso):
    return (today - datetime.strptime(iso[:10], "%Y-%m-%d").date()).days
# (label, path, date extractor, max age in days)
checks = [
    ("หวยไทย", "nipitphand-maker/huaycheck-data/main/data/thai-latest.json", lambda d: d["drawDate"], 17),
    ("ลาว", "nipitphand-maker/huaycheck-lao-data/main/data/lao.json", lambda d: d["draws"]["lao_pattana"]["date"], 4),
    ("ฮานอยพิเศษ", "nipitphand-maker/huaycheck-hanoi-data/main/data/hanoi.json", lambda d: d["draws"]["vn_hanoi_special"]["date"], 1),
    ("ฮานอย VIP", "nipitphand-maker/huaycheck-hanoi-data/main/data/hanoi.json", lambda d: d["draws"]["vn_hanoi_vip"]["date"], 1),
    ("ฮานอยปกติ (XSMB)", "khiemdoan/vietnam-lottery-xsmb-analysis/main/data/xsmb.json", lambda d: d[-1]["date"], 2),  # upstream commits ~09:30-11:45 ICT, near our 12:00 check
]
bad, lines = 0, []
for label, path, pick, max_age in checks:
    try:
        d = pick(get(path))
        a = age(d)
        ok = 0 <= a <= max_age
        lines.append(f"{'✅' if ok else '❌'} {label}: {d[:10]} ({a} วัน)")
    except Exception as e:
        ok = False
        lines.append(f"❌ {label}: อ่านไม่ได้ ({str(e)[:60]})")
    bad += not ok
print(("BAD" if bad else "OK") + "\n" + "\n".join(lines))
EOF
)
[ "${1:-}" = "--report" ] && { echo "$report"; exit 0; }
status=$(echo "$report" | head -1)
if [ "$status" = "BAD" ] || [ "$(TZ=Asia/Bangkok date +%u)" = "1" ]; then
  set -a; . /root/youtube-bot/.env; set +a
  title=$([ "$status" = "BAD" ] && echo "🚨 HuayCheck feeds stale" || echo "🟢 HuayCheck feeds weekly OK")
  curl -s -m 20 "https://api.telegram.org/bot$TELEGRAM_BOT_TOKEN/sendMessage" -d chat_id="$TELEGRAM_CHAT_ID" \
    --data-urlencode text="$title
$(echo "$report" | tail -n +2)" >/dev/null
fi
