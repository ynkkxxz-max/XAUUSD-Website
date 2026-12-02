Set shell = CreateObject("WScript.Shell")
Set fso = CreateObject("Scripting.FileSystemObject")
dir = fso.GetParentFolderName(WScript.ScriptFullName)
shell.Run "powershell -NoProfile -Command ""try { Invoke-WebRequest -Uri 'http://localhost:8080/api/health' -UseBasicParsing -TimeoutSec 2 | Out-Null } catch { Start-Process powershell -ArgumentList '-ExecutionPolicy Bypass -NoProfile -WindowStyle Hidden -File """"" & dir & "\kairo_server.ps1"""" -Port 8080' -WindowStyle Hidden; Start-Sleep -Milliseconds 1200 }; Start-Process 'http://localhost:8080/'""", 0, False
