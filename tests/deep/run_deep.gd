extends SceneTree
## 深查四：一局骨架里定死的几条（不靠随机）。
##   godot --headless --path . -s tests/deep/run_deep.gd
## 有没过的退出码 1。

var fails: Array[String] = []
var count := 0


func _init() -> void:
	for name: String in ["main_number", "rack_deliver_no_farm", "copy_text_no_leftover", "fixed_numbers_say_level", "pick_a_kind", "unlocks_add_up", "ending_hints", "won_marks", "mainline_rests", "unlock_by_runs"]:
		var before := fails.size()
		call(name)
		print("%s %s" % ["过" if fails.size() == before else "没过", name])
	for f: String in fails:
		print("失败：", f)
	print("骨架深查 %d 条，失败 %d 条" % [count, fails.size()])
	quit(1 if not fails.is_empty() else 0)


func ok(cond: bool, what: String) -> void:
	count += 1
	if not cond:
		fails.append(what)


func _state(day: int = 4) -> Dictionary:
	var s := RunFlow.new_run(7, "plain", 0, {"runs": 9})
	s["day"] = day
	s["shelf"] = []
	s["bag"] = []
	return s


## 预览里「现在／之后」两张卡右上角的主数：架上的、背包里的都得是卡上写的那个重量，不是空着，更不是 0。
func main_number() -> void:
	var s := _state()
	var a := RunShelf.new_item(s, "gundan", 0)
	a["cell"] = 1
	s["shelf"].append(a)
	var b := RunShelf.new_item(s, "gundan", 0)
	var c := RunShelf.new_item(s, "gundan", 0)
	s["bag"].append(b)
	s["bag"].append(c)
	var card: Dictionary = RunLive.cards(s)[0]
	var want := RegEx.create_from_string("a ([0-9]+) ").search(str(card["says"][0]["text"])).get_string(1).to_int()
	ok(int(card["n"]) == want, "架上那张的主数 %d，卡上写的是 %d" % [int(card["n"]), want])
	var bagged: Dictionary = RunLive.static_card(b)
	ok(int(bagged["n"]) == want, "背包那张的主数 %d，卡上写的是 %d" % [int(bagged["n"]), want])
	var p := RunLive.preview(s, {"do": "merge", "a": int(a["uid"]), "b": int(b["uid"])})
	ok(bool(p["ok"]), "合成预览算得出")
	for row in p["cards"]:
		for k in ["now", "after"]:
			if row[k] is Dictionary:
				ok(int(row[k]["n"]) != 0, "预览卡（%s，%s）主数不是 0" % [row.get("where", ""), k])
	# 没有数的卡（纯改规则的）给 -1，界面不画
	ok(PhraseLive.main_number([{"on": "At the start: freeze the item across from it.", "do": ""}]) == -1, "没有数的句子主数是 -1")
	ok(PhraseLive.main_number([{"on": "Every 3s: drop a 30 ball.", "do": ""}]) == 30, "主数取冒号后面的头一个数，不取秒数")


## 傍晚「当面交」再选「先不交」，能来回点。每点一回都算「又见了这位一面」的话，
## 「每见一面给 1 金币」的那条后续（二十比二十里往两排中间一站）就成了刷钱的口子。一晚最多算见一面。
func rack_deliver_no_farm() -> void:
	var s := _state(4)
	if not s["cast"].has("一堆"):
		s["cast"].append("一堆")
	RunPeople.ensure(s, "一堆")["here"] = true
	var h := RunShelf.new_item(s, "gundan", 0)
	h["cell"] = 1
	s["shelf"].append(h)
	var qn := 0
	for q in RunData.get_all()["quests"].values():
		if str(q.get("to", "")) == "一堆":
			qn = int(q["n"])
	ok(qn > 0, "有一份送给豆子的委托")
	ok(RunVerbs.quest_in(s, int(h["uid"]), qn) == "", "委托装进木蛋")
	RunLater.add(s, {"after": "meet:一堆", "until": "run_end", "do": [{"money": 1}]}, {}, "yidui_twenty")
	s["tonight"]["kind"] = "住户"
	s["tonight"]["name"] = "一堆"
	s["phase"] = "rack"
	s["now"] = {"kind": "rack"}
	s["notes"] = []
	s["says"] = []
	var money0 := int(s["money"])
	var rounds := 0
	for k in 6:
		var v := RunFlow.view(s)
		if not v["can"].has("deliver") or v["body"]["deliver"].is_empty():
			break
		var r := RunFlow.act(s, {"do": "deliver", "uid": int(v["body"]["deliver"][0]["uid"])})
		if not r["ok"]:
			break
		s = r["state"]
		var cs: Array = RunFlow.view(s)["body"]["choices"]
		r = RunFlow.act(s, {"do": "choose", "i": int(cs[-1]["i"])})   # 最后一项是「先不交，以后再送」
		s = r["state"]
		for n in 3:
			if str(s["phase"]) == "event":
				s = RunFlow.act(s, {"do": "next"})["state"]
		if str(s["phase"]) != "rack":
			break
		rounds += 1
	ok(rounds == 6, "当面交又不交，来回了 %d 回" % rounds)
	ok(not s["quests"].is_empty(), "委托还在手里")
	ok(int(s["money"]) - money0 <= 1, "来回六回，钱只多了 %d（一晚最多算见一面，给 1）" % (int(s["money"]) - money0))


