@echo off
rem Runs the JARVIS installer. The execution-policy bypass applies to this one script only.
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0install_windows.ps1"
