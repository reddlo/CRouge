extends RefCounted
## 第一局的逐步提示（23-tutorial 第二节）：按这一局此刻的状态，挑出该给玩家看的那一条。
##
## 规矩：
## - 同时最多一条。做到（步骤 done 里的动作，或界面报来的那一下）就收掉；没做就离开这一页也收掉。收掉的不再出现。
## - 做到哪儿存在这一局里：state["guide"] = {"v", "done": [编号], "how": {编号: done|left|seen}, "open": [亮过还没收的]}，跟着存档走。
## - 只读状态，不碰规则和随机数：有没有这个键，货、事件、对战逐条一样。骨架（RunFlow）不认识它，只是原样带着。
## - 旧存档没有这个键的：从当天算起，前几天的当作学过（fresh 的 from_day）。
## 字和判据名在 data/story/guide.json 的 steps 里；判据（when）在这里实现。

const Text := preload("res://src/shell/guide_text.gd")
const V := 1


## 一份新的引导状态。from_day 以前的步骤当作学过；learned 是往局已经做到过的。
static func fresh(from_day: int, learned: Array = []) -> Dictionary:
	var done: Array = []
	for id: Variant in learned:
		if not done.has(str(id)):
			done.append(str(id))
	for st: Variant in Text.steps():
		# 哪天开始教的算哪天的：第 2 天教的合成，在第 4 天接上的旧存档里算学过，不再冒出来
		if st is Dictionary and int(st.get("day", 1)) < from_day and not done.has(str(st.id)):
			done.append(str(st.id))
	return {"v": V, "done": done, "how": {}}


static func on(state: Dictionary) -> bool:
	var g: Variant = state.get("guide")
	return g is Dictionary and not bool(g.get("off", false)) and g.get("done") is Array


static func step(id: String) -> Dictionary:
	for st: Variant in Text.steps():
		if st is Dictionary and str(st.get("id", "")) == id:
			return st
	return {}


## 这一刻该出的那一条（没有就是空的）。回的字典直接放进画面数据的 guide：
## {id, text, point, note, seen, then, uid/cell（指哪一件、哪一格）, coach/texts（战斗里的那几句）}。
static func hint(state: Dictionary) -> Dictionary:
	if not on(state) or int(state.get("day", 0)) < 1:
		return {}
	var done: Array = state["guide"]["done"]
	var day := int(state["day"])
	var phase := str(state.get("phase", ""))
	for st: Variant in Text.steps():
		if not st is Dictionary or done.has(str(st.get("id", ""))):
			continue
		if day < int(st.get("day", 1)) or day > int(st.get("last", st.get("day", 1))):
			continue
		if not (st.get("phase", []) as Array).has(phase):
			continue
		if st.has("step") and int(state.get("step", 0)) != int(st["step"]):
			continue
		var extra: Variant = _when(str(st.get("when", "always")), state)
		if extra == null:
			continue
		var out := {"id": str(st.id), "text": str(st.get("text", "")), "point": str(st.get("point", ""))}
		for k: String in ["note", "seen", "then", "also"]:
			if st.has(k):
				out[k] = st[k]
		if st.has("coach"):
			out["coach"] = st["coach"]
			out["texts"] = (Text.data().get("coach", {}) as Dictionary).duplicate()
		for k: Variant in (extra as Dictionary):
			if str(k).begins_with("{"):
				out["text"] = str(out["text"]).replace(str(k), str(extra[k]))
			else:
				out[k] = extra[k]
		return out
	return {}


## 一个动作做成以后：刚才亮着的那一条，做到了记 done，换了页记 left。就地改 after 里的引导状态。
## 回真是有一条收掉了。
static func after(before: Dictionary, action: Dictionary, after_state: Dictionary) -> bool:
	if not on(after_state) or not on(before):
		return false
	var g: Dictionary = after_state["guide"]
	var open: Array = (g.get("open", []) as Array).duplicate() if g.get("open") is Array else []
	var cur := str(hint(before).get("id", ""))
	if cur != "" and not open.has(cur):
		open.append(cur)   # 刚才亮着的那一条
	var changed := false
	var what := str(action.get("do", ""))
	# 做成过就算学会（试玩：提示出来之前两人都合过两次了）：不管那条当时亮没亮着
	changed = learn(after_state, "move_out" if what in ["move", "arrange"] and _moved_out(before, after_state) else what)
	if what == "go" and str(after_state.get("phase", "")) == "shop":
		changed = learn(after_state, "go_shop") or changed   # 已经逛上店了，下一步不再叫人「先去店里看看」
	if cur != "" and (step(cur).get("done", []) as Array).has(what):
		changed = close(after_state, cur, "done")
		open.erase(cur)
	if page_of(before) != page_of(after_state):
		# 换页了：这一页上亮过、还没做的都收掉（判据一时不成立藏起来的那条也算）
		for id: Variant in open:
			changed = close(after_state, str(id), "left") or changed
		open = []
	g["open"] = open.filter(func(id: Variant) -> bool: return not (g["done"] as Array).has(id))
	return changed


