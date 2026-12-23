@echo off
setlocal DisableDelayedExpansion
"%~dp0Game.exe" --path "%~dp0." res://visual/main.tscn %*
