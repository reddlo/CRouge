@echo off
rem Double-click to play the text prototype in this window (no game window opens).
rem Keep this file ASCII-only with CRLF line endings, or cmd misreads it on Chinese Windows.
rem If Godot lives elsewhere, edit the GODOT line below.
chcp 65001 >nul
title Campfire Pact - text prototype
set "GODOT=F:\Tools\Godot\Godot_v4.8-stable_win64\Godot_v4.8-stable_win64_console.exe"
if not exist "%GODOT%" goto missing
"%GODOT%" --headless --no-header --path "%~dp0." -s res://tools/tp_play.gd
echo.
pause
exit /b 0

:missing
type "%~dp0tools\godot_not_found.txt"
echo %GODOT%
echo.
pause
exit /b 1
