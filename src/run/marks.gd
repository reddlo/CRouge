class_name RunMarks
## 选项后面那句「选了会怎样」（data/story/verbs.json 的 label，主人 12-26：写清选了会怎样）。
## 由后果生成，写手不手写；填真名字真数字，缺哪个就整条不出。一项里动词多的只写两条，先得失后影响；
## 什么都不动的写（没有奖励），只改剧情的写（会影响之后的剧情）；不写「有变化」这类空话。用词照 docs/design/15-plain-text.md。

## 得失类：钱和东西进出。排在前面。
const GAIN_LOSS := ["peek", "money", "gain_item", "lose_item", "pawn", "quest_in", "quest_give", "take_out", "deliver", "gain_part",
	"gain_plank", "debt", "repay", "recall", "away"]
const MAX_MARKS := 2
const NONE := "没有得失"
const STORY := "会影响之后的剧情"
## 这几个动词不出字，但会改变后面的剧情：一项里只有它们时写 STORY。
## help 第三天以后、place 都没有后果（帮人只在第三天定新开的物品；place 没人读），不算（协调者 12-27）。
const STORY_VERBS := ["flag", "unflag", "later", "flag_ever"]

## 标签开关写成真效果。
const TAG_CN := {"沿": "有挡板（圆球滚到这会停）", "尖": "放的块会先戳破气泡", "滑": "不会被减速", "招": "会被对方优先选中",
	"软": "放的块变成泥巴（泥巴不滚还粘球）", "圆": "放的块变成圆球（圆球会滚）", "方": "放的块变成方块（方块不动）", "气": "改成放气泡（贴哪边哪边轻）"}
## 商店开关写成真效果（{who}的店……）。
const STALL_CN := {"half_size1": "一格的物品半价", "free_reroll": "可以免费刷新 %d 次", "goods": "多摆 %d 件物品",
	"first_off": "下一件便宜 %d 金币", "no_heavy": "不卖大物品", "reserve_same_name": "一定摆一件你架上也有的，方便你升级"}


## 一个选项的几句（统筹 12-27 定）：每条前面标好坏，好处「＋」、坏处「－」，好的在前、坏的在后；
## 只说牵动谁、什么时候的（明早谁来、以后碰到谁）不标号，排在中间。好处至多两句，坏处照写，中间那类放得下才写。
## 都不出时，会改后面剧情的写 STORY，否则 NONE。从玩家这边说结果，不说机制名；机制词后面括号跟半句好坏。
static func of_choice(state: Dictionary, now: Array, bind: Dictionary, later: Array = []) -> Array:
	var rows: Array = []  # [{text, side}]：side 1 好、0 中、-1 坏
	var story := not later.is_empty()
	for v in now:
		if not v is Dictionary or v.is_empty():
			continue
		var k := str(v.keys()[0])
		if STORY_VERBS.has(k):
			story = true
		var sm := _story_text(state, k, v[k])
		if sm != "":
			var sd := 1 if k == "help" else side_of(k, v[k])
			rows.append({"text": (GOOD + sm) if sd == 1 else ((BAD + sm) if sd == -1 else sm), "side": sd})
			continue
		var m := of(state, v, bind)
		if m != "":
			rows.append({"text": m, "side": side_of(k, v[k])})
	for lm in _later_marks(state, later, bind):
		rows.append({"text": lm["text"], "side": 1 if bool(lm.get("good", false)) else (-1 if bool(lm["loss"]) else 0)})
	var out: Array = []
	var goods := 0
	for r in rows:
		if int(r["side"]) == 1 and goods < MAX_MARKS and not out.has(r["text"]):
			out.append(r["text"])
			goods += 1
	var bads: Array = rows.filter(func(r): return int(r["side"]) == -1).map(func(r): return r["text"])
	for r in rows:
		if int(r["side"]) == 0 and out.size() + bads.size() < MAX_MARKS + 1 and not out.has(r["text"]):
			out.append(r["text"])
	for t in bads:
		if not out.has(t):
			out.append(t)
	if not out.is_empty():
		return out
	return [NONE]  # 只改剧情、说不清好坏的不再写「会影响之后的剧情」（统筹 12-27）


