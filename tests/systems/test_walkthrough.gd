## 03 第 10 节那个例子，一步一步照真规则走一遍：一件薄泥丸子到第七天的沉档核心。
extends RefCounted

const H := preload("res://tests/systems/h.gd")
const S := preload("res://src/systems/ops.gd")
const A := preload("res://src/systems/assemble.gd")


func test_niwanzi_to_core(t) -> void:
	# 第 2 天：两件薄的合成厚的；中段铺钉脚板
	var a: Dictionary = S.merge(H.hand(1, "niwanzi", 0, 2), H.hand(2, "niwanzi", 0, 0))["item"]
	var planks: Array = S.lay_plank([], "dingjiaoban", 2)["planks"]
	# 第 3 天：肚子给晒两天的半块旧门槛，不套滚蛋
	a = S.accept_quest(a, "menkan", 3)["item"]
	var quests := [{"id": "menkan", "uid": 1, "since": 3, "due": 7}]
	a = S.after_night([a])["shelf"][0]          # 第 3 晚上架压过一晚
	# 第 4 天：倒倒摊上买歪嘴。泥丸子带着毛病（口上那条），没卸之前口拆不下，先找倒倒卸给一个人
	var flaw := str(H.db()["items"]["niwanzi"].get("flaw", ""))
	var share0 := H.main_share("niwanzi")
	if flaw not in ["", "0"]:
		var f: Dictionary = H.db()["flaws"][flaw]
		if str(f.get("home", "")) == "mouth":
			t.refused(S.swap_part(a, "mouth", {"part": "k01"}), "倒倒", "毛病在口上，没卸之前换不了")
		var sf := S.strip_flaw(a, "浅浅", {})
		t.passed(sf, "倒倒把毛病卸给浅浅")
		t.eq(sf["people"]["浅浅"]["flaw"], int(flaw), "浅浅从此带着这条毛病")
		a = sf["item"]
		share0 = share0 * 100 / preload("res://src/systems/flaw.gd").k_of(f, int(H.db()["items"]["niwanzi"]["secs"]))
	var r := S.swap_part(a, "mouth", {"part": "k01"})
	t.passed(r, "换歪嘴")
	a = r["item"]
	var bi4 := A.item(a, {"day": 4, "quests": quests})
	t.eq(bi4["belly"], 105, "第 4 天：上架压过一晚，肚子 105")
	t.eq(bi4["def"]["abil"][0]["do"][0]["share"], share0 * 170 / 100, "歪嘴：卸过毛病的 share × 1.7")
	# 第 5 天：把门槛交给封口，留下沿；肚子空了，套进滚蛋；再合一件厚的成实档
	r = S.deliver(a)
	t.passed(r, "交货")
	a = r["item"]
	a = S.nest(a, H.hand(3, "gundan", 1, 0))["item"]
	var b: Dictionary = S.merge(H.hand(4, "niwanzi", 0, 0), H.hand(5, "niwanzi", 0, 0))["item"]
	r = S.merge(a, b)
	t.passed(r, "合成实档")
	a = r["item"]
	# 第 5–7 天挨着门槛三晚：熟
	var shelf := [H.hand(6, "menkan", 1, 1), a]
	for i in range(3):
		shelf = S.after_night(shelf)["shelf"]
	t.eq(S.bond_options(shelf).size(), 1, "挨满三晚，可以认熟")
	shelf = S.after_night(shelf, {}, {"bond": [6, 1]})["shelf"]
	a = shelf[1]
	# 第 7 天：再合成沉档，★ 打开
	var c: Dictionary = S.merge(S.merge(H.hand(7, "niwanzi", 0, 0), H.hand(8, "niwanzi", 0, 0))["item"],
		S.merge(H.hand(9, "niwanzi", 0, 0), H.hand(10, "niwanzi", 0, 0))["item"])["item"]
	r = S.merge(a, c)
	t.passed(r, "合成沉档")
	t.eq(r["events"][0]["star"], true, "★ 打开")
	a = r["item"]
	shelf = [shelf[0], a]
	var bi := A.item(a, {"day": 7, "shelf": shelf})
	t.eq(bi["tier"], 3, "沉档")
	t.ok(str(bi["tags"]).contains("沿"), "身上有沿")
	t.eq(bi.get("speed", 0), 12, "挨着门槛，熟")
	t.eq(bi["inner"], {"id": "gundan", "tier": 1}, "肚里套着厚滚蛋")
	t.eq(bi["def"]["abil"][0]["if"], "low", "歪嘴还在")
	var nailed := false
	for ab in bi["def"]["abil"]:
		if str(ab.get("on", "")) == "roll_own":
			for x in ab["do"]:
				nailed = nailed or str(x.get("a", "")) == "nail"
	t.ok(nailed, "★：裹过的那堆钉住")
	t.eq(bi.get("flaw_off", false) if bi.has("flaw_off") else a.get("flaw_off", false), true, "卸过的毛病合档也带着")
	var side := A.side(shelf, planks, {"day": 7})
	t.eq(side["planks"][0]["id"], "dingjiaoban", "中段铺着钉脚板")
