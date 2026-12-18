@echo off
powershell.exe -NoProfile -File "%~dp0ptpmud-desktop\scripts\start-app.ps1"
if errorlevel 1 pause
