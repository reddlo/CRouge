extends RefCounted

const H := preload("res://tests/systems/h.gd")
const A := preload("res://src/systems/assemble.gd")


func test_plain_item_has_no_def(t) -> void:
	var bi := A.item(H.hand(1, "gundan", 1, 3))
	t.eq(bi["id"], "gundan", "编号")
	t.eq(bi["tier"], 1, "档")
	t.eq(bi["cell"], 3, "格")
	t.ok(not bi.has("def"), "没换过件的不带 def")


func test_unknown_item_reports(t) -> void:
	var bi := A.item(H.hand(1, "meiyouzhege"))
	t.ok(str(bi.get("error", "")).contains("meiyouzhege"), "认不得的物品说清楚是哪件")


func test_star_resolved_in_def(t) -> void:
	var d := A.resolve_star(H.db()["items"]["gundan"], 2)
	t.ok(not d.has("star"), "★档展开后不留 star")
	t.eq(d["abil"][0]["do"][0].get("slip", 0), 1, "★档用的是★那套")


func test_inner_passed_through(t) -> void:
	var h := H.hand(1, "shiniezi", 0, 1, {"inner": H.hand(2, "gundan", 1, 0)})
	var bi := A.item(h)
	t.eq(bi["inner"], {"id": "gundan", "tier": 1}, "套着的那件只给编号和档")


func test_quest_grows_belly(t) -> void:
	var h := H.hand(7, "niwanzi", 0, 1, {"quest": "changding", "quest_nights": 3})
	var bi := A.item(h, {"day": 5})
	t.eq(bi["belly"], 135, "上架压过三晚：5 + 10 + 20")
	t.eq(A.item(H.hand(7, "niwanzi", 0, 1, {"quest": "changding", "quest_nights": 1})).get("belly", 0), 105, "一晚 +5")
	var stuck := H.hand(7, "niwanzi", 0, 1, {"quest": "changding", "quest_nights": 5, "stuck": true})
	t.eq(A.item(stuck)["belly"], 108, "过期退回 108")
	t.eq(bi["nailed"], true, "一包长钉：块钉住")


func test_belly_capped(t) -> void:
	var h := H.hand(7, "niwanzi", 0, 1, {"quest": "changding", "quest_nights": 9})
	t.eq(A.item(h, {})["belly"], 160, "肚子倍率封顶 160")


func test_dent_tags_and_def(t) -> void:
	var h := H.hand(1, "gundan", 0, 1, {"dents": [{"id": "yan"}, {"id": "furuan"}]})
	var bi := A.item(h)
	t.ok(str(bi.get("tags", "")).contains("沿"), "沿：多一个标签")
	t.ok(bi.has("def"), "服软改了动作，带 def")
	var acts: Array = bi["def"]["abil"][0]["do"]
	t.eq(acts[acts.size() - 1]["shape"], "软", "服软：多落一小摊软的")


func test_side_collects_mods_and_planks(t) -> void:
	var shelf := [H.hand(1, "gundan", 0, 1, {"quest": "disisheng"}), H.hand(2, "menkan", 0, 2), H.hand(3, "danzhu", 0, 0)]
	var s := A.side(shelf, [{"id": "shuanban", "seg": 3}], {"day": 3, "quests": []})
	t.eq(s["items"].size(), 2, "背囊里的不上架")
	t.eq(s["mods"].get("foe_calls_need", 0), 4, "第四声：对面要数四声")
	t.eq(s["planks"][0]["def"]["rain"], "none", "板材是不接雨的物品")
	t.eq(s["planks"][0]["def"]["tags"], "沿", "上闩带沿")


func test_neighbor_shapes_dent(t) -> void:
	var shelf := [H.hand(1, "menkan", 0, 1, {"dents": [{"id": "tiezhe"}]}), H.hand(2, "gundan", 0, 2)]
	var b := A.build(shelf[0], {"shelf": shelf}, H.db())
	var acts: Array = b["bi"]["def"]["abil"][0]["do"]
	t.eq(acts[acts.size() - 1]["shape"], "圆", "贴着：一半跟着外侧那件的形状")


func test_input_not_mutated(t) -> void:
	var h := H.hand(1, "gundan", 0, 1, {"dents": [{"id": "furuan"}]})
	var before := JSON.stringify(h)
	A.item(h)
	t.eq(JSON.stringify(h), before, "不改传进来的物品")


func test_def_numbers_are_ints(t) -> void:
	var bi := A.item(H.hand(1, "gundan", 0, 1, {"dents": [{"id": "furuan"}]}))
	var share: Variant = bi["def"]["abil"][0]["do"][0]["share"]
	t.eq(typeof(share), TYPE_INT, "拼出去的定义里数字是整数")
	t.eq(typeof(bi["def"]["cells"]), TYPE_INT, "格数是整数")


func test_full_start_is_two_secs(t) -> void:
	var bi := A.item(H.hand(1, "shiniezi", 0, 1, {"quest": "geyeyu"}))
	t.eq(bi["start_water"], 6000, "开场就满：先接好两秒雨")


func test_same_dent_once(t) -> void:
	var a := H.hand(2, "gundan", 0, 2, {"dents": [{"id": "shu", "with": "menkan"}, {"id": "shu", "with": "danzhu"}]})
	var shelf := [H.hand(1, "menkan", 0, 1), a, H.hand(3, "danzhu", 0, 3)]
	t.eq(A.item(a, {"shelf": shelf}).get("speed", 0), 12, "两位熟人只算一份")


## 装了东西的物品按 def 重算时，校准系数要和物品表一样读 data/tune.json（第五轮试玩：木蛋加「第二桶反击」12 变 9，瘸腿凳装搓团垫反而变重）。
func test_tune_same_as_catalog(t) -> void:
	var D := preload("res://src/systems/sys_data.gd")
	var cat: RefCounted = preload("res://src/rules/catalog.gd").default_catalog()
	var db: Dictionary = D.db()
	var off: Array = []
	for id in db["items"]:
		if cat.items.has(id) and int(db["items"][id].get("tune", 100)) != int(cat.items[id].get("tune", 100)):
			off.append(id)
	t.ok(off.is_empty(), "功能系统读到的校准系数和物品表一样（不一样的：%s）" % str(off.slice(0, 5)))
	var plain := {"uid": 1, "id": "gundan", "tier": 2, "cell": 1}
	var dented := plain.duplicate()
	dented["dents"] = [{"id": "aishu"}]
	var b0 := A.build(plain, {}, db)
	var b1 := A.build(dented, {}, db)
	var c0: Variant = cat.call("get_c", "gundan", 2)
	var c1: Variant = cat.call("get_def", b1["bi"]["def"], 2)
	t.eq(int(c1.abils[int(b1["def"]["_main"])].acts[0]["n"]), int(c0.abils[int(b0["def"]["_main"])].acts[0]["n"]), "木蛋加了「第二桶反击」，平时放的重量不变")
