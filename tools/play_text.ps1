# 篝火约定 · 文字版（PowerShell 用）。每条命令执行完就退出，进度存在存档文件里。
#   powershell -NoProfile -ExecutionPolicy Bypass -File tools/play_text.ps1 new    <存档> [种子]
#   powershell -NoProfile -ExecutionPolicy Bypass -File tools/play_text.ps1 look   <存档>
#   powershell -NoProfile -ExecutionPolicy Bypass -File tools/play_text.ps1 choose <存档> <编号>
#   powershell -NoProfile -ExecutionPolicy Bypass -File tools/play_text.ps1 export <存档> <输出文件>
# 存档里只有种子和选项编号，不含剧情或数值；但请不要打开或修改它，用 look 看当前画面。
# Godot 路径可用环境变量 GODOT 覆盖（需 console 版 exe）。
$godot = $env:GODOT
if (-not $godot) { $godot = "F:\Tools\Godot\Godot_v4.8-stable_win64\Godot_v4.8-stable_win64_console.exe" }
if ([Console]::IsOutputRedirected) { [Console]::OutputEncoding = New-Object System.Text.UTF8Encoding $false }
if (-not (Test-Path $godot)) {
    [Console]::Error.WriteLine("找不到 Godot：$godot（可设置环境变量 GODOT 指向 Godot 4.8 的 console 版 exe）")
    exit 2
}
$proj = Split-Path -Parent $PSScriptRoot
$out = [System.IO.Path]::GetTempFileName()
$argv = @($args)
# 存档与导出路径转成绝对路径。
function Resolve-Abs([string]$p) { if ([System.IO.Path]::IsPathRooted($p)) { return $p } return [System.IO.Path]::GetFullPath((Join-Path (Get-Location).Path $p)) }
if ($argv.Count -ge 2) { $argv[1] = Resolve-Abs $argv[1] }
if ($argv.Count -ge 3 -and $argv[0] -eq "export") { $argv[2] = Resolve-Abs $argv[2] }
& $godot --headless --quiet --path $proj -s "res://tools/play_text.gd" -- $out @argv 2>$null
$code = $LASTEXITCODE
$text = [System.IO.File]::ReadAllText($out, [System.Text.Encoding]::UTF8)
Remove-Item -Force -ErrorAction SilentlyContinue $out
[Console]::Out.Write($text)
exit $code
