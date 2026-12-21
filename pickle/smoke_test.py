"""피클 VM 에서 네이버 fin.land 가 열리는지 1분 시험 (pickle/setup.sh 가 부른다).

로컬 Chrome 으로 fin.land 홈을 열고, 강남구 역삼동 매매 매물 한 페이지를 받아 본다.
막히면(봇 감지 404·403, 홈 로드 실패) 이 VM 으로는 수집할 수 없다.
"""
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT))

from homewatch.finland import PERMANENT_LAUNCH_ERRORS, FinLandClient  # noqa: E402

YEOKSAM = "1168010100"   # 서울 강남구 역삼동 법정동 코드
DEAL = {"dealPrice": {"min": 800000000, "max": 1400000000}}


def main():
    tmp = Path(tempfile.mkdtemp(prefix="hw_smoke_"))
    try:
        with FinLandClient(tmp / "finland.json", ttl_hours=0) as fin:
            print(f"   fin.land 홈 열림: {fin._page.url}", flush=True)
            rows = fin.articles(YEOKSAM, "A1", DEAL)
    except Exception as e:
        print(f"   ✗ 실패 — {type(e).__name__}: {e}", flush=True)
        if any(k in str(e) for k in PERMANENT_LAUNCH_ERRORS):
            print("   → 브라우저를 띄우지 못함 (설치 또는 시스템 라이브러리 문제). 위 메시지 전체를 방장에게 전달", flush=True)
        else:
            print("   → 브라우저는 떴지만 네이버 접속이 막힘 — 이 VM 으로는 수집 불가 (이 PC 에서 계속)", flush=True)
        sys.exit(1)
    print(f"   ✓ 통과 — 역삼동 매매 {len(rows)}건 받음", flush=True)


if __name__ == "__main__":
    main()
