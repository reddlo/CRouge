class_name RunMarks
## 选项后面那句「选了会怎样」（data/story/verbs.json 的 label，主人 12-26：写清选了会怎样）。
## 由后果生成，写手不手写；填真名字真数字，缺哪个就整条不出。一项里动词多的只写两条，先得失后影响；
## 什么都不动的写（没有奖励），只改剧情的写（会影响之后的剧情）；不写「有变化」这类空话。用词照 docs/design/15-plain-text.md。

## 得失类：钱和东西进出。排在前面。
const GAIN_LOSS := ["peek", "money", "gain_item", "lose_item", "pawn", "quest_in", "quest_give", "take_out", "deliver", "gain_part",
	"gain_plank", "debt", "repay", "recall", "away"]
const MAX_MARKS := 2
const NONE := "Nothing gained or lost"
const STORY := "Changes the story later"
## 这几个动词不出字，但会改变后面的剧情：一项里只有它们时写 STORY。
## help 第三天以后、place 都没有后果（帮人只在第三天定新开的物品；place 没人读），不算（协调者 12-27）。
const STORY_VERBS := ["flag", "unflag", "later", "flag_ever"]

## 标签开关写成真效果。
const TAG_CN := {"沿": "a wall (balls stop here)", "尖": "blocks pop bubbles first", "滑": "can't be slowed", "招": "they pick this one first",
	"软": "drops mud (balls stick to it)", "圆": "drops balls (balls roll)", "方": "drops blocks (they stay put)", "气": "drops bubbles (lifts that zone)"}
## 商店开关写成真效果（店名: ……）。带单复数的见 _stall_fx。
const STALL_CN := {"half_size1": "1-slot items are half price", "free_reroll": "", "goods": "",
	"first_off": "", "no_heavy": "no big items", "reserve_same_name": "sells one you own, so you can merge"}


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
			sm = _cap(sm)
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
const FLAG_SAY := {"封口.谈成": "One less ending after Night 8"}

const GOOD := "+"
const BAD := "-"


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


## 句首大写（「The one you pick sits out tonight」）。
static func _cap(t: String) -> String:
	return t.substr(0, 1).to_upper() + t.substr(1)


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
			var t := ""
			var w := when
			if k == "stall":
				# 下文里的期限从那天算起：「Starting tomorrow ... today」会打架，改成「Tomorrow」「for 2 days」；进店那条别念两遍店名
				var days := int(v[k].get("days", 0)) if v[k] is Dictionary else 0
				t = _stall(v[k], true, after.begins_with("stall:")) if v[k] is Dictionary else ""
				if days == 1 and after == "next_morning":
					w = "Tomorrow"
			elif k == "switch" and v[k] is Dictionary:
				t = _switch(state, v[k], bind, "" if str(v[k].get("span", "tonight")) != "tonight" else "Tonight")
			else:
				t = _text(state, k, v[k], bind)
			if t != "":
				var sd := side_of(k, v[k])
				out.append({"text": (GOOD if sd == 1 else (BAD if sd == -1 else "")) + ("%s, %s" if t.contains(": ") else "%s: %s") % [w, t], "loss": sd == -1, "good": sd == 1})
	return out  # 只说一句话的下文（明早谁来找你）说不清好坏，不写（统筹 12-27）


