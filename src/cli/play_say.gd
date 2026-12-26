class_name PlaySay
## 把画面数据印成人看得懂的字；把战斗日志一拍一拍说成人话。只说玩家看得见的东西。

const SEG := ["", "近段", "中段", "梢段"]


static func top(v: Dictionary) -> String:
	var t: Dictionary = v["top"]
	if int(t["day"]) == 0:
		return ""
	var tn: Dictionary = t["tonight"]
	var foe := "今晚对手：%s" % (("%s（%s，%s）" % [tn["name"], tn["kind"], tn["hint"]]) if str(tn["name"]) != "" else tn["hint"])
	return "第 %d 天 第 %d/%d 步 ｜ %d 块 ｜ 高过 %d/%d 晚 ｜ 天坠到 %d%% ｜ %s" % [t["day"], t["step"], t["steps"], t["money"],
		t["high"], t["high_max"], int(float(t["sky"]) * 100), foe]


static func card_line(c: Dictionary, show_price: bool = false) -> String:
	var bits: Array = ["%s·%s" % [c["name"], c["tier_name"]], "%d格" % int(c["cells"]), "%d秒" % int(c["secs"])]
	if not c["tags"].is_empty():
		bits.append("".join(c["tags"]))
	if str(c["fam"]) != "":
		bits.append("%s族" % c["fam"])
	var s := " ".join(bits)
	var eff: Array = []
	for l in c["lines"]:
		eff.append("%s：%s%s%s" % [l["on"], l["do"], (" → %s" % l["to"]) if str(l["to"]) not in ["", "自己", "正下方"] else "",
			("（%s）" % l["limit"]) if str(l["limit"]) != "" else ""])
	s += " ｜ " + "；".join(eff)
	if c.get("star") is Dictionary:
		s += " ｜ ★%s档%s：%s" % [["薄", "厚", "实", "沉"][int(c["star"]["tier"])], "（已有）" if c["star"]["on"] else "起", c["star"]["text"]]
	if c.get("belly") is Dictionary:
		s += " ｜ 肚里%s：%s（%s）" % [c["belly"]["kind"], c["belly"]["name"], c["belly"].get("text", "")]
	if not c["dents"].is_empty():
		s += " ｜ 凹痕：" + "、".join(c["dents"].map(func(d): return str(d["name"])))
	var pt: Dictionary = c.get("patched", {})
	var pts: Array = []
	for k in ["mouth", "bottom", "lining"]:
		if pt.get(k) is Dictionary:
			pts.append("%s换成%s（%s）" % [{"mouth": "口", "bottom": "底", "lining": "衬"}[k], pt[k]["name"], pt[k]["text"]])
	if not pts.is_empty():
		s += " ｜ " + "，".join(pts)
	if (not c.get("partners", []).is_empty()):
		s += " ｜ 有同名同档，可合"
	if bool(c.get("dead", false)):
		s += " ｜ 托付长死了"
	if bool(c.get("bench", false)):
		s += " ｜ 今晚不挂"
	if show_price:
		s += " ｜ 卖 %d 块" % int(c["sell"])
	return s


static func shelves(v: Dictionary) -> Array:
	var out: Array = []
	var sh: Dictionary = v["shelf"]
	if int(sh.get("cells", 0)) == 0:
		return out
	out.append("你的架子（%d 格，1 是最里）：" % int(sh["cells"]))
	if sh["items"].is_empty():
		out.append("  （空）")
	for c in sh["items"]:
		var span := "%d" % int(c["cell"]) if int(c["cells"]) == 1 else "%d-%d" % [int(c["cell"]), int(c["cell"]) + int(c["cells"]) - 1]
		out.append("  [格%s] #%d %s" % [span, int(c["uid"]), card_line(c, true)])
	for p in sh.get("planks", []):
		out.append("  板材：%s（%s）" % [p["name"], SEG[int(p["seg"])]])
	var bag: Dictionary = v["bag"]
	if int(bag["cells"]) > 0:
		out.append("背囊（%d/%d）：" % [bag["items"].size(), int(bag["cells"])])
		for c in bag["items"]:
			out.append("  #%d %s" % [int(c["uid"]), card_line(c, true)])
	for p in bag.get("loose", []):
		out.append("  散件 %d：%s（%s）%s" % [p["i"], p["name"], {"mouth": "口", "bottom": "底", "lining": "衬"}.get(str(p["slot"]), ""), p["text"]])
	return out


static func view_text(v: Dictionary) -> String:
	var out: Array = []
	var head := top(v)
	if head != "":
		out.append(head)
	out.append("—— %s ——" % PlayBody.title(str(v["phase"])))
	out += PlayBody.body(v)
	if not ["battle", "result", "end", "handle"].has(str(v["phase"])):
		out += shelves(v)
	out.append("能做：" + "、".join(v["can"].map(func(c): return PlayBody.HOW.get(c, c))))
	return "\n".join(out)


## 战斗：自己跑一遍引擎拿日志（和界面一样，同一个入口），逐条说人话。
static func battle_story(body: Dictionary) -> Array:
	var res := RunBattle.run(body["me"], body["foe"], body["opts"])
	var names := [LogRead.names_of(res.get("log", []))]  # 引擎给的名字，板材写「0:板1」也认得
	var out: Array = ["开打。离水线 %d%s。" % [int(body["opts"]["line"]), "，板上钉着 %d 根钉" % int(body["opts"]["nails"]) if int(body["opts"]["nails"]) > 0 else ""]]
	var last_t := -1
	var shown := 0
	for e in res.get("log", []):
		var line := say(e, names)
		if line == "":
			continue
		if int(e["t"]) != last_t:
			last_t = int(e["t"])
			line = "第 %s 秒  %s" % [_sec(last_t), line]
		else:
			line = "          %s" % line
		out.append(line)
		shown += 1
	out.append("（共 %d 拍，%s）" % [int(res["ticks"]), res["reason"]])
	return out


static func _names(side: Dictionary) -> Dictionary:
	var out := {}
	for u in side["items"]:
		out[int(u["cell"])] = str(RunData.item(str(u["id"])).get("name", u["id"]))
	return out


static func _sec(t: int) -> String:
	return "%d.%d" % [t / 10, t % 10]


static func who(s: String, names: Array) -> String:
	if s.contains(":"):
		var info: Dictionary = names[0].get(s, {})
		var side := int(s.substr(0, 1))
		return ("你的" if side == 0 else "对面的") + str(info.get("name", "那件"))
	match s:
		"钱":
			return "没花的钱"
		"水面":
			return "水面"
		"垫子":
			return "垫子"
	return ""


static func pile(o: String) -> String:
	var p := o.split("/")
	if p.size() < 3:
		return o
	return "%s%s的%s块" % ["你" if p[0] == "0" else "对面", SEG[clampi(int(p[1]), 0, 3)], p[2]]


static func say(e: Dictionary, names: Array) -> String:
	return PlayBody.say_event(e, names)
