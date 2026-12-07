@echo off
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0tools\jugar_mfa.ps1"
if errorlevel 1 pause