## 复制别人效果的那句话，是拿「上一张拼过的卡」剩下的上下文拼的（等级、格数、落在哪）：
## 上一张是木板，就多出「在这一段」；上一张是别的等级，泥巴、秒数会按那一级算。同一副架子，不管之前拼过什么，字都得一样。
func copy_text_no_leftover() -> void:
	var tried := 0
	var bad: Array = []
	var plank_side := {"cells": 9, "items": [{"id": "gundan", "tier": 0, "cell": 1}],
		"planks": preload("res://src/systems/planks.gd").lay([{"id": "jianban", "seg": 2}], 6, RunSys.db())}
	for id in RunData.items():
		var it: Dictionary = RunData.items()[id]
		if not RunData.usable(str(id)) or not (JSON.stringify(it.get("abil", [])) + JSON.stringify(it.get("star", {}))).contains("\"copy\""):
			continue
		for tier in [0, 3]:
			for mate in ["nipen", "doujia", "gundan"]:
				var s := _state(8)
				var cell := 1
				for pair in [[str(id), tier], [mate, 2], ["gundan", 1]]:
					var h := RunShelf.new_item(s, str(pair[0]), int(pair[1]))
					h["cell"] = cell
					cell += RunShelf.cells_of(h)
					s["shelf"].append(h)
				var side := RunFoes.my_side(s)
				var texts := func() -> String:
					return JSON.stringify(PhraseLive.side_cards(side).map(func(c): return c.get("says", []).map(func(l): return l["text"])))
				PhraseLive.side_cards(plank_side)                                                          # 上一张是木板
				var one: String = texts.call()
				PhraseLive.side_cards({"cells": 9, "items": [{"id": "liangdun", "tier": 0, "cell": 1}]})   # 上一张是三格 1 级
				var two: String = texts.call()
				tried += 1
				if one != two:
					bad.append("%s %d 级配%s" % [it["name"], tier + 1, RunData.item(mate)["name"]])
	ok(tried >= 12, "试了 %d 副带复制的架子" % tried)
	ok(bad.is_empty(), "同一副架子，之前拼过别的卡，字就不一样：%d 副（%s）" % [bad.size(), "、".join(bad.slice(0, 8))])


## 配件和强化的说明里写死的数（复制 40%、60%，停 2 秒）在规则里是跟物品等级涨的：2 级的右学垫真复制 50%。
## 说明要么不写死数，要么写明是 1 级时的数；这里拿实算的卡对：1 级对得上说明里的数，4 级的比它大。
func fixed_numbers_say_level() -> void:
	# 说明的写法归写作线统一改（按实际等级写），这里只守数：实算的卡 1 级是 40%，等级高了更多
	var pct := {}
	for tier in [0, 3]:
		var s := _state(6)
		var a := RunShelf.new_item(s, "gundan", tier)
		a["cell"] = 1
		a["lining"] = "c21"
		var b := RunShelf.new_item(s, "gundan", 0)
		b["cell"] = 2
		s["shelf"] = [a, b]
		var text := ""
		for l in RunLive.cards(s)[0]["says"]:
			text += str(l["text"])
		var m := RegEx.create_from_string("at ([0-9]+)% power").search(text)
		pct[tier] = int(m.get_string(1)) if m != null else -1
	ok(pct[0] == 40, "1 级木蛋装右学垫，卡上实算复制 %d%%（说明写 1 级时 40%%）" % pct[0])
	ok(pct[3] > pct[0], "4 级的复制得更多（%d%%）" % pct[3])


