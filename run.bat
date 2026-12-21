@echo off
chcp 65001 >nul
setlocal
rem 수동 실행: 매물 수집 -> 평점 -> 대시보드 생성 후 브라우저로 연다. (run.sh 의 윈도우판)
rem   run.bat                  전체 수집 (30분 안팎, 같은 날 재실행은 캐시로 몇 분)
rem   run.bat --skip-articles  재수집 없이 평점/대시보드만 재생성
cd /d "%~dp0"
set PYTHONUTF8=1
echo [home-watch] 수집 시작 %date% %time%
".venv\Scripts\python.exe" -m homewatch.pipeline %*
if errorlevel 1 (
  echo [home-watch] 실패 - 위 메시지를 확인하세요.
  pause
  exit /b 1
)
start "" "%~dp0docs\index.html"
endlocal