## 只有一句话的下文：说清什么时候、谁来（不说好坏）。
static func _later_when(state: Dictionary, l: Dictionary) -> String:
	var after := str(l.get("after", ""))
	var who := str(l.get("say", {}).get("who", ""))
	var name := RunWords.who_show(who) if who != "" and not who.begins_with("$") else ""
	var arg := after.get_slice(":", 1) if after.contains(":") else ""
	match after.get_slice(":", 0):
		"next_morning":
			return "%s finds you in the morning" % name if name != "" else "More in the morning"
		"meet":
			return "More when you meet %s again" % RunWords.who_show(arg) if arg != "" else ""
		"stall":
			return "More next time at %s" % RunWords.shop_name(arg) if arg != "" else ""
		"in_days":
			return "More on day %d" % (int(state.get("day", 1)) + int(arg)) if arg.is_valid_int() else ""
		"day":
			return "More on day %d" % int(arg) if arg.is_valid_int() and int(arg) > int(state.get("day", 1)) else ""
		"returned":
			return "More when it comes back"
		"delivered":
			return "More after you deliver it"
		"expired":
			return "More if the delivery runs out"
		"due_eve":
			return "A reminder the day before it's due"
		"debt_due", "debt_grown":
			return "More when the debt is due"
		"next_step":
			return "More at your next stop"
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
				return "%s: 1 coin off till tomorrow night" % RunWords.shop_name(who)
			return "%s gives you a 1-slot item" % RunWords.who_show(who)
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
		return "You'll see %s again" % RunWords.who_show(who)
	if ending:
		return "Changes the ending"
	return "%s won't bring this up again" % RunWords.who_show(gone) if gone != "" else ""


## 一个后果一句，带括号；不出或缺数据返回空串。
static func of(state: Dictionary, v: Dictionary, bind: Dictionary) -> String:
	var k := str(v.keys()[0])
	var t := _text(state, k, v[k], bind)
	if t == "":
		return ""
	var side := side_of(k, v[k])
	return (GOOD if side == 1 else (BAD if side == -1 else "")) + _cap(t)