## 重玩 1：第二局起，开局前从三类里挑一类这一局一定开。
func pick_a_kind() -> void:
	ok(str(RunFlow.new_run(5, "", 0, {})["phase"]) != "handle", "第一局不问，直接开")
	ok(str(RunFlow.new_run(5, "plain", 0, {"runs": 4})["phase"]) != "handle", "调用方给了开局的照旧不问（测试、自动玩家）")
	var seen: Array = []
	for id in RunData.items():
		if str(RunData.items()[id].get("fam", "")) != "捞" and RunData.usable(str(id)):
			seen.append(str(id))
	var meta := {"runs": 1, "last_fams": ["滚", "摞", "溢", "憋", "套"], "seen_marks": {"items": seen}}
	for seed in 40:
		var s := RunFlow.new_run(seed, "", 0, meta)
		var v := RunFlow.view(s)
		var kinds: Array = v["body"].get("fams", [])
		ok(str(s["phase"]) == "handle" and kinds.size() == 3, "第二局停在开局页，给三类（种子 %d）" % seed)
		if kinds.size() != 3:
			continue
		ok(v["body"]["options"].size() == 1 and not v["can"].has("pick"), "第二局只有普通开局、不能调难度")
		ok(kinds.any(func(k): return not meta["last_fams"].has(k["fam"])), "三类里至少一类上一局没开过")
		var names: Array = kinds.map(func(k): return k["fam"])
		ok(names.size() == 3 and names[0] != names[1] and names[1] != names[2] and names[0] != names[2], "三类各不相同")
		for k in kinds:
			ok(str(k["text"]) != "" and (k["items"] as Array).size() == 3 and str(k["name"]) != str(k["fam"]), "%s 有一句话、三件招牌、给玩家看的名字" % k["fam"])
		var i := seed % 3
		var r := RunFlow.act(s, {"do": "fam", "i": i})
		ok(bool(r["ok"]) and int(RunFlow.view(r["state"])["body"]["fam_i"]) == i, "点第 %d 类选上了" % i)
		var r2 := RunFlow.act(r["state"], {"do": "choose", "i": 0})
		ok(bool(r2["ok"]) and (r2["state"]["fams"] as Array).has(str(kinds[i]["fam"])), "开局以后这一局真开了挑的那一类（%s，开的是 %s）" % [kinds[i]["fam"], r2["state"]["fams"]])
		ok((r2["state"]["fams"] as Array).size() == 4, "还是开四类")
		var cards: Array = RunFlow.view(r2["state"])["top"]["fam_cards"]
		ok(cards.size() == 4 and str(cards[0]["text"]) != "", "路口的画面数据里带着这一局开的几类和各自一句话")
	# 图鉴里见得最少的那一类（这里是打捞，一件没见过）排进三类的次数：挑不挑得到看随机，但出现时要标出来
	var marked := 0
	var offered := 0
	for seed in 60:
		for k in RunFlow.view(RunFlow.new_run(seed, "", 0, meta))["body"].get("fams", []):
			if str(k["fam"]) == "捞":
				offered += 1
				marked += 1 if bool(k["few"]) else 0
	ok(offered >= 20 and marked == offered, "打捞一件没见过：60 局里摆出来 %d 回，都标着见得最少（%d）" % [offered, marked])
	# 旧存档没有这个键，读得进
	var old := RunFlow.new_run(9, "plain", 0, {})
	old.erase("fam_pick")
	ok(preload("res://src/shell/migrate.gd").run(old, RunData.items()) == "" and old.has("fam_pick"), "没有这个键的旧存档照样读得进")


