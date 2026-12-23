#!/usr/bin/env bash
# 篝火约定 · 文字版原型（给 agent 试玩，Git Bash 用）。一次一条命令，进度存在存档文件里。
#   tools/tp.sh new     <存档> [种子] [--memory <记忆文件>]
#   tools/tp.sh look    <存档>
#   tools/tp.sh choose  <存档> <编号>
#   tools/tp.sh skip    <存档>      一路按继续到下一个要选的地方
#   tools/tp.sh journal <存档>
#   tools/tp.sh export  <存档> <输出.md>
#   tools/tp.sh forget  [--memory <记忆文件>]
# 全程 headless，不开窗口。Godot 路径可用环境变量 GODOT 覆盖（要 console 版）。
GODOT="${GODOT:-F:/Tools/Godot/Godot_v4.8-stable_win64/Godot_v4.8-stable_win64_console.exe}"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
export TP_CWD="$(pwd -W 2>/dev/null || pwd)"
exec "$GODOT" --headless --no-header --path "$ROOT" -s res://tools/tp_cli.gd -- "$@"
