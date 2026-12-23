extends SceneTree
## 遍历一局里所有可达的选择组合（headless），检查每个画面，并汇总各条路的结果。
## 用法：godot --headless --path . -s res://tools/explore_all.gd [-- <输出 markdown 路径>]
## 做法：从开局做深度优先搜索；每一步保存、恢复整局状态（不重放），走到同一状态（state_key 相同）就合并，不重复展开。
## 因为合并了等价状态，不需要取样：所有可达的状态都会被访问到。
## 退出码：0 没发现问题；1 发现问题（问题逐条打印）。

const Checks := preload("res://scripts/pact/flow_checks.gd")
const GameFlow := preload("res://scripts/pact/game_flow.gd")


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var flow = GameFlow.new_game(0)
	var res: Dictionary = Checks.explore(flow)
	var lines: Array[String] = Checks.format_result(res)
	for l in lines:
		print(l)
	if args.size() > 0:
		var f := FileAccess.open(args[0], FileAccess.WRITE)
		f.store_string("\n".join(lines) + "\n")
		f.close()
	quit(0 if res["problems"].is_empty() else 1)
