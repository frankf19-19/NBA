#!/usr/bin/env bash
# 臨場循環(GitHub 排程常延遲或被略過,所以改成一次跑約 5.7 小時、每 10 分鐘檢查一次):
# 1) 抓 NBA 官方最新傷兵報告;2) 有比賽將開打且預測過舊時,快速重算(NBA_FAST_REFRESH=1)並提交。
set -u
END=$(( $(date +%s) + ${LOOP_MINUTES:-340}*60 ))
git config user.name "neartip-bot"; git config user.email "actions@users.noreply.github.com"
# 排程保險:GitHub 的定時排程曾整個停擺(2026-12-08 起 8 天沒有任何排程執行),所以這個循環兼任看門狗
age_min(){ # $1 = ISO 時間 → 距今幾分鐘(讀不到回 99999)
  local t; t=$(date -u -d "$1" +%s 2>/dev/null) || { echo 99999; return; }; echo $(( ( $(date -u +%s) - t ) / 60 )); }
last_run(){ gh api "repos/$GITHUB_REPOSITORY/actions/$1&per_page=1" --jq '.workflow_runs[0].created_at // ""' 2>/dev/null; }
watchdog_calib(){ # 完整校準超過 7 小時沒跑就補跑
  local a; a=$(age_min "$(last_run 'workflows/calib.yml/runs?x=1')"); if [ "$a" -gt 420 ]; then echo "看門狗:校準已 $a 分鐘沒跑,補跑"; gh workflow run calib.yml -R "$GITHUB_REPOSITORY" || true; fi; }
calib_running(){ gh api "repos/$GITHUB_REPOSITORY/actions/workflows/calib.yml/runs?status=in_progress&per_page=1" --jq '.total_count' 2>/dev/null || echo 0; }
push_it(){ # $1 = 訊息
  git diff --cached --quiet && return 0
  git commit -qm "$1"
  for i in 1 2 3; do
    if git pull -q --rebase origin main; then git push -q && return 0; else git rebase --abort 2>/dev/null; fi
    sleep 7
  done
  echo "提交失敗(與其他排程衝突),下一輪再試"; git reset -q --hard origin/main
}
while [ "$(date +%s)" -lt "$END" ]; do
  git fetch -q origin main && git reset -q --hard origin/main
  watchdog_calib
  node scripts/injury-latest.cjs
  git add injury-latest.json 2>/dev/null; push_it "官方傷兵報告更新 $(date -u +%FT%H:%MZ)"
  if [ "$(node scripts/near-tip-due.cjs)" = "1" ]; then
    if [ "$(calib_running)" != "0" ]; then echo "完整校準執行中,這輪跳過重算";
    else
      NBA_FAST_REFRESH=1 timeout 15m node scripts/calib.js > /tmp/calib.log 2>&1; echo "重算結束 code=$?"; tail -5 /tmp/calib.log
      node scripts/widget-feed.cjs
      git add -A calib.json pdb.json margin-model.json quality-model.json robust-shadow.json availability-shadow.json bin-shadow.json forecast-audit.json pregame-timing-audit.json role-study-audit.json model-guard.json player-model.json player-tune.json widget-feed.json seed injury-latest.json 2>/dev/null
      git add -u; push_it "臨場重算(開打前) $(date -u +%FT%H:%MZ)"
    fi
  fi
  sleep 600
done
# 循環結束:如果定時排程已超過 10 小時沒有觸發任何工作,代表排程又停了,自己接力啟動下一輪
SA=$(age_min "$(last_run 'runs?event=schedule')")
if [ "$SA" -gt 600 ]; then echo "看門狗:定時排程已 $SA 分鐘沒觸發,接力啟動下一輪"; gh workflow run near-tip.yml -R "$GITHUB_REPOSITORY" || true; fi
