@echo off
title KAIRO AI Gold Terminal - Local Server (http://localhost:8080)
cd /d "%~dp0"
start "" powershell -NoProfile -Command "Start-Sleep -Milliseconds 900; Start-Process 'http://localhost:8080/'"
powershell -ExecutionPolicy Bypass -NoProfile -File "%~dp0kairo_server.ps1" -Port 8080
pause
