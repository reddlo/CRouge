## 代码审查第一轮（docs/reports/2026-12-26-code-review-1.json）里归功能系统的几条，每条一个测试。
## 编号：功能系统块 F0–F11、规则层块 R0、R2、R3、R7。
extends RefCounted

const H := preload("res://tests/systems/h.gd")
const S := preload("res://src/systems/ops.gd")
const A := preload("res://src/systems/assemble.gd")


## 一局的状态：第 day 天，第 5 局（换件、拆件、毛病都放开），弯法 handle；架上按次序摆 ids。
func _state(ids: Array, handle: String = "plain", day: int = 6) -> Dictionary:
	var s := RunFlow.new_run(7, handle, 0, {"runs": 5})
	s["handle"] = handle
	s["day"] = day
	s["money"] = 50
	s["shelf"] = []
	s["bag"] = []
	s["loose"] = []
	var cell := 1
	for x in ids:
		var spec: Array = x if x is Array else [x, 0]
		var h := RunShelf.new_item(s, str(spec[0]), int(spec[1]))
		h["cell"] = cell
		cell += RunShelf.cells_of(h)
		s["shelf"].append(h)
	return s


func _uids(s: Dictionary) -> Array:
	var out: Array = []
	for where in ["shelf", "bag"]:
		for h in s[where]:
			out.append(int(h["uid"]))
	return out


# ---------- F0 / R0：弯里弯套同大小、大套小 ----------

func test_f0_nest_any_size_writes_inner_any(t) -> void:
	var g := H.faller1()
	var r := S.nest(H.hand(1, g), H.hand(2, g, 2, 0), {}, {"nest_any_size": true, "nest_full": true})
	t.passed(r, "弯里弯：一格套一格")
	var bi := A.item(r["item"], {"opts": {"nest_any_size": true, "nest_full": true}})
	t.eq(bi.get("inner_any", false), true, "阵容里写 inner_any，引擎见了才跳过格数检查")
	t.eq(int(bi.get("inner_pct", 0)), 100, "同大小：全力")
	var big := H.host3()
	var r2 := S.nest(H.hand(1, g), H.hand(2, big, 0, 0), {}, {"nest_any_size": true, "nest_full": true})
	t.passed(r2, "弯里弯：三格的套进一格的")
	var bi2 := A.item(r2["item"], {"opts": {"nest_any_size": true, "nest_full": true}})
	t.eq(int(bi2.get("inner_pct", 0)), 33, "大套小：力道按宿主格数 ÷ 内件格数折（1 ÷ 3）")
	t.ok(not A.item(H.hand(1, big, 0, 1, {"inner": H.hand(2, g)})).has("inner_any"), "平常套不写 inner_any")


# ---------- F1：一身坑的臂 ----------

func test_f1_arms_follow_handle(t) -> void:
	t.eq(RunRules.arms(_state([], "ding")), [2, 2, 2], "一身坑：三段都按中段")
	t.eq(RunRules.arms(_state([], "plain")), [1, 2, 3], "周正照旧")


# ---------- F2：拿整件换，被拆那件肚里的东西回来 ----------

func test_f2_swap_from_returns_inner(t) -> void:
	var g := H.faller1()
	var big := H.host3()
	var s := _state([g, big])
	var host: Dictionary = s["shelf"][1]
	host["inner"] = RunShelf.new_item(s, g, 2)
	var inner_uid := int(host["inner"]["uid"])
	var why := RunSys.swap_part(s, int(s["shelf"][0]["uid"]), "bottom", {"from": int(host["uid"])})
	t.eq(why, "", "换件成")
	t.ok(_uids(s).has(inner_uid), "被拆那件肚里套着的回到架上或背囊")


# ---------- F3：拆一件只给一份零件 ----------

func test_f3_scrap_gives_one_part(t) -> void:
	var g := H.faller1()
	var s := _state([g, g])
	RunSys.scrap(s, int(s["shelf"][0]["uid"]), "mouth")
	t.eq(s["loose"].size(), 1, "周正：拆一件给一个零件")
	var s2 := _state([g], "gou")
	RunSys.scrap(s2, int(s2["shelf"][0]["uid"]), "mouth")
	t.eq(s2["loose"].size(), 2, "两头钩：口和底各一个")


# ---------- F4：拆下来的口记着自己是口 ----------