## 说得清后果的标记：结局要看的那几个写出来（其余标记说不清好坏，不写）。
const FLAG_SAY := {"封口.谈成": "打赢第八晚后，少一个结局可选"}

const GOOD := "＋"
const BAD := "－"


## 这一条对玩家是好（1）、坏（-1）还是只说牵动（0）。
static func side_of(k: String, x: Variant) -> int:
	if k == "switch" and x is Dictionary and str(x.get("who", "me")) == "all" and str(x.get("key", "")) != "nails":
		return 0  # 两边一样变的（双方装水都慢一点），不算好也不算坏
	if is_good(k, x):
		return 1
	if (k == "flag" or k == "flag_ever") and FLAG_SAY.has(str(x)):
		return -1
	if is_loss(k, x) or ["step", "off_tonight", "bench", "person", "lock_inner"].has(k):
		return -1
	if k == "stall" and x is Dictionary and ((str(x.get("mod", "")) == "price" and int(x.get("v", 1)) > 0) or str(x.get("mod", "")) == "no_heavy"):
		return -1
	return 0


## 对玩家是坏处的：花钱、丢东西、欠债、送走、第八晚钉子多、对方变强、我方变弱。
static func is_loss(k: String, x: Variant) -> bool:
	match k:
		"money":
			return int(x) < 0
		"lose_item", "pawn", "debt", "away", "quest_give":
			return true
		"switch":
			if not x is Dictionary:
				return false
			var who := str(x.get("who", "me"))
			var v: Variant = x.get("v", 0)
			var n := int(v) if (v is int or v is float) else 0
			match str(x.get("key", "")):
				"nails":
					return n > 0
				"call_ticks":
					return (who == "foe" and n < 10) or (who == "me" and n > 10)
				"flat", "pct", "speed", "belly", "plank":
					return (who == "foe" and n > 0) or (who == "me" and n < 0)
				"calls_need":
					return who == "me" or who == "all"
	return false


## 之后才发生的得失也写出来（17 第二节 6：能写真结果就写真结果），前面带什么时候：[{text, loss}]。
## 送到以后给的钱已经算在委托的报酬里（委托栏写的就是总数），这里不再写一遍（审查四 4）。
static func _later_marks(state: Dictionary, later: Array, bind: Dictionary) -> Array:
	var out: Array = []
	for l in later:
		if not l is Dictionary:
			continue
		var after := str(l.get("after", ""))
		var when := _after_when(state, after)
		for v in l.get("do", []):
			if not v is Dictionary or v.is_empty():
				continue
			var k := str(v.keys()[0])
			if k == "money" and after.begins_with("delivered:") and int(v[k]) > 0:
				continue
			var t := _text(state, k, v[k], bind).trim_prefix("这一局")
			var w := when
			if k == "stall":
				# 下文里的期限从那天算起：「明天起……今天」会打架，改成「明天」「连着两天」
				var days := int(v[k].get("days", 0)) if v[k] is Dictionary else 0
				t = t.replace("今天", "").replace("到明晚为止", "连着两天")
				if days == 1 and w == "明天起":
					w = "明天"
			if after.begins_with("stall:") and k == "stall":
				t = t.trim_prefix(_shop_of(RunWords.who_show(after.get_slice(":", 1))))  # 别念两遍店名
			if t != "":
				var sd := side_of(k, v[k])
				out.append({"text": (GOOD if sd == 1 else (BAD if sd == -1 else "")) + "%s，%s" % [w, t], "loss": sd == -1, "good": sd == 1})
	return out  # 只说一句话的下文（明早谁来找你）说不清好坏，不写（统筹 12-27）


