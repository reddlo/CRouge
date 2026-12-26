class_name RunMarks
## 选项右边的小标签（06 第 7.2 节）：由后果生成，写手不手写。不预告故事结果，「不出标签」的动词不出。

const SWITCH_CN := {"flat": "块重 %s", "pct": "块重 %s%%", "belly": "肚里压着，块重 %s%%", "plank": "板上块重 %s%%",
	"speed": "快 %s%%", "start_water": "开场就有水", "tags": "多了标签", "nailed": "落的块钉住", "split": "每块分两份落",
	"calls_need": "要数 %s 声", "call_ticks": "一声 %s 拍", "nails": "钉子 %s 根", "arms": "臂改了", "money": "没花的钱"}


static func of(state: Dictionary, v: Dictionary, bind: Dictionary) -> String:
	var k := str(v.keys()[0])
	var x: Variant = v[k]
	match k:
		"money":
			return "块 %s%d" % ["+" if int(x) > 0 else "−", absi(int(x))]
		"gain_item":
			var size: Variant = x.get("size", null) if x is Dictionary else null
			return "空格 ← 一件%s" % ("%d格的" % int(size) if size != null else "")
		"lose_item":
			return "%s·整件" % _n(state, bind, x)
		"quest_in":
			var q := RunQuests.resolve(x.get("quest") if x is Dictionary else x)
			var into := "挑一件·肚空着的" if not x is Dictionary or str(x.get("into", "pick")) == "pick" else _n(state, bind, x["into"]) + "·肚"
			return "%s ← %s" % [into, q.get("name", "托付")]
		"quest_give":
			return "肚 → %s" % RunQuests.resolve(x).get("name", "托付")
		"take_out":
			return "%s·肚 → %s" % [_n(state, bind, x), _inner(state, bind, x)]
		"nest":
			return "%s·肚 ← %s" % [_n(state, bind, x["into"]), _n(state, bind, x["uid"])]
		"tier_up":
			return "%s·壁：升一档" % _n(state, bind, x)
		"dent":
			return "%s·痕 ← %s" % [_n(state, bind, x["who"]), x.get("dent", x.get("id", ""))]
		"flaw_off":
			return "%s·口：去掉毛病" % _n(state, bind, x["who"])
		"off_tonight", "bench":
			return "%s·今晚不挂" % _n(state, bind, x)
		"switch":
			return _switch(state, x, bind)
		"lock_inner":
			return "%s·肚：从此拿不出来" % _n(state, bind, x)
		"arch":
			return "你的拱：今晚顶板" if str(x) != "carry" else "你的拱：往后能另捎一件"
		"foe":
			return "今晚的对手换成它"
		"step":
			return "你：下一步去不成"
		"gain_plank":
			var nm := str(RunPlanks.row(str(x["id"])).get("name", x["id"]))
			return ("块 −%d，" % int(x.get("price", 0)) if int(x.get("price", 0)) > 0 else "") + "板材 ← %s" % nm
		"quest_double":
			return "%s·肚：里头那样东西，效果翻倍" % _n(state, bind, x)
		"gain_part":
			return "背囊 ← 一件散装的%s" % {"mouth": "口", "bottom": "底", "lining": "衬"}.get(str(x.get("slot", "")), "零件")
		"away":
			return "%s·离开 %d 天" % [_n(state, bind, x["item"]), int(x.get("days", 1))]
		"debt":
			return "块 +%d，%d 天后还 %d" % [int(x["money"]), int(x["days"]), int(x["repay"])]
		"high":
			return "高 %s%d 晚" % ["+" if int(x) > 0 else "−", absi(int(x))]
		"plank":
			return "铺一块板材"
		"wild":
			return "压一场"
		"deliver":
			var qid := str(x.get("quest", "")) if x is Dictionary else str(RunShelf.get_item(state, int(x)).get("quest", ""))
			return "交出 → %s" % RunQuests.by_id(qid).get("name", "")
	return ""


static func _switch(state: Dictionary, x: Dictionary, bind: Dictionary) -> String:
	var who := str(x.get("who", "me"))
	var whose := ""
	if who.begins_with("$"):
		whose = _n(state, bind, who) + "·底："
	elif who == "foe":
		whose = "对面："
	var key := str(x["key"])
	var fmt := str(SWITCH_CN.get(key, key))
	var vs := str(x["v"])
	if x["v"] is int and int(x["v"]) > 0 and key in ["flat", "pct", "belly", "plank", "speed", "nails"]:
		vs = "+" + vs
	var body := fmt % vs if fmt.contains("%s") else fmt
	return "%s%s%s" % [whose, "今晚" if str(x.get("span", "tonight")) == "tonight" else "", body]


static func _n(state: Dictionary, bind: Dictionary, r: Variant) -> String:
	var key := str(r).trim_prefix("$")
	if bool(bind.get(key + ".choose", false)) and int(bind.get(key, 0)) == 0:
		return "挑一件"
	if RunVerbs.is_inner(bind, r):
		return _inner(state, bind, r)
	var h := RunVerbs.item_of(state, bind, r)
	return str(RunData.item(str(h.get("id", ""))).get("name", "那件")) if not h.is_empty() else "那件"


static func _inner(state: Dictionary, bind: Dictionary, r: Variant) -> String:
	var h := RunVerbs.item_of(state, bind, r)
	if h.is_empty() or not h.get("inner") is Dictionary:
		return "肚里那件"
	return str(RunData.item(str(h["inner"]["id"])).get("name", "肚里那件"))
