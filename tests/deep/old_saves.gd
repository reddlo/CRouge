extends SceneTree
## 深查六：上一个发出去的包存的局，拿现在的代码接着打。
## 存档由那个包自己的代码生成（做法见文件末尾的说明），这里一份份走真的读档那条路，再让自动玩家接着走几十步。查——
##   读得进（读不进的要有一句人话，不许悄悄丢）；接着走不卡、不报脚本错、钱不为负、格子不叠；
##   停在战斗、结果那一步的，现在重打的胜负和存着的一不一样（不一样的画面会跳过不演，只数个数）。
## 用法：godot --headless --path . -s tests/deep/old_saves.gd -- <存档目录> [--steps 60] [--part 0/2]
## 有问题退出码 1。
##
## 生成存档：git archive <那个包的提交> src data project.godot 解到一个空目录，导入一遍，
## 用它自己的 RunFlow、BotBrain 打，隔几步把 state 写成 JSON（和它写进 run.json 的一样）。

const Store := preload("res://src/shell/store.gd")

var problems: Array = []


func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var src: String = a[0]
	var steps := 60
	var part := 0
	var parts := 1
	for i in a.size():
		if a[i] == "--steps":
			steps = int(a[i + 1])
		if a[i] == "--part":
			part = int(a[i + 1].get_slice("/", 0))
			parts = int(a[i + 1].get_slice("/", 1))
	var guard: Object = preload("res://tests/run/err_guard.gd").new()
	OS.add_logger(guard)
	var files := Array(DirAccess.get_files_at(src)).filter(func(f): return str(f).ends_with(".json"))
	files.sort()
	var dir := "user://dev/tmp/deep-old-%d/" % OS.get_process_id()
	var read := 0
	var refused := {}
	var stale := 0
	var fights := 0
	var walked := 0
	for k in files.size():
		if k % parts != part:
			continue
		var f: String = files[k]
		DirAccess.make_dir_recursive_absolute(dir)
		RunSave.remove_all(RunSave.run_path(dir))
		DirAccess.copy_absolute(src.path_join(f), RunSave.run_path(dir))
		var st: Object = Store.new(dir)
		var s: Dictionary = st.load_run()
		var said: Array = st.take_errors()
		if s.is_empty():
			if said.is_empty():
				problems.append("%s 读不进，也没说一句为什么" % f)
			for w in said:
				refused[str(w).left(40)] = int(refused.get(str(w).left(40), 0)) + 1
			continue
		read += 1
		var hits0: int = guard.hits.size()
		if str(s["phase"]) in ["battle", "result"] and s["now"].get("sum") is Dictionary:
			fights += 1
			var o: Dictionary = s["now"]["opts"].duplicate(true)
			o["log"] = true
			var r: Dictionary = RunBattle.run(s["now"]["me"], s["now"]["foe"], o)
			if not r.has("error") and int(r["winner"]) != int(s["now"]["sum"]["winner"]):
				stale += 1
		var rng := RandomNumberGenerator.new()
		rng.seed = f.hash()
		for n in steps:
			var v := RunFlow.view(s)
			if str(v["phase"]) == "end" and bool(v["body"].get("done", false)):
				break
			var action := BotBrain.decide("random", v, rng)
			var res := RunFlow.act(s, action)
			if not res["ok"]:
				res = RunFlow.act(s, BotBrain.fallback(v))
				if not res["ok"]:
					problems.append("%s 接着走到第 %d 步卡住（%s）：%s" % [f, n, s["phase"], res["error"]])
					break
			s = res["state"]
			walked += 1
			if int(s["money"]) < 0:
				problems.append("%s 接着走，钱成了负的" % f)
				break
			var occ := {}
			for h in s["shelf"]:
				for c in RunShelf.cells_of(h):
					if occ.has(int(h["cell"]) + c):
						problems.append("%s 接着走，第 %d 格挤了两件" % [f, int(h["cell"]) + c])
					occ[int(h["cell"]) + c] = true
			if int(s.get("battle_errors", 0)) > 0:
				problems.append("%s 接着走，战斗数据出错" % f)
				s["battle_errors"] = 0
		if int(guard.hits.size()) > hits0:
			problems.append("%s 接着走时脚本报错：%s" % [f, str(guard.hits[hits0]).left(200)])
	OS.remove_logger(guard)
	print("读进 %d 份，接着走了 %d 步；停在战斗的 %d 份里现在重打胜负不同的 %d 份" % [read, walked, fights, stale])
	for w in refused:
		print("没读进 %d 份：%s" % [int(refused[w]), w])
	print("问题 %d 条" % problems.size())
	for p in problems.slice(0, 30):
		print("问题：", p)
	quit(1 if not problems.is_empty() else 0)