static func _text(state: Dictionary, k: String, x: Variant, bind: Dictionary) -> String:
	match k:
		"money":
			return ("Get %s" if int(x) > 0 else "Pay %s") % Plural.of(absi(int(x)), "coin") if int(x) != 0 else ""
		"gain_item":
			if x is Dictionary and bool(x.get("tonight_only", false)):
				var sz: Variant = x.get("size", null)
				return "Borrow %s for tonight only" % _item_of_size(sz)  # 盲评：借的是什么没写
			var size: Variant = x.get("size", null) if x is Dictionary else null
			return "Get %s" % _item_of_size(size)
		"lose_item":
			return _with(_n(state, bind, x), "Give up %s")
		"pawn":
			if not x is Dictionary:
				return ""
			return _with(_n(state, bind, x.get("item", "")), "Leave %s with " + RunWords.who_show(str(x.get("to", ""))) + " (buy it back later)")
		"quest_in":
			var q := RunQuests.resolve(x.get("quest") if x is Dictionary else x, state)
			var into := "a big item" if not x is Dictionary or str(x.get("into", "pick")) == "pick" else _n(state, bind, x["into"])
			if str(q.get("name", "")) == "" or into == "":
				return ""
			# 念读时读者分不清是送人还是塞自己的东西（协调者 12-27）：先写送给谁，再写路上装在哪
			var to := str(RunMap.recipient(state, q).get("to", q.get("to", "")))
			var whom := "anyone you pick" if to == "任选" else RunWords.who_show(to) + _who_is(to) if to != "" and not to.begins_with("$") else ""
			var send := " to %s" % whom if whom != "" else ""
			return "Deliver %s%s. Carry it in %s." % [q.get("name", ""), send, into]
		"quest_give":
			return _with(str(RunQuests.resolve(x).get("name", "")), "Hand over %s")
		"take_out":
			var nm := _n(state, bind, x)
			var inner := _inner(state, bind, x)
			return "Take %s out of %s" % [inner, nm] if nm != "" and inner != "" else ""
		"nest":
			var a := _n(state, bind, x.get("uid", ""))
			var b := _n(state, bind, x.get("into", ""))
			if a == PICKED and b == PICKED:
				return "Put a small item inside a big one"  # 盲评：「把你挑的物品放进你挑的物品里」像没填完
			return "Put %s inside %s" % [a, b] if a != "" and b != "" else ""
		"tier_up":
			return _with(_n(state, bind, x), "%s goes up 1 level")
		"dent":
			var who := _n(state, bind, x.get("who", ""))
			var dn := str(RunSys.dent_info(str(x.get("dent", x.get("id", "")))).get("name", ""))
			if who == "" or dn == "":
				return ""
			return "%s gets the %s perk%s" % [who, dn, _dent_say(str(x.get("dent", x.get("id", ""))))]
		"flaw_off":
			var fw := _n(state, bind, x.get("who", ""))
			if fw == "":
				return ""
			var to := str(x.get("to", "arch")) if x is Dictionary else "arch"
			if to == "arch":
				return "Remove the flaw on %s. You carry it now, so no holding the board or extra deliveries." % fw  # 拱占着：need arch_free 的选项都选不了
			return "Move the flaw on %s to %s" % [fw, RunWords.who_show(to)]
		"off_tonight", "bench":
			return _with(_n(state, bind, x), "%s sits out tonight")
		"switch":
			return _switch(state, x, bind) if x is Dictionary else ""
		"lock_inner":
			return _with(_n(state, bind, x), "Whatever is inside %s stays in")
		"arch":
			if str(x) == "carry":
				return "You can carry 1 more delivery"
			var parts: Array = RunVerbs.arch_switches(str(x)).map(func(w): return _switch(state, w, bind, "")).filter(func(t): return t != "")
			return "You hold the board tonight" + (". " + ". ".join(parts) if not parts.is_empty() else "")
		"foe":
			return "It becomes tonight's rival"
		"person":
			return _person(x) if x is Dictionary else ""
		"stall":
			return _stall(x) if x is Dictionary else ""
		"step":
			return "1 less stop today"
		"peek":
			return "See tomorrow's rival and its trick" if str(x) == "next_trick" else "See who tomorrow's rival is"
		"fam_open":
			return "Shops get a new kind of item"
		"gain_plank":
			var pn := str(RunPlanks.row(str(x.get("id", ""))).get("name", "")) if x is Dictionary else ""
			if pn == "":
				return ""
			return ("Pay %s, get the %s" % [Plural.of(int(x["price"]), "coin"), pn]) if int(x.get("price", 0)) > 0 else "Get the %s" % pn
		"quest_double":
			return _with(_n(state, bind, x), "The delivery in %s counts twice")
		"gain_part":
			return "Get a part"
		"away":
			if not x is Dictionary or _n(state, bind, x["item"]) == "":
				return ""
			var gone := "%s is gone for %s" % [_n(state, bind, x["item"]), Plural.of(int(x.get("days", 1)), "day")]
			var backs: Array = []
			for b in x.get("back", []) if x.get("back") is Array else []:
				if b is Dictionary and not b.is_empty() and str(b.keys()[0]) == "dent":
					var dn := str(RunSys.dent_info(str(b["dent"].get("dent", ""))).get("name", ""))
					if dn != "":
						backs.append("Comes back with the %s perk%s" % [dn, _dent_say(str(b["dent"].get("dent", "")))])  # 寄存回来给的好处也写上（盲评：nazhe_keep 只写离开）
				elif b is Dictionary and not b.is_empty() and str(b.keys()[0]) == "money" and int(b["money"]) < 0:
					backs.append("Pay %s to get it back" % Plural.of(absi(int(b["money"])), "coin"))
			return gone + (". " + ". ".join(backs) if not backs.is_empty() else "")
		"debt":
			if not x is Dictionary:
				return ""
			if int(x["money"]) <= 0:
				return "Pay %s in %s" % [Plural.of(int(x["repay"]), "coin"), Plural.of(int(x["days"]), "day")]  # 赊东西的：不写「借 0 金币」
			return "Borrow %s. Pay back %d in %s." % [Plural.of(int(x["money"]), "coin"), int(x["repay"]), Plural.of(int(x["days"]), "day")]
		"repay":
			var d: Variant = state.get("debt")
			if not d is Dictionary:
				return ""
			return "Pay back %s" % Plural.of(int(d["repay"]), "coin") if str(x) == "true" else _with(_n(state, bind, x), "Give %s to pay the debt")
		"recall":
			return _with(_n(state, bind, x), "Get %s back")
		"high":
			return "Losses you can take %s%d" % ["-" if int(x) > 0 else "+", absi(int(x))]
		"plank":
			return "Lay a plank"
		"wild":
			return "Fight a roadside fight"
		"deliver":
			var qid := str(x.get("quest", "")) if x is Dictionary else str(RunShelf.get_item(state, int(x)).get("quest", ""))
			return _with(str(RunQuests.by_id(qid, state).get("name", "")), "Hand over %s")
	return ""


