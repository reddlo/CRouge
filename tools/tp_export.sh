#!/usr/bin/env bash
# 导出一份给 agent 试玩的干净副本到仓库外的文件夹：只有运行所需的文件。
# 不含 .git、设计文档、测试、报告和检查工具；对白和规则数据打乱成 .pack，脚本去掉注释。
#   tools/tp_export.sh <目标文件夹>
# 副本里：tools/tp.sh（一次一条命令）、start_text_prototype.bat（双击在窗口里玩）。全程 headless。
set -e
GODOT="${GODOT:-F:/Tools/Godot/Godot_v4.8-stable_win64/Godot_v4.8-stable_win64_console.exe}"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
DEST="$1"
[ -n "$DEST" ] || { echo "用法：tools/tp_export.sh <目标文件夹>"; exit 2; }
DEST_ABS="$(mkdir -p "$DEST" && cd "$DEST" && pwd)"
case "$DEST_ABS/" in "$ROOT"/*) echo "目标文件夹必须在仓库外：$DEST_ABS"; exit 2;; esac
if [ -n "$(ls -A "$DEST_ABS")" ]; then echo "目标文件夹不是空的：$DEST_ABS"; exit 2; fi
mkdir -p "$DEST_ABS/scripts/tp" "$DEST_ABS/tools" "$DEST_ABS/data/tp"
cat > "$DEST_ABS/project.godot" <<'P'
config_version=5

[application]

config/name="Campfire Pact (text)"
config/features=PackedStringArray("4.8")
P
# 去掉整行注释（## 说明和 # 注释），其余原样。
strip() { sed -E '/^[[:space:]]*#/d' "$1" > "$2"; }
for f in "$ROOT"/scripts/tp/*.gd; do strip "$f" "$DEST_ABS/scripts/tp/$(basename "$f")"; done
for f in tp_play.gd tp_cli.gd; do strip "$ROOT/tools/$f" "$DEST_ABS/tools/$f"; done
cp "$ROOT/tools/tp.sh" "$ROOT/tools/godot_not_found.txt" "$DEST_ABS/tools/"
cp "$ROOT/start_text_prototype.bat" "$DEST_ABS/"
"$GODOT" --headless --no-header --path "$ROOT" -s res://tools/tp_pack.gd -- "$(cd "$DEST_ABS/data/tp" && pwd -W 2>/dev/null || pwd)" > /dev/null
cat > "$DEST_ABS/README.txt" <<'R'
篝火约定 · 文字版（试玩副本）

一次一条命令（Git Bash）：
  tools/tp.sh new 存档.json        开一局
  tools/tp.sh look 存档.json       看当前这一屏
  tools/tp.sh choose 存档.json 2   选第 2 项
  tools/tp.sh skip 存档.json       一路继续到下一个要选的地方
  tools/tp.sh journal 存档.json    翻看见过的事
跨局记忆默认放在存档旁边的 tp_memory.json。
Windows 下也可以双击 start_text_prototype.bat 在窗口里玩。
R
echo "导出到：$DEST_ABS"
find "$DEST_ABS" -type f | sed "s|$DEST_ABS/||" | sort