## 重玩 2：开局的解锁是累计的。一局做不到的，几局加起来做到了就开；已经开了的不收回；旧记录能补的补上。
func unlocks_add_up() -> void:
	var need := {}
	for h in RunSys.handles():
		if h.get("need") is Dictionary:
			need[str(h["id"])] = h["need"]
	ok(need.size() == 5, "五种要解锁的开局都写了累计多少")
	var end := func(counts: Dictionary, ransom: bool = false) -> Dictionary:
		var s := RunFlow.new_run(3, "plain", 0, {})
		s["meta_delta"]["end"] = {"kind": "先住下", "handle": "plain", "rank": 0, "won": false, "day": 5, "high": 3, "run": 1, "scraps": 0, "counts": counts, "ransom": ransom}
		return s
	var meta: Dictionary = RunSave.new_meta()
	var half: int = int(need["dou"]["n"]) / 2
	meta = RunSave.merge_meta(meta, end.call({"delivered": half}))
	ok(not meta["unlocked"].has("dou"), "交了 %d 个委托，「别空着」还没开" % half)
	var rows: Array = RunSave.unlock_rows(meta)
	ok(str(rows[0]["id"]) == "dou" and int(rows[0]["have"]) == half, "还差多少的表里，最近的那种排第一（%s %d / %d）" % [rows[0]["name"], int(rows[0]["have"]), int(rows[0]["need"])])
	meta = RunSave.merge_meta(meta, end.call({"delivered": int(need["dou"]["n"]) - half}))
	ok(meta["unlocked"].has("dou") and meta["unlocked_new"] == ["dou"], "下一局再交够，累计到了就开，并且记着是这一局刚开的")
	ok(not RunSave.unlock_rows(meta).any(func(r): return str(r["id"]) == "dou"), "开了的不再列在还差多少里")
	meta = RunSave.merge_meta(meta, end.call({}))
	ok(meta["unlocked"].has("dou") and (meta["unlocked_new"] as Array).is_empty(), "已经开了的不收回")
	ok(RunSave.merge_meta(RunSave.new_meta(), end.call({}, true))["unlocked"].has("ding"), "赎回提手照旧直接开「不滚」")
	var many: Dictionary = RunSave.merge_meta(RunSave.new_meta(), end.call({"nights_won": int(need["ding"]["n"])}))
	ok(many["unlocked"].has("ding"), "赢够晚数也开「不滚」")
	# 旧记录：没有累计数，但以前解锁的留着；拆过的件数当装过的配件，赢过第八晚的局每局算六晚
	var old: Dictionary = RunSave.new_meta()
	old.erase("unlocked_new")
	old["unlocked"] = ["plain", "tao"]
	old["scraps"] = 4
	old["endings"] = ["先住下", "动了一下", "动了一下"]
	var t := RunSave.tally_of(old)
	ok(int(t["parts"]) == 4 and int(t["nights_won"]) == 12, "旧记录补出：配件 %d、赢 %d 晚" % [int(t["parts"]), int(t["nights_won"])])
	var after: Dictionary = RunSave.merge_meta(old, end.call({"parts": 2}))
	ok(after["unlocked"].has("tao") and after["unlocked"].has("gou") == (4 + 2 >= int(need["gou"]["n"])), "旧记录里解锁的留着，补出来的数接着往上加")
	# 这一局还没并进记录时，结局页当场把这一局的也算上
	var live: Dictionary = end.call({"delivered": 1})
	live["delivered"] = 1
	ok(int(RunSave.unlock_rows(RunSave.new_meta(), live).filter(func(r): return str(r["id"]) == "dou")[0]["have"]) == 1, "结局页把这一局刚交的也算进去")
	# 选开局那页写着现在到哪儿了
	var s2 := RunFlow.new_run(5, "", 0, {"runs": 4, "tally": {"delivered": 2}})
	var locked: Array = RunFlow.view(s2)["body"]["options"].filter(func(o): return str(o["id"]) == "dou")
	ok(not locked.is_empty() and str(locked[0]["unlock"]).contains("(2/%d so far" % int(need["dou"]["n"])), "选开局那页写着累计到哪儿了：%s" % (locked[0]["unlock"] if not locked.is_empty() else ""))


## 重玩 3：五个结局各有一句线索；见过的不再给，没见过的给，话里不写条件用的词。
func ending_hints() -> void:
	var all: Array = RunEnd.hints([])
	ok(all.size() == RunEnd.SCENE_OF.size(), "五个结局各一句线索（现在 %d 句）" % all.size())
	for h in all:
		ok(str(h["who"]) != "" and str(h["text"]).length() >= 8 and str(h["text"]).replace(" ", "").length() <= 74, "线索有人说、不长不短：%s：%s" % [h["who"], h["text"]])
		for bad in ["委托", "第八晚", "三件", "赢", "输", "{", "$"]:
			ok(not str(h["text"]).contains(bad), "线索不写条件（「%s」里有「%s」）" % [h["text"], bad])
	var left: Array = RunEnd.hints(["先住下", "动了一下"])
	ok(left.size() == 3, "见过两个，剩三句")
	ok(RunEnd.hints(RunEnd.SCENE_OF.keys()).is_empty(), "都见过就不给了")


