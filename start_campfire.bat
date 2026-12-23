@echo off
rem Double-click to start the CRouge campfire-pact prototype (Godot 4.8 standard, not .NET).
rem If Godot lives elsewhere, edit the GODOT line below.
set "GODOT=F:\Tools\Godot\Godot_v4.8-stable_win64\Godot_v4.8-stable_win64.exe"
if not exist "%GODOT%" (
  chcp 65001 >nul
  type "%~dp0tools\godot_not_found.txt"
  echo %GODOT%
  echo.
  pause
  exit /b 1
)
start "" "%GODOT%" --path "%~dp0."