static func _with(name: String, fmt: String) -> String:
	return fmt % name if name != "" else ""


## 开关写真效果：「Tonight, your items run 10% faster」。span 省略就照 x.span 写；传空串不写时间。
static func _switch(state: Dictionary, x: Dictionary, bind: Dictionary, span: Variant = null) -> String:
	var who := str(x.get("who", "me"))
	var item := ""  # 指着某一件时：它的名字（动词用单数）
	if who.begins_with("$"):
		item = _n(state, bind, who)
		if item == "":
			return ""
		who = "item"
	if span == null:
		span = "Tonight" if str(x.get("span", "tonight")) == "tonight" else "This run"
	var items: String = str({"foe": "their items", "all": "all items", "me": "your items"}.get(who, item))  # 从玩家这边说（统筹 12-27）
	var blocks: String = str({"foe": "their blocks", "all": "all blocks", "me": "your blocks"}.get(who, "blocks from %s" % item))
	var side: String = str({"foe": "their", "all": "both sides'", "me": "your"}.get(who, "your"))
	var v: Variant = x.get("v", 0)
	var n := int(v) if (v is int or v is float) else 0
	var t := ""
	match str(x.get("key", "")):
		"flat":
			t = "%s weigh %s%d each" % [blocks, "+" if n > 0 else "-", absi(n)] if n != 0 else ""
		"pct", "belly", "plank":
			t = "%s weigh %s%d%%" % [blocks, "+" if n > 0 else "-", absi(n)] if n != 0 else ""  # 第六轮试玩一 5
		"speed":
			var verb := "run" if item == "" else "runs"
			t = "%s %s %d%% %s" % [items, verb, absi(n), "faster" if n > 0 else "slower"] if n != 0 else ""  # 盲评：只写「快 4%」看不懂快什么
		"start_water":
			t = "%s %s at the start" % [items, "trigger" if item == "" else "triggers"]
		"tags":
			var tag := str(TAG_CN.get(str(v), ""))
			t = "%s: %s" % [items, tag] if tag != "" else ""
		"nailed":
			t = "%s get pinned" % blocks
		"split":
			t = "%s: each block drops as 2 halves" % items
		"arms":
			if not v is Array or (v as Array).size() != 3:
				return ""
			t = "%s Outer zone counts x%d" % [side, int(v[2])]  # 盲评：三段倍数一串读不懂，只写最要紧的外侧
		"call_ticks":
			t = "%s buckets fill %s" % [side, "slower" if n > 10 else "faster"] if n != 10 else ""
		"nails":
			if n == 0:
				return ""
			return "Night 8: %d more %s to pop. Harder." % [n, Plural.word(n, "nail")] if n > 0 else "Night 8: %d fewer %s. Easier." % [absi(n), Plural.word(n, "nail")]
		"calls_need":
			var need: String = str({"foe": "they need", "all": "both sides need", "me": "you need"}.get(who, "you need"))
			t = "%s %s to win" % [need, Plural.of(n, "full bucket")]
		"money":
			t = "coins left %s%d" % ["+" if n > 0 else "-", absi(n)] if n != 0 else ""
	if t == "":
		return ""
	return "%s, %s" % [span, t] if str(span) != "" else t.substr(0, 1).to_upper() + t.substr(1)


static func _person(x: Dictionary) -> String:
	var who := str(x.get("who", ""))
	if who == "" or who.begins_with("$"):
		return ""
	who = RunWords.who_show(who)
	match str(x.get("key", "")):
		"closed":
			var days := int(x.get("days", 1))
			return "%s is closed tomorrow" % who if days <= 1 else "%s is closed for %d days" % [who, days]
		"shy":
			return "%s avoids you for %s" % [who, Plural.of(maxi(1, int(x.get("days", 1))), "day")]
		"away":
			return "%s is gone for this run" % who
		"hollow":
			return "Nobody hears %s this run" % who
	return ""


