#!/bin/bash
# 피클 VM 첫 설정. 저장소는 https 로 얕게 받아 둔 상태에서 실행한다:
#   git clone --depth 1 https://github.com/munbakcha/home-watch.git ~/home-watch
#   bash ~/home-watch/pickle/setup.sh            1단계: 설치 → 네이버 접속 시험 → push 용 배포 키 (공개키 출력)
#   bash ~/home-watch/pickle/setup.sh --finish   2단계: 방장이 공개키를 GitHub 에 등록한 뒤 → push 권한 확인 → 정기 실행 등록 → 첫 회차
set -euo pipefail
cd "$(dirname "$0")/.."
REPO=munbakcha/home-watch
KEY="$HOME/.ssh/home_watch_deploy"
HOST_ALIAS=github-home-watch          # 22번이 막힌 VM 이라 ssh.github.com:443 으로 간다
SLOTS_KST="09:00 12:00 15:00 17:30 21:00"

if [ "${1:-}" != "--finish" ]; then
    echo "== 0) VM 정보: $( . /etc/os-release 2>/dev/null && echo "$PRETTY_NAME" ) $(uname -m), uid $(id -u)"
    echo "== 1) 파이썬 가상환경 + 패키지"
    python3 -m venv .venv || { echo "   python3-venv 가 없으면: sudo apt-get install -y python3-venv"; exit 1; }
    .venv/bin/pip install -q --disable-pip-version-check -r requirements.txt

    echo "== 2) 브라우저"
    if command -v google-chrome >/dev/null 2>&1 || [ -x /opt/google/chrome/chrome ]; then
        echo "   Google Chrome 있음"
    elif { [ "$(id -u)" = 0 ] || sudo -n true 2>/dev/null; } \
            && .venv/bin/python -m playwright install --with-deps chrome; then
        echo "   Google Chrome 설치함"
    else
        # 관리자(root) 권한이 없는 VM — Chrome(.deb) 대신 Playwright 내장 Chromium 을 사용자 폴더에 받는다.
        # 수집기(finland._launch)가 Chrome 이 없으면 자동으로 이것을 쓴다.
        echo "   관리자 권한 없음 → Playwright 내장 Chromium 으로 대신 (사용자 폴더에 설치)"
        .venv/bin/python -m playwright install chromium
    fi

    echo "== 3) 네이버 fin.land 접속 시험"
    .venv/bin/python pickle/smoke_test.py

    echo "== 4) push 용 배포 키 (이 저장소 전용, 비밀키는 VM 밖으로 나가지 않는다)"
    mkdir -p "$HOME/.ssh" && chmod 700 "$HOME/.ssh"
    [ -f "$KEY" ] || ssh-keygen -t ed25519 -N "" -C "pickle-home-watch" -f "$KEY" -q
    # GitHub 호스트 키는 https 로 api.github.com/meta 에서 받아 등록 (처음 접속 때 묻지 않게)
    if ! grep -q '^\[ssh.github.com\]:443 ' "$HOME/.ssh/known_hosts" 2>/dev/null; then
        curl -fsS https://api.github.com/meta | .venv/bin/python -c \
            'import json,sys; [print("[ssh.github.com]:443", k) for k in json.load(sys.stdin)["ssh_keys"]]' \
            >> "$HOME/.ssh/known_hosts"
    fi
    if ! grep -q "^Host $HOST_ALIAS\$" "$HOME/.ssh/config" 2>/dev/null; then
        printf '\nHost %s\n  HostName ssh.github.com\n  Port 443\n  User git\n  IdentityFile %s\n  IdentitiesOnly yes\n' \
            "$HOST_ALIAS" "$KEY" >> "$HOME/.ssh/config"
        chmod 600 "$HOME/.ssh/config"
    fi
    git remote set-url --push origin "git@$HOST_ALIAS:$REPO.git"

    echo
    echo "================ 방장에게 전달할 공개키 ================"
    cat "$KEY.pub"
    echo "========================================================"
    echo "GitHub → $REPO → Settings → Deploy keys → Add deploy key"
    echo "에 위 한 줄을 붙이고 'Allow write access' 를 켠 뒤, 다음을 실행:"
    echo "   bash $(pwd)/pickle/setup.sh --finish"
    exit 0
fi

echo "== 5) push 권한 확인"
git push --dry-run origin HEAD:main >/dev/null 2>&1 || {
    echo "   ✗ push 불가 — 배포 키 등록과 'Allow write access' 체크를 확인하세요."; exit 1; }
echo "   ✓ push 가능"
git config user.name  "pickle (home-watch)"
git config user.email "home-watch@pickle.local"

echo "== 6) 정기 실행 등록 (한국시간 $SLOTS_KST)"
CMD="cd $(pwd) && bash pickle/auto_update.sh >> data/auto_update.log 2>&1"
if command -v crontab >/dev/null 2>&1; then
    {
        crontab -l 2>/dev/null | grep -v 'pickle/auto_update.sh' || true
        for t in $SLOTS_KST; do
            # VM 시간대가 UTC 여도 한국시간 회차에 맞도록 VM 현지 시각으로 바꿔 적는다 (KST-9: 시간대 DB 없이도 동작, 한국은 서머타임 없음)
            date -d "TZ=\"KST-9\" $t" '+%M %H * * * '"$CMD"
        done
    } | crontab -
    crontab -l | grep 'pickle/auto_update.sh'
    pgrep -x cron >/dev/null 2>&1 || pgrep -x crond >/dev/null 2>&1 || \
        echo "   ! cron 데몬이 안 떠 있음 — 피클의 예약 기능으로 위 시각마다 '$CMD' 를 실행하도록 걸어 주세요."
else
    echo "   ! crontab 없음 — 피클의 예약 기능으로 한국시간 $SLOTS_KST 마다 다음을 실행하도록 걸어 주세요:"
    echo "     $CMD"
fi

echo "== 7) 첫 회차를 지금 백그라운드로 시작 (40분 안팎, 로그: data/auto_update.log)"
nohup bash -c "$CMD" >/dev/null 2>&1 &
echo "   시작함. 끝나면 로그 끝에 'Pages 반영 완료' 또는 '변경 없음' 이 찍힙니다."