## 只有一句话的下文：说清什么时候、谁来（不说好坏）。
static func _later_when(state: Dictionary, l: Dictionary) -> String:
	var after := str(l.get("after", ""))
	var who := str(l.get("say", {}).get("who", ""))
	var name := RunWords.who_show(who) if who != "" and not who.begins_with("$") else ""
	var arg := after.get_slice(":", 1) if after.contains(":") else ""
	match after.get_slice(":", 0):
		"next_morning":
			return "明早%s会来找你" % name if name != "" else "明早会有下文"
		"meet":
			return "下回碰到%s时会有下文" % RunWords.who_show(arg) if arg != "" else ""
		"stall":
			return "下回去%s时会有下文" % _shop_of(RunWords.who_show(arg)) if arg != "" else ""
		"in_days":
			return "第 %d 天会有下文" % (int(state.get("day", 1)) + int(arg)) if arg.is_valid_int() else ""
		"day":
			return "第 %d 天会有下文" % int(arg) if arg.is_valid_int() and int(arg) > int(state.get("day", 1)) else ""
		"returned":
			return "东西回来那天会有下文"
		"delivered":
			return "送到以后会有下文"
		"expired":
			return "委托过期那天会有下文"
		"due_eve":
			return "委托到期前一天会有提醒"
		"debt_due", "debt_grown":
			return "欠账到期那天会有下文"
		"next_step":
			return "下一处就会有下文"
	return ""


## 帮人、写标记这类不出字的动词，能查到后果的写出来：牵动谁、什么时候，不说好坏。查不到返回空串。
static func _story_text(state: Dictionary, k: String, x: Variant) -> String:
	match k:
		"help":
			var who := str(x)
			if who == "" or who.begins_with("$"):
				return ""
			# 统筹 12-27：小字写当场给的好处；「第三天按帮的次数定新开哪类物品」只在名词解释里讲
			var rw := RunVerbs.help_reward(who)
			var k2 := str(rw.keys()[0])
			if k2 == "stall":
				return "%s到明晚为止每件便宜 1 金币" % _shop_of(RunWords.who_show(who))
			return "%s送你一件 1 格的小物品" % RunWords.who_show(who)
		"flag", "flag_ever":
			return str(FLAG_SAY.get(str(x), ""))  # 统筹 12-27：「以后会再碰到谁」说不清好坏，不写（读它的场面照旧，见 _flag_reader）
	return ""


## 这个标记以后谁会读：别的场面要它才出（写「以后会再碰到谁」）、结局要它（写「结局会有下文」）、
## 别的场面有它就不出（写「以后不会再碰到谁的这件事」）。写它的场面自己读（读了就不再出）不算。
static func _flag_reader(f: String) -> String:
	var key := "\"%s\"" % f
	var who := ""
	var gone := ""
	var ending := false
	for sc in RunData.get_all()["scenes"]:
		if JSON.stringify(sc.get("choices", []).map(func(c): return c.get("now", []))).contains(key):
			continue
		var w: Dictionary = sc.get("when", {})
		var pos := JSON.stringify([w.get("flags_all", []), w.get("flags_any", []), sc.get("choices", []).map(func(c): return c.get("need", []))]).contains(key)
		var neg := JSON.stringify(w.get("flags_none", [])).contains(key)
		var cast: Array = sc.get("cast", [])
		if str(sc["id"]).begins_with("ending_"):
			ending = ending or JSON.stringify(w).contains(key)  # 结局按标记分走哪条，有它没它都算下文
		elif pos and who == "" and not cast.is_empty():
			who = str(cast[0])
		elif neg and gone == "" and not cast.is_empty():
			gone = str(cast[0])
	if who != "":
		return "以后会再碰到%s" % RunWords.who_show(who)
	if ending:
		return "结局会有下文"
	return "以后不会再碰到%s的这件事" % RunWords.who_show(gone) if gone != "" else ""


## 一个后果一句，带括号；不出或缺数据返回空串。
static func of(state: Dictionary, v: Dictionary, bind: Dictionary) -> String:
	var k := str(v.keys()[0])
	var t := _text(state, k, v[k], bind)
	if t == "":
		return ""
	var side := side_of(k, v[k])
	return (GOOD if side == 1 else (BAD if side == -1 else "")) + t