## 店里那一条效果的话（带单复数）。
static func _stall_fx(mod: String, v: int) -> String:
	match mod:
		"free_reroll":
			return Plural.of(absi(v), "free reroll")
		"goods":
			return Plural.of(absi(v), "more item") + " for sale"
		"first_off":
			return "next item %s off" % Plural.of(absi(v), "coin")
	return str(STALL_CN.get(mod, ""))


## 「Drip's Shop, today: ...」。later：写在下文里，期限从那天算起（不写 today）；no_shop：进店那条，店名前面已经说过。
static func _stall(x: Dictionary, later: bool = false, no_shop: bool = false) -> String:
	var who := str(x.get("who", ""))
	var mod := str(x.get("mod", ""))
	var v := int(x.get("v", 1))
	var days := int(x.get("days", 0))
	var span := "this run"
	if days == 1:
		span = "" if later else "today"
	elif days == 2:
		span = "for 2 days" if later else "till tomorrow night"
	elif days > 2:
		span = "for %d days" % days
	if who == "" or who.begins_with("$"):
		return ""
	var fx := ""
	if mod == "price":
		fx = "each item %s %s" % [Plural.of(absi(v), "coin"), "cheaper" if v < 0 else "more"] if v != 0 else ""
	elif STALL_CN.has(mod):
		fx = _stall_fx(mod, v)
	if fx == "":
		return ""
	var head: Array = [] if no_shop else [RunWords.shop_name(who)]
	if span != "":
		head.append(span)
	return "%s: %s" % [", ".join(head), fx] if not head.is_empty() else fx


## 没挑的 choose 变量写的那几个字。
const PICKED := "the one you pick"


## 物品名：还没挑的 choose 变量写「the one you pick」；绑不到返回空串（这一句不出）。
static func _n(state: Dictionary, bind: Dictionary, r: Variant) -> String:
	var key := str(r).trim_prefix("$")
	if bool(bind.get(key + ".choose", false)) and int(bind.get(key, 0)) == 0:
		return PICKED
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


## 「an item」「a 2-slot item」。
static func _item_of_size(size: Variant) -> String:
	return "a %d-slot item" % int(size) if size != null else "an item"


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
	var t := str(RunSys.dent_info(id).get("text", "")).trim_suffix("。").trim_suffix(".")
	return " (%s)" % t if t != "" and t.length() <= 66 else ""


## 下文里的得失前面写什么时候（盲评：「之后，得 1 金币」不知道是什么时候）。
static func _after_when(state: Dictionary, after: String) -> String:
	var arg := after.get_slice(":", 1) if after.contains(":") else ""
	match after.get_slice(":", 0):
		"next_morning":
			return "Starting tomorrow"
		"delivered":
			return "After you deliver it"
		"meet":
			return "Next time you meet %s" % RunWords.who_show(arg) if arg != "" and not arg.begins_with("$") else "Next time you meet it"
		"stall":
			return "Next time at %s" % RunWords.shop_name(arg) if arg != "" else "Next time you shop"
		"in_days":
			return "On day %d" % (int(state.get("day", 1)) + int(arg)) if arg.is_valid_int() else "In a few days"
		"day":
			return "On day %d" % int(arg) if arg.is_valid_int() else "Later"
		"returned":
			return "When it comes back"
		"expired":
			return "If the delivery runs out"
		"due_eve":
			return "The day before it's due"
		"debt_due", "debt_grown":
			return "When the debt is due"
		"next_step":
			return "At your next stop"
	return "Later"


## 收件人后面带一句它是谁（统筹 12-27：「for Doc (weighs everybody)」），从 roles.json 的 is 取。
static func _who_is(who: String) -> String:
	var p: Dictionary = RunWords._json("roles").get("people", {}).get(who, {})
	var t := str(p.get("is", ""))
	return " (%s)" % t if t != "" else ""