static func close(state: Dictionary, id: String, how: String) -> bool:
	if not on(state) or id == "" or (state["guide"]["done"] as Array).has(id):
		return false
	state["guide"]["done"].append(id)
	if not state["guide"].get("how") is Dictionary:
		state["guide"]["how"] = {}
	state["guide"]["how"][id] = how
	if how != "left":
		for other: Variant in step(id).get("also", []):
			close(state, str(other), how)   # 白天看过对手了，傍晚那条也不用再出
	return true


## 这一局里做成了 what（动作名；看过哪一层写 saw:panel:名字、saw:zone:名字）：步骤 learn 里写着它的都算学会。
static func learn(state: Dictionary, what: String) -> bool:
	if not on(state) or what == "":
		return false
	var changed := false
	for st: Variant in Text.steps():
		if st is Dictionary and (st.get("learn", []) as Array).has(what):
			changed = close(state, str(st.id), "done" if not what.begins_with("saw:") else "seen") or changed
	return changed


## 界面报来「打开了哪一层、点了哪种东西」（panel:tonight、zone:foe0）：对得上 learn 的算学会。
static func saw(state: Dictionary, what: String) -> bool:
	var changed := false
	for key: String in ["saw:panel:tonight", "saw:panel:quests", "saw:zone:foe"]:
		if ("saw:" + what).begins_with(key):
			changed = learn(state, key) or changed
	return changed


## 这一下有没有把哪一件挪到了倍数更高的一段。
static func _moved_out(before: Dictionary, after_state: Dictionary) -> bool:
	var per := int(RunData.rules()["cells_per_seg"])
	var was := {}
	for h: Variant in before.get("shelf", []):
		was[int(h["uid"])] = int(h.get("cell", 0))
	for h: Variant in after_state.get("shelf", []):
		var c0 := int(was.get(int(h["uid"]), 0))
		if c0 > 0 and (int(h.get("cell", 0)) - 1) / per > (c0 - 1) / per:
			return true
	return false


## 真做到的那几条（往局带到下一局用：做到过的不再教；只是离开了的下回还教）。
static func learned(state: Dictionary) -> Array:
	var out: Array = []
	if state.get("guide") is Dictionary and state["guide"].get("how") is Dictionary:
		for id: Variant in state["guide"]["how"]:
			if str(state["guide"]["how"][id]) in ["done", "seen"]:
				out.append(str(id))
	return out


## 「同一页」：阶段、第几天、第几步。整理架子不换页；走开、买完离开、进下一步都算换页。
static func page_of(state: Dictionary) -> Array:
	return [str(state.get("phase", "")), int(state.get("day", 0)), int(state.get("step", 0))]


