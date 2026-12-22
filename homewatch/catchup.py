"""로그인 때 빠진 수집 따라잡기 — PC 가 재부팅된 뒤 로그인 전이라 건너뛴 회차를 메운다.

마지막 수집(data/listings.json 의 generated_at)이 3시간 넘게 지났으면
작업 스케줄러의 home-watch 작업을 한 번 실행한다. 직접 수집하지 않고 그 작업을 부르므로
중복 실행 방지·시간 상한·커밋/push 는 평소 회차와 똑같이 적용된다.

    pythonw -m homewatch.catchup --wait 180     로그인 직후(네트워크가 붙을 때까지 3분 대기)
    python  -m homewatch.catchup --dry-run      판단만 하고 실행은 하지 않음

기록은 data/catchup.log
"""
from __future__ import annotations

import argparse
import datetime as dt
import re
import subprocess
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
TASK = "home-watch"
MAX_AGE_HOURS = 3.0
NO_WINDOW = getattr(subprocess, "CREATE_NO_WINDOW", 0)


def last_collected(path: Path) -> dt.datetime | None:
    """generated_at 은 파일 맨 앞에 있다 — 20MB 를 다 읽지 않는다."""
    try:
        with path.open("rb") as f:
            head = f.read(300).decode("utf-8", "ignore")
        m = re.search(r'"generated_at":\s*"(\d{4}-\d\d-\d\d \d\d:\d\d)', head)
        return dt.datetime.strptime(m.group(1), "%Y-%m-%d %H:%M") if m else None
    except (OSError, ValueError):
        return None


def should_run(last: dt.datetime | None, now: dt.datetime,
               max_age_hours: float = MAX_AGE_HOURS) -> tuple[bool, str]:
    if last is None:
        return True, "마지막 수집 시각을 알 수 없음"
    hours = (now - last).total_seconds() / 3600
    when = f"마지막 수집 {last:%m-%d %H:%M} ({hours:.1f}시간 전)"
    return hours > max_age_hours, when


def log(msg: str) -> None:
    line = f"{dt.datetime.now():%Y-%m-%d %H:%M:%S} {msg}"
    with (ROOT / "data" / "catchup.log").open("a", encoding="utf-8") as f:
        f.write(line + "\n")
    try:
        print(line, flush=True)
    except (AttributeError, OSError, UnicodeEncodeError):
        pass        # pythonw 에는 표준출력이 없다


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--wait", type=int, default=0, help="판단하기 전에 기다릴 초")
    ap.add_argument("--dry-run", action="store_true")
    args = ap.parse_args()
    time.sleep(args.wait)

    run, why = should_run(last_collected(ROOT / "data" / "listings.json"), dt.datetime.now())
    if not run:
        log(f"건너뜀 — {why}")
        return 0
    if args.dry_run:
        log(f"(시험) 실행 대상 — {why}")
        return 0
    # 이미 도는 중이면 작업 설정(IgnoreNew)이 새 실행을 무시한다
    r = subprocess.run(["schtasks", "/run", "/tn", TASK], capture_output=True, creationflags=NO_WINDOW)
    log(f"{'수집 시작 요청' if r.returncode == 0 else f'실행 실패(코드 {r.returncode})'} — {why}")
    return r.returncode


if __name__ == "__main__":
    raise SystemExit(main())