func test_f4_part_ref_keeps_slot(t) -> void:
	var g := H.faller1()
	var r := S.scrap(H.hand(1, g), "mouth")
	t.eq(str(r["part"].get("slot", "")), "mouth", "零件引用记着是口")
	t.eq(str(RunDao.part_card(r["part"], 0)["slot"]), "mouth", "卡片显示成口")
	t.refused(S.swap_part(H.hand(2, g), "bottom", r["part"]), "trigger", "口不能当底装")
	t.passed(S.swap_part(H.hand(2, g), "mouth", r["part"]), "口当口装")
	var with_slot := H.hand(3, g, 0, 1, {"mouth": r["part"]})
	var old_ref: Dictionary = r["part"].duplicate()
	old_ref.erase("slot")
	var without := H.hand(4, g, 0, 0, {"mouth": old_ref})
	t.passed(S.merge(with_slot, without), "新旧引用（有无 slot）合档时算同一个零件")


# ---------- F8：合档把托付的账一起搬 ----------

func test_f8_merge_moves_quest_nights(t) -> void:
	var g := H.faller1()
	var a := H.hand(1, g, 0, 1, {"quest_nights": 6})
	var b := H.hand(2, g, 0, 0, {"quest": "changding", "quest_nights": 3})
	var r := S.merge(a, b)
	t.passed(r, "合档")
	t.eq(int(r["item"].get("quest_nights", 0)), 3, "托付来自 b，变沉的晚数跟着 b")
	var r2 := S.merge(H.hand(1, g, 0, 1, {"quest_nights": 6}), H.hand(2, g, 0, 0))
	t.eq(int(r2["item"].get("quest_nights", 0)), 0, "都没有托付：旧的晚数清掉")


func test_f8_merge_rewires_quest_rows(t) -> void:
	var g := H.faller1()
	var s := _state([g, g])
	var a := int(s["shelf"][0]["uid"])
	var b := int(s["shelf"][1]["uid"])
	s["quests"] = [{"id": "changding", "uid": b, "since": 3, "due": 6, "hook": true}]
	s["debt"] = {"repay": 6, "due": 8, "iou": b}
	t.eq(RunSys.merge(s, a, b, []), "", "合档")
	t.eq(int(s["quests"][0]["uid"]), a, "挂在 b 上的托付改到 a")
	t.eq(int(s["debt"]["iou"]), a, "欠条也改到 a")


func test_f8_hook_blocks_sell_and_scrap(t) -> void:
	var g := H.faller1()
	var s := _state([g])
	var u := int(s["shelf"][0]["uid"])
	s["quests"] = [{"id": "changding", "uid": u, "since": 3, "due": 6, "hook": true}]
	t.ok(RunSys.item_lock(s, u) != "", "挂着托付的件有拦下的理由")
	t.ok(RunSys.scrap(s, u, "mouth") != "", "挂着托付的件拆不得")


# ---------- F9：只借今晚的 ----------

func test_f9_tonight_only_locked(t) -> void:
	var g := H.faller1()
	var big := H.host3()
	var s := _state([g, g, big])
	var lent: Dictionary = s["shelf"][0]
	lent["tonight_only"] = true
	var u := int(lent["uid"])
	var mine := int(s["shelf"][1]["uid"])
	var host := int(s["shelf"][2]["uid"])
	t.ok(RunSys.merge(s, mine, u, []).contains("borrow"), "不许合档（拖到借来的上面）")
	t.ok(RunSys.merge(s, u, mine, []).contains("borrow"), "不许合档（借来的拖上去）")
	t.ok(RunSys.nest(s, u, host, true).contains("borrow"), "不许套")
	t.ok(RunSys.scrap(s, u, "mouth").contains("borrow"), "不许拆")
	t.ok(RunSys.swap_part(s, mine, "bottom", {"from": u}).contains("borrow"), "不许拆它的零件给别人")
	t.ok(RunSys.accept(s, u, "changding").contains("borrow"), "不许收托付")
	t.ok(RunSys.item_lock(s, u).contains("borrow"), "卖也走同一个判断")


# ---------- F10：隔代把里头那件拿出来升一档 ----------