static func _text(state: Dictionary, k: String, x: Variant, bind: Dictionary) -> String:
	match k:
		"money":
			return ("得 %d 金币" if int(x) > 0 else "花 %d 金币") % absi(int(x)) if int(x) != 0 else ""
		"gain_item":
			if x is Dictionary and bool(x.get("tonight_only", false)):
				var sz: Variant = x.get("size", null)
				return "借到一件%s物品，只借今晚，明早归还" % (" %d 格的" % int(sz) if sz != null else "")  # 盲评：借的是什么没写
			var size: Variant = x.get("size", null) if x is Dictionary else null
			return "得到一件%s物品" % (" %d 格的" % int(size) if size != null else "")
		"lose_item":
			return _with(_n(state, bind, x), "交出%s")
		"pawn":
			if not x is Dictionary:
				return ""
			return _with(_n(state, bind, x.get("item", "")), "%s押给" + RunWords.who_show(str(x.get("to", ""))) + "（以后能花钱赎回）")
		"quest_in":
			var q := RunQuests.resolve(x.get("quest") if x is Dictionary else x, state)
			var into := "你的一件大物品" if not x is Dictionary or str(x.get("into", "pick")) == "pick" else _n(state, bind, x["into"])
			if str(q.get("name", "")) == "" or into == "":
				return ""
			# 念读时读者分不清是送人还是塞自己的东西（协调者 12-27）：先写送给谁，再写路上装在哪
			var to := str(RunMap.recipient(state, q).get("to", q.get("to", "")))
			var whom := "你挑的一位" if to == "任选" else RunWords.who_show(to) + _who_is(to) if to != "" and not to.begins_with("$") else ""
			var send := "送给%s，" % whom if whom != "" else ""
			return "接下委托「%s」：%s路上先装在%s里" % [q.get("name", ""), send, into]
		"quest_give":
			return _with(str(RunQuests.resolve(x).get("name", "")), "交出委托「%s」")
		"take_out":
			var nm := _n(state, bind, x)
			var inner := _inner(state, bind, x)
			return "把%s从%s里拿出来" % [inner, nm] if nm != "" and inner != "" else ""
		"nest":
			var a := _n(state, bind, x.get("uid", ""))
			var b := _n(state, bind, x.get("into", ""))
			if a == "你挑的物品" and b == "你挑的物品":
				return "把一件小物品放进一件大物品里"  # 盲评：「把你挑的物品放进你挑的物品里」像没填完
			return "把%s放进%s里" % [a, b] if a != "" and b != "" else ""
		"tier_up":
			return _with(_n(state, bind, x), "%s升一级")
		"dent":
			var who := _n(state, bind, x.get("who", ""))
			var dn := str(RunSys.dent_info(str(x.get("dent", x.get("id", "")))).get("name", ""))
			if who == "" or dn == "":
				return ""
			return "%s得到强化「%s」%s" % [who, dn, _dent_say(str(x.get("dent", x.get("id", ""))))]
		"flaw_off":
			var fw := _n(state, bind, x.get("who", ""))
			if fw == "":
				return ""
			var to := str(x.get("to", "arch")) if x is Dictionary else "arch"
			if to == "arch":
				return "去掉%s的缺陷，缺陷挂到你身上（以后不能亲自顶板或多送委托）" % fw  # 拱占着：need arch_free 的选项都选不了
			return "去掉%s的缺陷，缺陷交给%s" % [fw, RunWords.who_show(to)]
		"off_tonight", "bench":
			return _with(_n(state, bind, x), "%s今晚不上场")
		"switch":
			return _switch(state, x, bind) if x is Dictionary else ""
		"lock_inner":
			return _with(_n(state, bind, x), "%s里面的东西以后拿不出来")
		"arch":
			if str(x) == "carry":
				return "以后能多送一件委托"
			var parts: Array = RunVerbs.arch_switches(str(x)).map(func(w): return _switch(state, w, bind).trim_prefix("今晚")).filter(func(t): return t != "")
			return "你今晚亲自顶板" + ("，" + "，".join(parts) if not parts.is_empty() else "")
		"foe":
			return "今晚的对手换成它"
		"person":
			return _person(x) if x is Dictionary else ""
		"stall":
			return _stall(x) if x is Dictionary else ""
		"step":
			return "今天少逛一处"
		"peek":
			return "得知明晚的对手和它的招" if str(x) == "next_trick" else "得知明晚的对手是谁"
		"fam_open":
			return "商店里会多出新的一类物品"
		"gain_plank":
			var pn := str(RunPlanks.row(str(x.get("id", ""))).get("name", "")) if x is Dictionary else ""
			if pn == "":
				return ""
			return ("花 %d 金币，得到木板「%s」" % [int(x["price"]), pn]) if int(x.get("price", 0)) > 0 else "得到木板「%s」" % pn
		"quest_double":
			return _with(_n(state, bind, x), "%s里的委托效果翻倍")
		"gain_part":
			return "得到一个配件"
		"away":
			if not x is Dictionary or _n(state, bind, x["item"]) == "":
				return ""
			var gone := "%s离开 %d 天" % [_n(state, bind, x["item"]), int(x.get("days", 1))]
			var backs: Array = []
			for b in x.get("back", []) if x.get("back") is Array else []:
				if b is Dictionary and not b.is_empty() and str(b.keys()[0]) == "dent":
					var dn := str(RunSys.dent_info(str(b["dent"].get("dent", ""))).get("name", ""))
					if dn != "":
						backs.append("回来时得到强化「%s」%s" % [dn, _dent_say(str(b["dent"].get("dent", "")))])  # 寄存回来给的好处也写上（盲评：nazhe_keep 只写离开）
				elif b is Dictionary and not b.is_empty() and str(b.keys()[0]) == "money" and int(b["money"]) < 0:
					backs.append("取回时要付 %d 金币" % absi(int(b["money"])))
			return gone + ("，" + "，".join(backs) if not backs.is_empty() else "")
		"debt":
			if not x is Dictionary:
				return ""
			if int(x["money"]) <= 0:
				return "%d 天后要还 %d 金币" % [int(x["days"]), int(x["repay"])]  # 赊东西的：不写「借 0 金币」
			return "借 %d 金币，%d 天后还 %d 金币" % [int(x["money"]), int(x["days"]), int(x["repay"])]
		"repay":
			var d: Variant = state.get("debt")
			if not d is Dictionary:
				return ""
			return "还 %d 金币" % int(d["repay"]) if str(x) == "true" else _with(_n(state, bind, x), "拿%s抵债")
		"recall":
			return _with(_n(state, bind, x), "取回%s")
		"high":
			return "还能输的次数 %s%d" % ["−" if int(x) > 0 else "+", absi(int(x))]
		"plank":
			return "铺一块木板"
		"wild":
			return "打一场路边战斗"
		"deliver":
			var qid := str(x.get("quest", "")) if x is Dictionary else str(RunShelf.get_item(state, int(x)).get("quest", ""))
			return _with(str(RunQuests.by_id(qid, state).get("name", "")), "交出委托「%s」")
	return ""


