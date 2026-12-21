"""auto_update.bat 용 워치독 (auto_update.sh 의 MAX_RUN_SEC 루프에 해당).

파이프라인이 상한(분)을 넘기면 이번 회차를 버리고 프로세스 트리(Playwright 드라이버·
headless Chrome 포함)를 통째로 끊는다. 윈도우 작업 스케줄러의 실행 시간 제한/중지는
바깥 conhost 만 죽이고 python·Chrome 을 고아로 남기므로 여기서 직접 처리한다.

    python -m homewatch.watchdog 150
"""
import subprocess
import sys


def main():
    limit_min = int(sys.argv[1]) if len(sys.argv) > 1 else 150
    p = subprocess.Popen([sys.executable, "-m", "homewatch.pipeline"])
    try:
        sys.exit(p.wait(timeout=limit_min * 60))
    except subprocess.TimeoutExpired:
        print(f"워치독: 실행 {limit_min}분 초과 — 이번 회차 중단, 다음 회차가 이어받는다", flush=True)
        subprocess.run(["taskkill", "/T", "/F", "/PID", str(p.pid)], capture_output=True)
        sys.exit(1)


if __name__ == "__main__":
    main()
