@echo off
powershell -NoProfile -Command "Get-CimInstance Win32_Process | Where-Object { $_.Name -like 'powershell*' -and $_.CommandLine -like '*kairo_server.ps1*' } | ForEach-Object { Stop-Process -Id $_.ProcessId -Force }"
echo KAIRO Local Server stopped.
timeout /t 2 >nul