static func _with(name: String, fmt: String) -> String:
	return fmt % name if name != "" else ""


## 开关写真效果：「这件今晚快 10%」「今晚对方的物品都慢一点」。
static func _switch(state: Dictionary, x: Dictionary, bind: Dictionary) -> String:
	var who := str(x.get("who", "me"))
	var whose := "你"  # 从玩家这边说（统筹 12-27）：「今晚你放的块重量 +4%」
	if who.begins_with("$"):
		whose = _n(state, bind, who)
		if whose == "":
			return ""
	elif who == "foe":
		whose = "对方"
	elif who == "all":
		whose = "双方"
	var span := "今晚" if str(x.get("span", "tonight")) == "tonight" else "这一局"
	var sub := span + whose
	var v: Variant = x.get("v", 0)
	var n := int(v) if (v is int or v is float) else 0
	match str(x.get("key", "")):
		"flat":
			return "%s放的每块%s %d" % [sub, "重量 +" if n > 0 else "重量 −", absi(n)] if n != 0 else ""
		"pct", "belly", "plank":
			return "%s放的块重量 %s%d%%" % [sub, "+" if n > 0 else "−", absi(n)] if n != 0 else ""  # 第六轮试玩一 5：「重 25%」少字
		"speed":
			return "%s触发%s %d%%" % [sub, "快" if n > 0 else "慢", absi(n)] if n != 0 else ""  # 盲评：只写「快 4%」看不懂快什么
		"start_water":
			return "%s开场就装满水（开场先触发）" % sub
		"tags":
			var t := str(TAG_CN.get(str(v), ""))
			return "%s%s" % [sub, t] if t != "" else ""
		"nailed":
			return "%s放的块都会被固定（推不走）" % sub
		"split":
			return "%s每个块分成两份放（总重不变）" % sub
		"arms":
			var sd: String = {"all": "双方", "foe": "对方", "me": "你"}.get(who, "你")
			if not v is Array or (v as Array).size() != 3:
				return ""
			return "%s%s外侧的重量算 %d 倍" % [span, sd, int(v[2])]  # 盲评：三段倍数一串读不懂，只写最要紧的外侧
		"call_ticks":
			var side: String = {"all": "双方", "foe": "对方", "me": "你"}.get(who, "你")
			return "%s%s装水都%s一点" % [span, side, "慢" if n > 10 else "快"] if n != 10 else ""
		"nails":
			return ("第八晚要多崩 %d 根钉子，更难赢" % n if n > 0 else "第八晚少崩 %d 根钉子，更好赢" % absi(n)) if n != 0 else ""
		"calls_need":
			var side2: String = {"all": "双方", "foe": "对方", "me": "你"}.get(who, "你")
			return "%s%s要装满 %d 桶水才赢" % [span, side2, n]
		"money":
			return "剩余金币%s %d" % ["+" if n > 0 else "−", absi(n)] if n != 0 else ""
	return ""


