@echo off
start "" /min /wait powershell.exe -NoProfile -STA -ExecutionPolicy Bypass -File "%~dp0GenerateSoftwareListHTML.ps1"
if errorlevel 1 pause