@echo off
rem AxiaLab Offline Gemma Launcher: double-click to start on Windows.
rem It runs preflight.ps1 from this same folder and keeps the window open afterwards.
title Offline Gemma Launcher
cd /d "%~dp0"
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0preflight.ps1" %*
echo.
echo The launcher has stopped. If something went wrong, the reason is in the lines above.
pause
