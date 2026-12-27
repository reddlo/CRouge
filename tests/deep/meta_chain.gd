extends SceneTree
## 深查五：跨局。一局接一局连着打，每局打完并进跨局记录，再开下一局。每局开头查——
##   甲 拿内存里的记录开局，和拿写盘再读回来的记录开局，开出来一样，往下走也一样
##     （不关游戏连着玩，和关了再开，不能是两个样子）；
##   乙 并记录不改传进来的那份；同一局并两遍，第二遍的结果和第一遍一样多（外壳靠记号拦，这里看函数本身）；
##   丙 往局的自己来当对手时，阵容拼得出来、打得了。
## 有一半的局硬改成「第八晚赢了、吞一件」，这样才有往局阵容留下来。
## 用法：godot --headless --path . -s tests/deep/meta_chain.gd -- [--seed 1] [--chain 6] [--bot smart]
## 有问题退出码 1。

const Fuzz := preload("res://tests/deep/state_fuzz.gd")

var problems: Array = []


func _init() -> void:
	var a := _args()
	var seed0 := int(a.get("seed", 1))
	var chain := int(a.get("chain", 6))
	var bot := str(a.get("bot", "random"))
	var meta: Dictionary = RunSave.new_meta()
	var past_fights := 0
	for k in chain:
		var seed := seed0 * 100 + k
		var disk_meta: Dictionary = Fuzz.disk(meta)
		var tag := "第 %d 局（种子 %d）" % [k + 1, seed]
		# 甲
		var s_mem := RunFlow.new_run(seed, "plain", 0, meta)
		var s_disk := RunFlow.new_run(seed, "plain", 0, disk_meta)
		var d := Fuzz.first_diff(JSON.parse_string(JSON.stringify(Fuzz.disk(s_mem))), JSON.parse_string(JSON.stringify(Fuzz.disk(s_disk))))
		if d != "":
			problems.append("%s 内存里的记录和读回来的记录开出来的局不一样：%s" % [tag, d])
		var out := play(bot, seed, s_mem, s_disk, tag, k % 2 == 1)
		past_fights += int(out["past_fights"])
		var s: Dictionary = out["state"]
		# 乙
		var before := JSON.stringify(meta)
		var m1 := RunSave.merge_meta(meta, s)
		if JSON.stringify(meta) != before:
			problems.append("%s 并记录时把传进来的那份改了" % tag)
		var m1b := RunSave.merge_meta(Fuzz.disk(meta), Fuzz.disk(s))
		var d2 := Fuzz.first_diff(JSON.parse_string(JSON.stringify(Fuzz.disk(m1))), JSON.parse_string(JSON.stringify(Fuzz.disk(m1b))))
		if d2 != "":
			problems.append("%s 存读以后并出来的记录不一样：%s" % [tag, d2])
		print("%s 到第 %d 天，结局 %s，往局阵容 %d 份，见过 %d 件，记录 %d 字" % [tag, int(s["day"]), s["now"].get("ending", ""), m1["past"].size(), m1["seen"].size(), JSON.stringify(m1).length()])
		meta = m1 if k % 2 == 0 else Fuzz.disk(m1)   # 轮着用内存的和读回来的
		Migrate_meta(meta)
	print("往局的自己当对手打了 %d 场；问题 %d 条" % [past_fights, problems.size()])
	for p in problems.slice(0, 30):
		print("问题：", p)
	quit(1 if not problems.is_empty() else 0)


## 外壳读记录时会过一遍迁移（改名、删掉的物品）；这里也过，免得测的不是真路。
func Migrate_meta(meta: Dictionary) -> void:
	preload("res://src/shell/migrate.gd").meta(meta, RunData.items())


func _args() -> Dictionary:
	var out := {}
	var args := Array(OS.get_cmdline_user_args())
	var i := 0
	while i < args.size():
		var k := str(args[i]).trim_prefix("--")
		if i + 1 < args.size() and not str(args[i + 1]).begins_with("--"):
			out[k] = args[i + 1]
			i += 2
		else:
			out[k] = true
			i += 1
	return out


## 两份状态并排走同样的动作。force_win：走到第八天傍晚时硬判成赢，再吞一件。
func play(bot: String, seed: int, s: Dictionary, s2: Dictionary, tag: String, force_win: bool) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed * 31 + 7
	var past_fights := 0
	var told := false
	for n in 700:
		var v := RunFlow.view(s)
		if str(v["phase"]) == "end" and bool(v["body"].get("done", false)):
			break
		if str(s["phase"]) == "rack" and str(s["tonight"].get("kind", "")) not in ["住户", "封口", ""]:
			past_fights += 1
		var action := BotSmart.decide(v, s, rng) if bot == "smart" else BotBrain.decide(bot, v, rng)
		var r := RunFlow.act(s, action)
		if not r["ok"]:
			action = BotBrain.fallback(v)
			r = RunFlow.act(s, action)
			if not r["ok"]:
				problems.append("%s 第 %d 天 %s 卡住：%s" % [tag, int(s["day"]), s["phase"], r["error"]])
				break
		var r2 := RunFlow.act(s2, action)
		s = r["state"]
		s2 = r2["state"]
		if not told and JSON.stringify(Fuzz.disk(s)) != JSON.stringify(Fuzz.disk(s2)):
			told = true
			problems.append("%s 第 %d 天 %s：两种记录开的局走岔了：%s" % [tag, int(s["day"]), s["phase"],
				Fuzz.first_diff(JSON.parse_string(JSON.stringify(Fuzz.disk(s))), JSON.parse_string(JSON.stringify(Fuzz.disk(s2))))])
		if int(s.get("battle_errors", 0)) > 0:
			problems.append("%s 第 %d 天战斗数据出错（对手 %s）" % [tag, int(s["day"]), s.get("tonight", {}).get("name", "")])
			s["battle_errors"] = 0
		# 输了不算，一直走到第八天
		if int(s.get("high", 0)) > 0 and str(s["phase"]) != "end":
			s["high"] = 0
			s2["high"] = 0
		if force_win and str(s["phase"]) == "end" and not bool(s["now"].get("done", false)) and not bool(s["now"].get("won", false)) and not s["shelf"].is_empty():
			for x in [s, s2]:
				x["high"] = 0
				x["day"] = 8
				RunEnd.enter(x, 0)
				x["now"]["choices"] = []
	return {"state": s, "past_fights": past_fights}
