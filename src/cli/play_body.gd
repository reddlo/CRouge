class_name PlayBody
## 每种画面的正文，和日志一条一条的说法。

const HOW := {
	"go": "go <几号去处>", "buy": "buy <几号货>", "reroll": "reroll 重看", "sell": "sell <#编号>", "move": "move <#编号> <格>",
	"bag": "bag <#编号> 收进背囊", "merge": "merge <#a> <#b> 合成高一档", "nest": "nest <#小的> <#大的> 套进肚里",
	"take_out": "take_out <#编号> 把套着的拿出来", "leave": "leave 走", "choose": "choose <几号>", "pick": "pick <几号>",
	"fight": "fight 压", "next": "next 往下", "retry": "retry 改一处再压一次（不算数）",
	"lay": "lay <几号> <段> [换第几块]", "swap_part": "swap_part <#编号> <口|底|衬> <散件几号 或 #整件>", "scrap": "scrap <#编号> [口|底] 拆件", "unflaw": "unflaw <#编号> [谁] 卸毛病",
}
const TITLES := {"handle": "选提法", "map": "路口", "shop": "摊子", "event": "事", "pick": "挑一件", "plank": "铺板材",
	"wild": "小板", "rack": "傍晚前", "battle": "压一晚", "result": "战后", "night": "当天小结", "end": "结局"}


static func title(phase: String) -> String:
	return str(TITLES.get(phase, phase))


static func body(v: Dictionary) -> Array:
	var b: Dictionary = v["body"]
	match str(v["phase"]):
		"handle":
			return _handle(b)
		"map":
			return _map(b)
		"shop":
			return _shop(b)
		"event":
			return _event(b)
		"pick":
			return ["%s" % b["ask"]] + b["options"].map(func(o): return "  %d. #%d %s%s" % [o["i"], o["uid"], o["name"], "" if o["ok"] else "（%s）" % o["why"]])
		"plank":
			return _plank(b)
		"wild":
			return _wild(b)
		"rack":
			return _rack(b)
		"battle":
			return PlaySay.battle_story(b)
		"result":
			return _result(b)
		"night":
			return b["gains"] + b["events"] + [b["tomorrow"]]
		"end":
			return _end(b)
	return []


static func _plank(b: Dictionary) -> Array:
	var out: Array = ["铺好的：" + ("、".join(b["laid"].map(func(p): return "%s（%s）" % [p["name"], PlaySay.SEG[int(p["seg"])]])) if not b["laid"].is_empty() else "还没有")]
	for o in b["options"]:
		out.append("  %d. %s：%s ｜ %s" % [o["i"], o["name"], o["text"], _segs(o)])
	for o in b["spare"]:
		out.append("  换下来的 %d. %s ｜ %s（lay spare %d <段>）" % [o["i"], o["name"], _segs(o), o["i"]])
	out.append("每段至多 %d 块。lay <几号> <段 1近 2中 3梢> [满了换第几块]；leave 不拿。" % int(b["per_seg"]))
	return out


static func _segs(o: Dictionary) -> String:
	var bits: Array = []
	for seg in [1, 2, 3]:
		var w := str(o["seg_why"][str(seg)])
		bits.append("%s%s" % [PlaySay.SEG[seg], "" if w == "" else "（%s）" % w])
	return "，".join(bits)


static func _handle(b: Dictionary) -> Array:
	var out: Array = []
	for o in b["options"]:
		out.append("  %d. %s%s" % [o["i"], o["name"], "：" + o["text"] if not o["locked"] else "（没解锁：%s）" % o["unlock"]])
	out.append("难度阶 %d（最高 %d）。pick <阶> 换难度，choose <几号> 开局。" % [b["rank"], b["rank_max"]])
	return out


static func _map(b: Dictionary) -> Array:
	var out: Array = []
	for o in b["options"]:
		out.append("  %d. 【%s】%s·%s：%s ——会动到：%s" % [o["i"], o["kind"], o["place"], o["name"], o["line"], o["reward"]])
	return out


