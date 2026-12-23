#!/usr/bin/env bash
# 文字版原型的全部检查，互不依赖的同时跑（全程 headless，不开窗口）。
#   tools/tp_check.sh [每个设定取样局数，默认 1500]
# 同时跑：规则测试、旧原型测试、取样（随机走，查文字、台词覆盖、推断节奏）、找路（深度优先找说齐与不死人的走法）；
# 无记忆、带满记忆两种，各分 4 段并行。然后跑推断检查、合并报告。
GODOT="${GODOT:-F:/Tools/Godot/Godot_v4.8-stable_win64/Godot_v4.8-stable_win64_console.exe}"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
N="${1:-1500}"
OUT="$ROOT/.godot/tp_check"
mkdir -p "$OUT"
rm -f "$OUT"/*.json
run() { "$GODOT" --headless --no-header --path "$ROOT" "$@"; }
start=$(date +%s)
run -s res://tests/tp/run_tp_tests.gd > "$OUT/tp_tests.txt" 2>&1 & p1=$!
run -s res://tests/run_tests.gd > "$OUT/old_tests.txt" 2>&1 & p2=$!
pids=()
for m in none memory; do
  for r in "0 8" "8 16" "16 24" "24 40"; do
    set -- $r
    run -s res://tools/tp_explore.gd -- "$OUT/s_${m}_$1.json" $1 $2 $m $N > /dev/null 2>&1 & pids+=($!)
    run -s res://tools/tp_explore.gd -- "$OUT/f_${m}_$1.json" $1 $2 $m 200000 find > /dev/null 2>&1 & pids+=($!)
    [ $m = none ] && { run -s res://tools/tp_explore.gd -- "$OUT/p_${m}_$1.json" $1 $2 $m 60000 findp > /dev/null 2>&1 & pids+=($!); }
  done
done
wait $p1; t1=$?; wait $p2; t2=$?
for p in "${pids[@]}"; do wait $p; done
run -s res://tools/tp_infer.gd -- "$OUT"/p_*.json "$OUT/infer.json" > /dev/null 2>&1
echo "== 规则与流程测试 =="; tail -1 "$OUT/tp_tests.txt"; grep FAIL "$OUT/tp_tests.txt"
echo "== 旧原型测试 =="; tail -1 "$OUT/old_tests.txt"
echo "== 取样遍历（每个设定 $N 局） =="
run -s res://tools/tp_merge.gd -- "$OUT"/s_*.json "$OUT"/f_*.json "$OUT"/p_*.json; t3=$?
echo "== 推断检查 =="; cat "$OUT/infer.json"; echo
echo "用时 $(( $(date +%s) - start )) 秒"
[ $t1 -eq 0 ] && [ $t2 -eq 0 ] && [ $t3 -eq 0 ]
