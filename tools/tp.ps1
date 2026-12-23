# 篝火约定 · 文字版原型（给 agent 试玩，PowerShell 用）。参数同 tools/tp.sh。
$godot = $env:GODOT
if (-not $godot) { $godot = "F:\Tools\Godot\Godot_v4.8-stable_win64\Godot_v4.8-stable_win64_console.exe" }
[Console]::OutputEncoding = New-Object System.Text.UTF8Encoding $false
$env:TP_CWD = (Get-Location).Path
$proj = Split-Path -Parent $PSScriptRoot
& $godot --headless --no-header --path $proj -s "res://tools/tp_cli.gd" -- @args
exit $LASTEXITCODE