## 判据：不成立回 null（这一条现在不出）；成立回要并进提示的东西（可以是空字典）。
static func _when(name: String, s: Dictionary) -> Variant:
	var now: Dictionary = s.get("now", {}) if s.get("now") is Dictionary else {}
	match name:
		"always":
			return {}
		"hooks":
			# 第 1 天头一回看到自己的架子：今天几个钩子（照规则表真数），指最后一格
			var n := RunRules.shelf_cells(s)
			return {"{n}": n, "cell": n}
		"shop_option":
			for o: Variant in now.get("options", []):
				if o is Dictionary and str(o.get("kind", "")) == RunMap.KIND_SHOP:
					return {}
			return null
		"can_buy":
			for g: Variant in now.get("goods", []):
				if g is Dictionary and not bool(g.get("sold", false)) and bool(RunView.quote(s, "buy", int(g.get("price", 0)))["ok"]):
					return {}
			return null
		"can_move_out":
			var spot := move_out(s)
			return {"uid": int(spot[0])} if int(spot[0]) > 0 else null
		"foe_items":
			return {} if not (s.get("tonight", {}).get("items", []) as Array).is_empty() else null
		"night_fight":
			return {} if str(now.get("kind", "")) == "night" else null
		"nails":
			return {} if int(now.get("opts", {}).get("nails", 0)) > 0 else null
		"twins":
			if not RunRules.unlocked(s, "merge"):
				return null
			for h: Variant in s["shelf"] + s["bag"]:
				if not RunSys.merge_partners(s, int(h["uid"])).is_empty():
					return {}
			return null
		"choices":
			# 事那一页有两个以上的选项、而且选项底下真有小字（给什么、要什么）
			if bool(now.get("chosen", false)):
				return null
			var cs: Array = RunEvents.body(s).get("choices", [])
			var marked := cs.any(func(c: Variant) -> bool: return c is Dictionary and not (c.get("marks", []) as Array).is_empty())
			return {} if cs.size() >= 2 and marked else null
		"can_nest":
			var pair := nest_pair(s)
			return {"uid": int(pair[1])} if int(pair[1]) > 0 else null
		"delivery_pick":
			return {} if str(now.get("then", {}).get("do", "")) == "bind" and not (now.get("options", []) as Array).is_empty() else null
		"has_delivery":
			return {} if not (s.get("quests", []) as Array).is_empty() else null
		"plank_offer":
			return {} if not (now.get("options", []) as Array).is_empty() else null
		"parts_here":
			if not RunRules.unlocked(s, "lining"):
				return null
			for p: Variant in now.get("parts", []):
				if p is Dictionary and not bool(p.get("sold", false)):
					return {}
			return {} if not (s.get("loose", []) as Array).is_empty() else null
	push_warning("引导：不认识的判据 %s" % name)
	return null


## 架上最新得的那件（不算开局那只蛋）还能不能往外挪到倍数更高的一段：能就回 [它的 uid, 挪到第几格]，不能回 [0, 0]。
static func move_out(s: Dictionary) -> Array:
	var per := int(RunData.rules()["cells_per_seg"])
	var cells := RunRules.shelf_cells(s)
	var newest: Dictionary = {}
	for h: Variant in s["shelf"]:
		if int(h["uid"]) > int(newest.get("uid", 1)) and int(h.get("cell", 0)) > 0:
			newest = h
	if newest.is_empty():
		return [0, 0]
	var n := RunShelf.cells_of(newest)
	var zone := (int(newest["cell"]) - 1) / per
	for start: int in range(int(newest["cell"]) + 1, cells - n + 2):
		if (start - 1) / per > zone and RunShelf.fits(s, start, n, int(newest["uid"])):
			return [int(newest["uid"]), start]
	return [0, 0]


## 有两件一样、能合成的：回 [拿起来的那件, 放上去的那件] 的 uid，没有回 [0, 0]。
static func twin_pair(s: Dictionary) -> Array:
	if not RunRules.unlocked(s, "merge"):
		return [0, 0]
	for h: Variant in s["shelf"] + s["bag"]:
		var ps: Array = RunSys.merge_partners(s, int(h["uid"]))
		if not ps.is_empty():
			return [int(h["uid"]), int(ps[0])]
	return [0, 0]


## 有一件空着的大件、又有一件放得进去的小件：回 [小件, 大件] 的 uid，没有回 [0, 0]。放不放得进去问骨架（不改状态）。
static func nest_pair(s: Dictionary) -> Array:
	if not RunRules.unlocked(s, "nest") or not RunFlow.CAN.get(str(s.get("phase", "")), []).has("nest"):
		return [0, 0]
	var all: Array = s["shelf"] + s["bag"]
	for host: Variant in all:
		if RunScenesData.belly_kind(host) != "空" or RunShelf.cells_of(host) < 2:
			continue
		for small: Variant in all:
			if int(small["uid"]) == int(host["uid"]) or RunShelf.cells_of(small) >= RunShelf.cells_of(host):
				continue
			if bool(RunFlow.act(s, {"do": "nest", "uid": int(small["uid"]), "into": int(host["uid"])})["ok"]):
				return [int(small["uid"]), int(host["uid"])]
	return [0, 0]