static func _shop(b: Dictionary) -> Array:
	var out: Array = ["%s：「%s」" % [b["who"], b["line"]]]
	for i in b["goods"].size():
		var g: Dictionary = b["goods"][i]
		var tag := "（卖掉了）" if g["sold"] else ("%d 块" % int(g["price"]))
		out.append("  %d. %s ｜ %s" % [i, tag, PlaySay.card_line(g["card"])])
	out.append("重看一眼：%d 块" % int(b["reroll"]))
	for p in b.get("parts", []):
		out.append("  散件 %d.（buy part %d）%s：%s｜%s｜%s" % [p["i"], p["i"], p["name"], {"mouth": "口", "bottom": "底", "lining": "衬"}.get(str(p["slot"]), ""), p["text"], "卖掉了" if p.get("sold", false) else "%d 块" % int(p["price"])])
	if b.get("service") is Dictionary:
		var names := {"swap": "拿整件换", "scrap": "拆件", "strip_flaw": "卸毛病", "lining": "装衬"}
		var sv: Array = []
		for k in b["service"]:
			var x: Dictionary = b["service"][k]
			sv.append("%s %d 块%s" % [names.get(k, k), int(x["price"]), "" if x["ok"] else "（%s）" % x["why"]])
		out.append("倒倒的手艺：" + "，".join(sv))
	return out


static func _event(b: Dictionary) -> Array:
	var out: Array = ["〔%s〕%s" % [b["title"], b["stage"]]]
	for l in b["lines"]:
		out.append("  %s：「%s」" % [l["who"], l["text"]])
	for c in b["choices"]:
		out.append("  %d. %s 〔%s〕%s" % [c["i"], c["text"], "〕〔".join(c["marks"]), "" if c["ok"] else "（%s）" % c["why"]])
	if b.get("reply") is Dictionary:
		out.append("  %s" % ((b["reply"]["who"] + "：「" + b["reply"]["text"] + "」") if str(b["reply"]["who"]) != "" else b["reply"]["text"]))
	for l in b.get("reply_more", []):
		out.append("  %s" % ((l["who"] + "：「" + l["text"] + "」") if str(l["who"]) != "" else l["text"]))
	if str(b.get("gain", "")) != "":
		out.append("  拿到：" + str(b["gain"]))
	return out


static func _wild(b: Dictionary) -> Array:
	var out: Array = []
	for o in b["options"]:
		out.append("%s：%s 赢了拿：%s，%d 块" % [o["name"], o["line"], "、".join(o["loot"].map(func(c): return "%s·%s" % [c["name"], c["tier_name"]])), int(o["money"])])
		for c in o["shelf"]:
			out.append("  [格%d] %s" % [int(c["cell"]), PlaySay.card_line(c)])
	return out


static func _rack(b: Dictionary) -> Array:
	var f: Dictionary = b["foe"]
	var out: Array = ["今晚压：%s（%s）%s" % [f["name"], f["origin"], ("「%s」" % f["line"]) if str(f["line"]) != "" else ""]]
	for c in f["shelf"]:
		out.append("  对面[格%d] %s" % [int(c["cell"]), PlaySay.card_line(c)])
	for w in b["warn"]:
		out.append("  · " + str(w))
	if bool(b.get("retry", false)):
		out.append("（这是重压，不算数）")
	return out


static func _result(b: Dictionary) -> Array:
	var who := {0: "你赢了", 1: "你输了", -1: "平"}
	var out: Array = ["%s%s。" % [who.get(int(b["winner"]), ""), "（重压，不算数）" if bool(b.get("retry", false)) else ""]]
	for w in b["words"]:
		out.append("  " + str(w))
	for r in b["shares"]:
		out.append("  %s：响 %d 次，落 %d" % [r["name"], int(r["rings"]), int(r["n"])])
	for tp in b.get("turns", []):
		out.append("  转折：" + str(tp.get("text", "")))
	if b["gain"].has("items"):
		out.append("  拿到：" + "、".join(b["gain"]["items"].map(func(c): return "%s·%s" % [c["name"], c["tier_name"]])))
	if int(b["gain"].get("money", 0)) > 0:
		out.append("  +%d 块" % int(b["gain"]["money"]))
	return out


