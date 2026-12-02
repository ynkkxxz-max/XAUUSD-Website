@echo off
title KAIRO AI Gold Terminal - Local Server (http://localhost:8080)
cd /d "%~dp0"
powershell -NoProfile -Command "try { Invoke-WebRequest -Uri 'http://localhost:8080/api/health' -UseBasicParsing -TimeoutSec 2 | Out-Null; Start-Process 'http://localhost:8080/'; exit 0 } catch { exit 1 }"
if %errorlevel%==0 exit /b 0
start "" powershell -NoProfile -Command "Start-Sleep -Milliseconds 1100; Start-Process 'http://localhost:8080/'"
powershell -ExecutionPolicy Bypass -NoProfile -File "%~dp0kairo_server.ps1" -Port 8080
pause
