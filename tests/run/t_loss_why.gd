extends RefCounted
## 输了要看得出为什么（试玩 r46）：四种输法各一场固定对局，断言失败框那一行说对了原因，数和日志里数出来的一样。
## run_tests.gd 的 t_loss_why 调 run_all。

var t: Object

## 第 3 天的架子，两边都不带金币。[我方两件, 我方格号, 对面两件, 对面格号]
const FIGHTS := {
	"rolled": [["xiangulu", "fuzi"], [1, 6], ["qianduo", "yiluowan"], [2, 6]],
	"held": [["jianghuguan", "nitong"], [1, 4], ["nifeng", "zhuankuang"], [2, 4]],
	"late": [["qianduo", "douyanban"], [1, 6], ["guoba", "gupai"], [2, 7]],
	"lighter": [["qizi", "nixie"], [1, 5], ["tangxitan", "buding"], [1, 7]],
}


func run_all(tester: Object) -> void:
	t = tester
	for kind: String in FIGHTS:
		_one(kind)
	_wording()


func ok(cond: bool, what: String) -> void:
	t.ok(cond, "为什么输 " + what)


## 照固定的摆法真走一遍「开打」（RunNight._battle），回打完的状态。
func _fight(kind: String) -> Dictionary:
	var f: Array = FIGHTS[kind]
	var s := RunFlow.new_run(1, "plain", 0, {})
	s["day"] = 3
	s["money"] = 0
	s["shelf"] = []
	for i: int in 2:
		var h := RunShelf.new_item(s, str(f[0][i]), 0)
		h["cell"] = int(f[1][i])
		s["shelf"].append(h)
	s["tonight"] = {"name": "垫子", "kind": "", "items": [{"id": str(f[2][0]), "tier": 0, "cell": int(f[3][0])},
		{"id": str(f[2][1]), "tier": 0, "cell": int(f[3][1])}]}
	s["phase"] = "rack"
	s["now"] = {}
	RunNight._battle(s, s["tonight"], true, {})
	return s


func _one(kind: String) -> void:
	var s := _fight(kind)
	var sum: Dictionary = s["now"]["sum"]
	ok(int(sum["winner"]) == 1, "%s：这一场是输的" % kind)
	ok(str(sum.get("why_kind", "")) == kind, "%s：原因判成了 %s" % [kind, sum.get("why_kind", "")])
	var why := str(sum.get("why", ""))
	var body: Dictionary = RunFlow.view(s)["body"] if str(s["phase"]) == "result" else {}
	var r := RunFlow.act(s, {"do": "next"})
	if bool(r["ok"]):
		body = RunFlow.view(r["state"])["body"]
	ok(str(body.get("why", "")) == why, "%s：这句话进了结果那一步的画面数据" % kind)
	ok(why.split(" ", false).size() <= 20, "%s：二十个词以内（%d）：%s" % [kind, why.split(" ", false).size(), why])
	# 数字自己再从日志里数一遍
	var log: Array = RunBattle.run(s["now"]["me"], s["now"]["foe"], s["now"]["opts"]).get("log", [])
	var mine := 0
	var theirs := 0
	var gone := 0
	var dip := -1
	var lead := -1
	var held := {}
	for e: Dictionary in log:
		var x: Dictionary = e.get("x", {}) if e.get("x") is Dictionary else {}
		if str(e["k"]) == "落" and not str(e["o"]).ends_with("气"):
			if str(e["s"]).begins_with("0:"):
				mine += int(e["n"])
			elif str(e["s"]).begins_with("1:"):
				theirs += int(e["n"])
		elif str(x.get("how", "")) == "滚" and str(e["o"]).begins_with("0/") and (str(e["k"]) == "减" or str(x.get("to", "0/")).begins_with("1/")):
			gone += int(e["n"])
		elif str(e["k"]) == "沾" and str(e["o"]) == "1" and dip < 0:
			dip = int(e["t"])
		elif str(e["k"]) == "压" and dip >= 0 and lead < 0 and int(x["me"]) > int(x["foe"]):
			lead = int(e["t"])
		elif str(e["k"]) == "口" and str(x.get("how", "")) in ["糊", "盖"] and str(e["s"]).begins_with("1:") and str(e["o"]).begins_with("0:"):
			held[str(e["o"])] = int(held.get(str(e["o"]), 0)) + int(x["until"]) - int(e["t"])
	var tip := str(sum.get("tip", ""))
	match kind:
		"rolled":
			ok(mine > theirs and gone * 100 >= mine * 40, "rolled：真的掉得比对面多（%d 对 %d），滚走了 %d" % [mine, theirs, gone])
			ok(why.contains("dropped %d weight" % mine) and why.contains("their %d" % theirs) and why.contains("%d of it rolled" % gone), "rolled：三个数都对：%s" % why)
			ok(tip.begins_with("Try this: move ") or tip.contains("blocks or mud"), "rolled：建议是换位置或加方块、泥，不是合成：%s" % tip)
		"held":
			var most := 0
			for ref: String in held:
				most = maxi(most, int(held[ref]))
			ok(most > 0 and why.contains("for %ds" % roundi(most / 10.0)), "held：被拖住的秒数对（%d 拍）：%s" % [most, why])
			ok(why.contains("Letter") and why.contains("Mud Bucket") and why.contains("fewer times"), "held：说了谁拖住谁、少动几次：%s" % why)
			ok(not tip.contains("merge"), "held：建议不是合成：%s" % tip)
		"late":
			ok(dip >= 0 and lead - dip >= 20, "late：对面先沾水（第 %d 拍），我后来才更重（第 %d 拍）" % [dip, lead])
			ok(why.contains("filling at %ds" % roundi(dip / 10.0)) and why.contains("heavier at %ds" % roundi(lead / 10.0)), "late：两个时刻都对：%s" % why)
			ok(why.contains("%ds too late" % (roundi(lead / 10.0) - roundi(dip / 10.0))), "late：晚了几秒是两个时刻的差：%s" % why)
		"lighter":
			ok(why == "" and mine < theirs, "lighter：就是比人轻（%d 对 %d），这一行留给画面照原来写对面最出力的那件" % [mine, theirs])
	ok(not tip.contains("your two"), "%s：建议里不用拿物品名凑复数的说法：%s" % [kind, tip])


## 合成那条建议不用复数。
func _wording() -> void:
	var s := RunFlow.new_run(3, "plain", 0, {"runs": 2})
	s["day"] = 3
	s["shelf"] = []
	for cell: int in [1, 2]:
		var h := RunShelf.new_item(s, "leishi", 0)
		h["cell"] = cell
		s["shelf"].append(h)
	var text := str(RunLossTip._merge(s).get("text", ""))
	ok(text == "Try this: you have a second Flat Stone. Merge them.", "合成那条的说法：%s" % text)