## 重玩 4：赢下第八晚，架上每件记「带它赢过」，这种开局记打赢过的最高一档；输了不记；只是记号。
func won_marks() -> void:
	var make := func(won: bool, handle: String, rank: int, ids: Array) -> Dictionary:
		var s := RunFlow.new_run(4, "plain", 0, {})
		s["handle"] = handle
		s["rank"] = rank
		s["shelf"] = []
		for i in ids.size():
			var h := RunShelf.new_item(s, str(ids[i]), 0)
			h["cell"] = i + 1
			s["shelf"].append(h)
		s["day"] = 8
		s["phase"] = "end"
		s["now"] = {"kind": "end", "won": won, "ending": "动了一下" if won else "先住下", "choices": [], "done": false, "swallowed": s["shelf"][0]}
		RunEnd._finish(s)
		return s
	var meta: Dictionary = RunSave.merge_meta(RunSave.new_meta(), make.call(false, "plain", 0, ["gundan", "pingsai"]))
	ok((meta["won_with"] as Array).is_empty() and (meta["handle_best"] as Dictionary).is_empty(), "输了的局不记")
	meta = RunSave.merge_meta(meta, make.call(true, "tao", 2, ["gundan", "pingsai"]))
	ok(meta["won_with"] == ["gundan", "pingsai"] and int(meta["handle_best"].get("tao", -1)) == 2, "赢了：架上两件记上，随便装开局记第 2 档")
	meta = RunSave.merge_meta(meta, make.call(true, "tao", 1, ["gundan", "danzhu"]))
	ok((meta["won_with"] as Array).size() == 3 and int(meta["handle_best"]["tao"]) == 2, "再赢一局低一档的：物品接着记，最高档不往回掉")
	var s2 := RunFlow.new_run(6, "", 0, meta)
	var opts: Array = RunFlow.view(s2)["body"]["options"]
	ok(opts.any(func(o): return str(o["id"]) == "tao" and int(o["best"]) == 2) and opts.any(func(o): return str(o["id"]) == "plain" and int(o["best"]) == -1), "选开局那页带着每种开局赢过的最高档")


