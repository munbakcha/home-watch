"""수집 결과를 커밋·push 해 GitHub Pages 에 반영 (auto_update.sh 뒷부분의 윈도우판).

auto_update.bat 이 수집에 성공한 회차 뒤에 저장소 루트에서 부른다:
    python -m homewatch.publish
"""
import subprocess
import sys
import time

# first_seen.json 은 되돌릴 수 없는 관측 기록이라 함께 남긴다
FILES = ["data/listings.json", "docs/index.html", "data/first_seen.json"]


def git(*args, check=True):
    return subprocess.run(["git", *args], check=check)


def main():
    git("add", *FILES)
    if git("diff", "--cached", "--quiet", check=False).returncode == 0:
        print(f"{time.strftime('%F %T')} 변경 없음 — 커밋 생략", flush=True)
        return
    git("commit", "-q", "-m", f"자동 갱신 {time.strftime('%Y-%m-%d %H:%M')}")
    if git("push", "-q", "origin", "HEAD:main", check=False).returncode != 0:
        # 그사이 다른 곳에서 코드를 올렸으면 그 위로 다시 얹어 push
        git("pull", "--rebase", "-q")
        git("push", "-q", "origin", "HEAD:main")
    print(f"{time.strftime('%F %T')} Pages 반영 완료", flush=True)


if __name__ == "__main__":
    try:
        main()
    except subprocess.CalledProcessError as e:
        print(f"{time.strftime('%F %T')} ! push 실패: {e}", flush=True)
        sys.exit(1)
