@echo off
rem 篝火约定 · 文字版原型。双击运行，在这个窗口里玩（不开游戏窗口）。
rem Godot 装在别处时，改下面 GODOT 这一行。
chcp 65001 >nul
title 篝火约定 · 文字版
set "GODOT=F:\Tools\Godot\Godot_v4.8-stable_win64\Godot_v4.8-stable_win64_console.exe"
if not exist "%GODOT%" (
  type "%~dp0tools\godot_not_found.txt"
  echo %GODOT%
  echo.
  pause
  exit /b 1
)
"%GODOT%" --headless --no-header --path "%~dp0." -s res://tools/tp_play.gd