static func _person(x: Dictionary) -> String:
	var who := str(x.get("who", ""))
	if who == "" or who.begins_with("$"):
		return ""
	who = RunWords.who_show(who)
	match str(x.get("key", "")):
		"closed":
			var days := int(x.get("days", 1))
			return "%s明天不开门" % who if days <= 1 else "%s %d 天不开门" % [who, days]
		"shy":
			return "%s躲你 %d 天" % [who, maxi(1, int(x.get("days", 1)))]
		"away":
			return "%s这一局不再出现" % who
		"hollow":
			return "%s这一局说话没人听见" % who
	return ""


## 「某某的店」：显示名以「的」结尾的（记账的）不再多一个的。
static func _shop_of(who: String) -> String:
	return who + ("店" if who.ends_with("的") else "的店")


static func _stall(x: Dictionary) -> String:
	var who := str(x.get("who", ""))
	var mod := str(x.get("mod", ""))
	var v := int(x.get("v", 1))
	var days := int(x.get("days", 0))
	var span := "，这一局"
	if days == 1:
		span = "，今天"
	elif days == 2:
		span = "，到明晚为止"
	elif days > 2:
		span = "，接下来 %d 天" % days
	if who == "" or who.begins_with("$"):
		return ""
	who = RunWords.who_show(who)
	if mod == "price":
		return "%s%s每件%s %d 金币" % [_shop_of(who), span.trim_prefix("，"), "便宜" if v < 0 else "贵", absi(v)] if v != 0 else ""
	if not STALL_CN.has(mod):
		return ""
	var fmt := str(STALL_CN[mod])
	return "%s%s%s" % [_shop_of(who), span.trim_prefix("，"), fmt % absi(v) if fmt.contains("%d") else fmt]