## 重玩 5：主线少重复。进过两回的段落隔两局才再出；每局必经、有真选择的那几段进过两回以后只留一句台词、选项照给；
## 有因果的（送包裹、水口收货、谈条件）照旧每局出。
func mainline_rests() -> void:
	var meta := func(run_no: int, id: String, n: int, last: int) -> Dictionary:
		return {"runs": run_no - 1, "seen": [id], "seen_n": {id: n}, "seen_last": {id: last}}
	var at := func(m: Dictionary, day: int) -> Dictionary:
		var s := RunFlow.new_run(77, "plain", 0, m)
		s["day"] = day
		s["step"] = 1
		for name in ["倒倒", "浅浅", "垫子", "隔代", "封口"]:
			if not s["cast"].has(name):
				s["cast"].append(name)
			RunPeople.ensure(s, name)["here"] = true
		return s
	var sc := RunScenesData.by_id("gedai_lowplace")
	ok(RunScenesData._ok(at.call(meta.call(4, "gedai_lowplace", 1, 3), 5), sc), "只进过一回的主线，下一局照出")
	ok(not RunScenesData._ok(at.call(meta.call(4, "gedai_lowplace", 2, 3), 5), sc), "进过两回，上一局刚见过：这一局不出")
	ok(not RunScenesData._ok(at.call(meta.call(5, "gedai_lowplace", 2, 3), 5), sc), "隔一局也还不出")
	ok(RunScenesData._ok(at.call(meta.call(6, "gedai_lowplace", 2, 3), 5), sc), "隔够两局再出")
	var bundle := RunScenesData.by_id("fengkou_bundle")
	ok(RunScenesData._ok(at.call(meta.call(9, "fengkou_bundle", 8, 8), 2), bundle), "送包裹那段有因果，见过多少回都照出")
	ok(not (RunScenesData.by_id("shuikou_deliver").get("repeat") is Dictionary) and not (RunScenesData.by_id("fengkou_terms").get("repeat", {}) as Dictionary).has("gap_runs"), "水口收货、谈条件没挂这条")
	# 今晚照旧、又凑一回里有真选择（第八晚前少崩一根钉子）：进过两回以后照样摆、照样占一步，只是话只留一句，三个选项照给
	for id in ["night8_eve", "day1_again", "day1_again_long"]:
		var full := RunScenesData.by_id(id)
		var day := int(full["when"]["day"][0])
		var m2: Dictionary = meta.call(4, id, 2, 3)
		if id == "day1_again_long":
			m2["dianzi_last"] = 100
		var st: Dictionary = at.call(m2, day)
		if id == "day1_again":
			st["hist"]["dianzi_n"] = 2500
		ok(RunScenesData._ok(st, full), "%s 进过两回以后照样出" % id)
		var short := RunScenesData.version(st, full)
		ok((short["lines"] as Array).size() == 1 and (short["choices"] as Array).size() == (full["choices"] as Array).size() and (full["lines"] as Array).size() > 1,
			"%s 只留一句台词（原来 %d 句），选项还是 %d 个" % [id, (full["lines"] as Array).size(), (full["choices"] as Array).size()])
		var once: Dictionary = at.call(meta.call(3, id, 1, 2), day)
		ok((RunScenesData.version(once, full)["lines"] as Array).size() != 1 or (full["lines"] as Array).size() == 1, "%s 只进过一回的还不换短版" % id)
	var eve8: Dictionary = at.call(meta.call(4, "night8_eve", 2, 3), 8)
	ok(RunMap.roll_options(eve8.duplicate(true)).any(func(o): return str(o.get("pay", {}).get("scene", "")) == "night8_eve"), "第八天路口照样摆今晚照旧")
	eve8["phase"] = "event"
	RunEvents.start_scene(eve8, RunScenesData.by_id("night8_eve"))
	var body: Dictionary = RunFlow.view(eve8)["body"]
	ok((body["choices"] as Array).size() == 3 and (body["choices"] as Array).any(func(c): return str(c["text"]).contains(RunWords.who_show("垫子"))), "进去以后三个选项都在，少崩一根钉子那项还能选")


## 重玩 2 的兜底：合成开局、双配件开局打完够多局也开；还差多少那句写「或者再打几局」。
func unlock_by_runs() -> void:
	var need := {}
	for h in RunSys.handles():
		if h.get("need") is Dictionary:
			need[str(h["id"])] = h["need"]
	ok(int(need["jia"].get("or_runs", 0)) == 8 and int(need["gou"].get("or_runs", 0)) == 10, "合成开局 8 局、双配件开局 10 局兜底")
	var blank := func() -> Dictionary:
		var s := RunFlow.new_run(3, "plain", 0, {})
		s["meta_delta"]["end"] = {"kind": "先住下", "handle": "plain", "rank": 0, "won": false, "day": 5, "high": 3, "run": 1, "scraps": 0, "counts": {}, "ransom": false}
		return s
	var meta: Dictionary = RunSave.new_meta()
	var got := {}
	for k in 10:
		meta = RunSave.merge_meta(meta, blank.call())
		for id in meta["unlocked_new"]:
			got[id] = k + 1
		if k == 6:
			var rows: Array = RunSave.unlock_rows(meta)
			var jia: Dictionary = rows.filter(func(r): return str(r["id"]) == "jia")[0]
			ok(str(jia["left"]) == str(need["jia"]["left"]).replace("{n}", "2") + ", or play 1 more run" and str(rows[0]["id"]) == "jia", "打完 7 局：%s；它排第一（现在第一是 %s）" % [jia["left"], rows[0]["name"]])
	ok(int(got.get("jia", 0)) == 8 and int(got.get("gou", 0)) == 10, "什么都没凑，打完第 8 局开合成、第 10 局开双配件（实际 %s）" % [got])
	ok(not meta["unlocked"].has("dou") and not meta["unlocked"].has("tao"), "没写兜底的不会光靠局数开")
	var s2 := RunFlow.new_run(5, "", 0, {"runs": 5})
	var gou: Array = RunFlow.view(s2)["body"]["options"].filter(func(o): return str(o["id"]) == "gou")
	ok(str(gou[0]["unlock"]).contains("or finish 10 runs") and str(gou[0]["unlock"]).contains("5 runs played"), "选开局页写着兜底和已经打完几局：%s" % gou[0]["unlock"])
