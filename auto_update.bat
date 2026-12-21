@echo off
chcp 65001 >nul
setlocal
rem 작업 스케줄러 자동 갱신용 (auto_update.sh 의 윈도우판) - 수집 -> 커밋 -> push (GitHub Pages 반영).
rem 로그는 data\auto_update.log
rem 실행 시간 상한 2시간 30분은 homewatch.watchdog 가, 중복 실행 방지는 작업 스케줄러가 맡는다.
cd /d "%~dp0"
set PYTHONUTF8=1
set LOG=data\auto_update.log
echo ==== %date% %time% 시작>> "%LOG%"
".venv\Scripts\python.exe" -m homewatch.watchdog 150 >> "%LOG%" 2>&1
if not errorlevel 1 ".venv\Scripts\python.exe" -m homewatch.publish >> "%LOG%" 2>&1
set RC=%errorlevel%
echo ==== %date% %time% 종료 (코드 %RC%)>> "%LOG%"
endlocal & exit /b %RC%