## 物品名：还没挑的 choose 变量写「你挑的物品」；绑不到返回空串（这一句不出）。
static func _n(state: Dictionary, bind: Dictionary, r: Variant) -> String:
	var key := str(r).trim_prefix("$")
	if bool(bind.get(key + ".choose", false)) and int(bind.get(key, 0)) == 0:
		return "你挑的物品"
	if RunVerbs.is_inner(bind, r):
		return _inner(state, bind, r)
	var h := RunVerbs.item_of(state, bind, r)
	if h.is_empty():
		var u := RunVerbs.ref(bind, r)
		for a in state.get("away", []):
			if int(a["item"].get("uid", -1)) == u and u > 0:
				h = a["item"]  # 寄在别人那儿的（「当场取回」）：名字照样写出来
	return str(RunData.item(str(h.get("id", ""))).get("name", "")) if not h.is_empty() else ""


static func _inner(state: Dictionary, bind: Dictionary, r: Variant) -> String:
	var h := RunVerbs.item_of(state, bind, r)
	if h.is_empty() or not h.get("inner") is Dictionary:
		return ""
	return str(RunData.item(str(h["inner"]["id"])).get("name", ""))


## 对玩家是好处的：得钱、得东西、强化、木板、配件、升级、当晚或这一局的加成、店里优惠、知道明晚的对手、接委托（送到有报酬）。
static func is_good(k: String, x: Variant) -> bool:
	match k:
		"money":
			return int(x) > 0
		"help", "gain_item", "gain_part", "gain_plank", "dent", "tier_up", "flaw_off", "recall", "peek", "quest_in", "deliver", "fam_open", "quest_double", "take_out", "arch":
			return true
		"switch":
			return not RunMarks.is_loss(k, x)
		"stall":
			if not x is Dictionary:
				return false
			var mod := str(x.get("mod", ""))
			return (mod == "price" and int(x.get("v", 1)) < 0) or ["goods", "free_reroll", "first_off", "half_size1", "reserve_same_name"].has(mod) and int(x.get("v", 1)) > 0
		"debt":
			return x is Dictionary and int(x.get("money", 0)) > 0
	return false


## 强化名字后面跟一句它管什么（盲评：「跟右形」「挡板」没人看得懂）；说明太长就不跟。
static func _dent_say(id: String) -> String:
	var t := str(RunSys.dent_info(id).get("text", "")).trim_suffix("。")
	return "：" + t if t != "" and t.length() <= 30 else ""


## 下文里的得失前面写什么时候（盲评：「之后，得 1 金币」不知道是什么时候）。
static func _after_when(state: Dictionary, after: String) -> String:
	var arg := after.get_slice(":", 1) if after.contains(":") else ""
	match after.get_slice(":", 0):
		"next_morning":
			return "明天起"
		"delivered":
			return "送到以后"
		"meet":
			return "下回碰到%s时" % RunWords.who_show(arg) if arg != "" and not arg.begins_with("$") else "下回碰到它时"
		"stall":
			return "下回去%s时" % _shop_of(RunWords.who_show(arg)) if arg != "" else "下回逛店时"
		"in_days":
			return "第 %d 天" % (int(state.get("day", 1)) + int(arg)) if arg.is_valid_int() else "过几天"
		"day":
			return "第 %d 天" % int(arg) if arg.is_valid_int() else "以后"
		"returned":
			return "东西回来那天"
		"expired":
			return "委托过期那天"
		"due_eve":
			return "委托到期前一天"
		"debt_due", "debt_grown":
			return "欠账到期那天"
		"next_step":
			return "下一处"
	return "以后"


## 收件人后面带一句它是谁（统筹 12-27：「送给大夫掂掂（拿药盘称东西的）」），从 roles.json 的 is 取。
static func _who_is(who: String) -> String:
	var p: Dictionary = RunWords._json("roles").get("people", {}).get(who, {})
	var t := str(p.get("is", ""))
	return "（%s）" % t if t != "" else ""
