@echo off
start "" /min /wait powershell.exe -NoProfile -STA -ExecutionPolicy Bypass -File "%~dp0GenerateSoftwareListWinGet.ps1"
if errorlevel 1 pause