func test_f10_tier_up_inner(t) -> void:
	var g := H.faller1()
	var big := H.host3()
	var s := _state([big])
	var host: Dictionary = s["shelf"][0]
	host["inner"] = RunShelf.new_item(s, g, 0)
	var bind := {"host": int(host["uid"]), "inner": int(host["uid"]), "inner.inner": true}
	RunVerbs.apply(s, {"take_out": "$inner"}, bind)
	RunVerbs.apply(s, {"tier_up": "$inner"}, bind)
	t.eq(int(RunShelf.get_item(s, int(host["uid"]))["tier"]), 0, "宿主不升")
	var inner_tier := -1
	for h in s["shelf"] + s["bag"]:
		if str(h["id"]) == g and int(h["uid"]) != int(host["uid"]):
			inner_tier = int(h["tier"])
	t.eq(inner_tier, 1, "拿出来的那件升一档")
	var s2 := _state([big])
	var h2: Dictionary = s2["shelf"][0]
	h2["inner"] = {"id": g, "tier": 0}
	var bind2 := {"host": int(h2["uid"]), "inner": int(h2["uid"]), "inner.inner": true}
	RunVerbs.apply(s2, {"tier_up": "$inner"}, bind2)
	t.eq(int(RunShelf.get_item(s2, int(h2["uid"]))["inner"]["tier"]), 1, "还套着时升的是肚里那件")
	t.eq(int(RunShelf.get_item(s2, int(h2["uid"]))["tier"]), 0, "宿主仍不升")


# ---------- F11：合档复查放在并完之后 ----------

func test_f11_merge_check_after_belly_and_dents(t) -> void:
	var big := H.host3()
	var early := H.hand(1, big, 1, 1, {"mouth": {"part": "k05"}})
	t.refused(S.merge(early, H.hand(2, big, 1, 0, {"dents": [{"id": "men"}]})), "too much at the start", "早口配闷痕合不上")
	t.refused(S.merge(early, H.hand(2, big, 1, 0, {"quest": "geyeyu"})), "too much at the start", "早口配隔夜雨合不上")
	var g := H.faller1()
	var swallow := H.hand(1, big, 1, 1, {"bottom": {"part": "d14"}})
	t.refused(S.merge(swallow, H.hand(2, big, 1, 0, {"inner": H.hand(3, g)})), "inside", "吞砖底配套着的内件合不上")


# ---------- R2：滑 ----------

func test_r2_slip_tag(t) -> void:
	t.eq(str(H.db()["dents"]["gai"]["fx"]["tags"]), "滑", "「滑」那道痕给的标签是滑")
	t.eq(str(H.db()["dents"]["rang"]["fx_beside"]["by_size"]["small"]["tags"]), "滑", "「让」的小件也是滑")
	var V := preload("res://src/systems/validate.gd")
	t.ok(not V.TAG_CHARS.contains("盖"), "数据闸不再认标签「盖」")


# ---------- R3：一根拴绳落到最重那堆那段 ----------

func test_r3_quest_seg_tower(t) -> void:
	t.eq(str(H.db()["quests"]["shuansheng"]["fx"]["seg"]), "tower", "一根拴绳写引擎认的 tower")
	var V := preload("res://src/systems/validate.gd")
	t.ok(not V.LANDS.has("heavy") and V.LANDS.has("tower"), "落点白名单是引擎真认的")


# ---------- R7：要用肚子的小件套进去白套 ----------

func test_r7_belly_only_inner_refused(t) -> void:
	var big := H.host3()
	var stasher := H.pick(func(it: Dictionary) -> bool:
		if int(it.get("cells", 1)) >= 3 or str(it.get("rain", "ring")) != "ring":
			return false
		for ab in it.get("abil", []):
			if str(ab.get("on", "")) == "full":
				for a in ab.get("do", []):
					if not ["stash", "swallow", "lend", "dump", "puff"].has(str(a.get("a", ""))):
						return false
		return true, "接满只攒不落的小件")
	t.refused(S.nest(H.hand(1, big), H.hand(2, stasher)), "needs its own room", "它要用肚子，套进去白套")


func test_f1_merge_partners_by_handle(t) -> void:
	var fam_pair := H.pick(func(it: Dictionary) -> bool:
		for other in H.db()["items"].values():
			if other["id"] != it["id"] and other.get("fam", "") == it.get("fam", "") and int(other["cells"]) == int(it["cells"]) and H.clean(it) and H.clean(other):
				return true
		return false, "有同族同大小搭档的件")
	var it: Dictionary = H.db()["items"][fam_pair]
	var other := ""
	for o in H.db()["items"].values():
		if o["id"] != fam_pair and o.get("fam", "") == it.get("fam", "") and int(o["cells"]) == int(it["cells"]) and H.clean(o):
			other = str(o["id"])
			break
	var s := _state([fam_pair, other], "jia")
	t.eq(RunSys.merge_partners(s, int(s["shelf"][0]["uid"])), [int(s["shelf"][1]["uid"])], "并脚：同族同大小的那件能合")
	var s2 := _state([fam_pair, other], "plain")
	t.eq(RunSys.merge_partners(s2, int(s2["shelf"][0]["uid"])), [], "周正：不同名不能合")