static func _end(b: Dictionary) -> Array:
	var out: Array = ["〔%s〕%s" % [b["kind"] if str(b["kind"]) != "" else "第八晚赢了", b["stage"]]]
	for l in b["lines"]:
		out.append("  %s：「%s」" % [l["who"], l["text"]])
	if not b["pick"].is_empty():
		out.append("从架上挑一件吞下去（pick）：")
		for p in b["pick"]:
			out.append("  %d. %s" % [p["i"], p["name"]])
	for c in b.get("choices", []):
		out.append("  或者 choose %d：%s" % [c["i"], c["text"]])
	var st: Dictionary = b["stats"]
	out.append("赢 %d 晚，输 %d 晚，花了 %d 块，送到 %d 件托付。%s" % [st["nights_won"], st["nights_lost"], st["money_spent"], st["delivered"], "这一局完了。" if bool(b["done"]) else ""])
	return out


## 日志一条 → 一句。看不见的（水位起点、压力快照）不说。
static func say_event(e: Dictionary, names: Array) -> String:
	var k := str(e["k"])
	var w := PlaySay.who(str(e["s"]), names)
	var x: Dictionary = e.get("x", {})
	var n := int(e.get("n", 0))
	var o := str(e.get("o", ""))
	match k:
		"开场", "水", "压":
			return ""
		"响":
			return "%s响了" % w
		"应":
			return "%s跟着响" % w
		"落":
			return "%s落下 %d → %s" % [w if w != "" else "", n, PlaySay.pile(o)]
		"移":
			return "%s %d 被%s到%s" % [PlaySay.pile(o), n, x.get("how", "挪"), PlaySay.pile(str(x.get("to", "")))]
		"减":
			return "%s少了 %d（%s）" % [PlaySay.pile(o), n, x.get("how", "")]
		"变":
			return "%s %d 变成%s块" % [PlaySay.pile(o), n, x.get("to", "")]
		"钉", "挡", "粘":
			return "%s%s住 %s" % [w, k, PlaySay.pile(o)]
		"灌", "溢", "抽":
			return "%s%s %s" % [w, k, PlaySay.who(o, names)]
		"白流":
			return "%s的水白流了" % w
		"口":
			return "%s把%s%s住" % [w, PlaySay.who(o, names), x.get("how", "")]
		"揭":
			return "%s的%s揭开了" % [PlaySay.who(o, names), x.get("was", "")]
		"加", "攒", "吞", "倒":
			return "%s%s %d" % [w, k, n]
		"臂":
			return "%s把一段板子垫高了" % w
		"涨":
			return "水面涨了一截，离水线 %d" % int(x.get("line", 0))
		"潮":
			return "%s拨了水面的钟" % w
		"姿态":
			return "板子歪了：%s" % ("你这头低" if str(x.get("me", "")) == "低" else ("你这头高" if str(x.get("me", "")) == "高" else "平了"))
		"沾":
			return "%s那头沾水了，斗开始舀" % ("你" if o == "0" else "对面")
		"声":
			return "垫子数：%s（%s的斗满 %d 瓢）" % [RunEvents.count_words(n), "你" if o == "0" else "对面", n]
		"离":
			return "离水了，斗一歪，全洒"
		"断":
			return "断了一声"
		"抢":
			return "抢了一声"
		"崩":
			return "钉子崩飞一根"
		"没成", "到头":
			return "%s：%s" % [w, x.get("why", k)]
		"完":
			return "完。%s" % {0: "你赢", 1: "对面赢", -1: "平"}.get(n, "")
	return "%s %s %s" % [k, w, n]
