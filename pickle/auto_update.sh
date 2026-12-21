#!/bin/bash
# 피클 VM 자동 갱신 — 수집 → 커밋 → push (GitHub Pages 반영). 맥용 auto_update.sh 의 리눅스판.
# cron 이 한국시간 09:00 / 12:00 / 15:00 / 17:30 / 21:00 에 부른다 (pickle/setup.sh --finish 가 등록).
# 로그: data/auto_update.log
set -uo pipefail
cd "$(dirname "$0")/.."
now() { TZ=KST-9 date '+%F %T'; }

# 이전 회차가 아직 돌면 이번 회차는 건너뛴다 (launchd 의 중복 방지와 같은 역할)
exec 9>/tmp/home-watch.lock
flock -n 9 || { echo "$(now) 이전 회차 실행 중 — 이번 회차 건너뜀"; exit 0; }

echo "==== $(now) 시작"
# PC 에서 고친 코드·설정(config.json 등)을 받아 온다. 데이터 파일은 이 VM 만 커밋하므로 충돌하지 않는다.
git pull --ff-only -q || echo "   ! git pull 실패 — 지금 코드로 진행"

# 워치독: 2시간 30분(회차 간격 3시간보다 짧게)을 넘기면 이번 회차를 버린다.
rc=0
timeout --kill-after=60 150m .venv/bin/python -m homewatch.pipeline || rc=$?
if [ "$rc" -ne 0 ]; then
    [ "$rc" -eq 124 ] && echo "$(now) 워치독: 150분 초과 — 이번 회차 중단, 다음 회차가 이어받는다"
    pkill -f playwright_chromiumdev_profile 2>/dev/null || true   # 남은 headless Chrome 정리
    echo "==== $(now) 종료 (코드 $rc)"
    exit "$rc"
fi

# first_seen.json 은 되돌릴 수 없는 관측 기록이라 함께 남긴다
git add data/listings.json docs/index.html data/first_seen.json
if git diff --cached --quiet; then
    echo "$(now) 변경 없음 — 커밋 생략"
else
    git commit -q -m "자동 갱신 $(TZ=KST-9 date '+%Y-%m-%d %H:%M')"
    # 그사이 PC 에서 코드를 올렸으면 그 위로 다시 얹어 push
    git push -q origin HEAD:main || { git pull --rebase -q && git push -q origin HEAD:main; }
    echo "$(now) Pages 반영 완료"
fi
echo "==== $(now) 종료 (코드 0)"
