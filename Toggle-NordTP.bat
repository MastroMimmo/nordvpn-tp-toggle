@echo off
REM Toggle-NordTP.bat
REM Double-click launcher for Toggle-NordTP.ps1
REM Bypasses PowerShell execution policy; the .ps1 self-elevates via UAC.

powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0Toggle-NordTP.ps1"
