#!/usr/bin/env bash
# 篝火约定 · 文字版（Git Bash 用）。每条命令执行完就退出，进度存在存档文件里。
#   tools/play_text.sh new   <存档> [种子]
#   tools/play_text.sh look  <存档>
#   tools/play_text.sh choose <存档> <编号>
#   tools/play_text.sh export <存档> <输出文件>
# 存档里只有种子和选项编号，不含剧情或数值；但请不要打开或修改它，用 look 看当前画面。
# Godot 路径可用环境变量 GODOT 覆盖（需 console 版 exe）。
set -u
GODOT="${GODOT:-F:/Tools/Godot/Godot_v4.8-stable_win64/Godot_v4.8-stable_win64_console.exe}"
if [ ! -f "$GODOT" ]; then
  echo "找不到 Godot：$GODOT（可设置环境变量 GODOT 指向 Godot 4.8 的 console 版 exe）" >&2
  exit 2
fi
PROJ="$(cd "$(dirname "$0")/.." && pwd)"
OUT="$(mktemp "${TMPDIR:-/tmp}/campfire_text.XXXXXX")"
# 存档与导出路径转成绝对路径，避免受引擎工作目录影响。
ARGS=()
for a in "$@"; do ARGS+=("$a"); done
if [ "${#ARGS[@]}" -ge 2 ]; then ARGS[1]="$(cd "$(dirname "${ARGS[1]}")" 2>/dev/null && pwd)/$(basename "${ARGS[1]}")"; fi
if [ "${#ARGS[@]}" -ge 3 ] && [ "${ARGS[0]}" = "export" ]; then ARGS[2]="$(cd "$(dirname "${ARGS[2]}")" 2>/dev/null && pwd)/$(basename "${ARGS[2]}")"; fi
WIN_ARGS=()
for i in "${!ARGS[@]}"; do
  a="${ARGS[$i]}"
  if [ "$i" -ge 1 ] && [[ "$a" == /* ]] && command -v cygpath >/dev/null; then a="$(cygpath -m "$a")"; fi
  WIN_ARGS+=("$a")
done
OUT_W="$OUT"; command -v cygpath >/dev/null && OUT_W="$(cygpath -m "$OUT")"
"$GODOT" --headless --quiet --path "$PROJ" -s res://tools/play_text.gd -- "$OUT_W" "${WIN_ARGS[@]}"
CODE=$?
if [ -s "$OUT" ]; then cat "$OUT"; fi
rm -f "$OUT"
exit $CODE
