extends RefCounted

const H := preload("res://tests/systems/h.gd")
const S := preload("res://src/systems/ops.gd")
const A := preload("res://src/systems/assemble.gd")
const B := preload("res://src/systems/budget.gd")


func test_mouth_k(t) -> void:
	var d := H.db()
	t.eq(B.mouth_k({"on": "full"}, 5, d), 100, "接满 100")
	t.eq(B.mouth_k({"on": "full", "if": "low"}, 5, d), 170, "低着才做 170")
	t.eq(B.mouth_k({"on": "tick2"}, 5, d), 32, "五秒件每两秒 32（160 ÷ 5）")
	t.eq(B.mouth_k({"on": "call_opp", "nth": 2, "max": 1}, 5, d), 528, "第二声每场一次：240×2.2")


func test_swap_mouth_rescales(t) -> void:
	var g := H.faller1()
	var r := S.swap_part(H.hand(1, g), "mouth", {"part": "k01"})
	t.passed(r, "装歪嘴")
	var bi := A.item(r["item"])
	var ab: Dictionary = bi["def"]["abil"][0]
	t.eq(ab["if"], "low", "口换成低着才做")
	t.eq(ab["do"][0]["share"], H.main_share(g) * 170 / 100, "数字按口价重算：原 share × 170%")


func test_swap_mouth_clamped(t) -> void:
	var g := H.faller1()
	var r := S.swap_part(H.hand(1, g), "mouth", {"part": "k19"})
	var ab: Dictionary = A.item(r["item"])["def"]["abil"][0]
	t.eq(ab["do"][0]["share"], H.main_share(g) * 450 / 100, "每场一次的口封顶 450%")


func test_swap_bottom_normalized(t) -> void:
	var r := S.swap_part(H.hand(1, "niwanzi"), "bottom", {"part": "d10"})
	t.passed(r, "西瓜换钉底")
	var acts: Array = A.item(r["item"])["def"]["abil"][0]["do"]
	t.eq(acts[0]["a"], "nail", "动作换了")
	t.eq(B.share_sum(acts), 81, "新底的总额：旧底 72 × 动块类 115%")


func test_swap_from_item(t) -> void:
	var r := S.swap_from(H.hand(1, H.faller1()), "bottom", H.hand(2, "saozhou", 0, 0))
	t.passed(r, "拆扫帚的底装到一格落块件上")
	t.eq(r["gone"], 2, "扫帚没了")
	t.eq(r["item"]["bottom"]["from"], "saozhou", "记着来历")


func test_swap_refusals(t) -> void:
	t.refused(S.swap_part(H.hand(1, "xintoushi"), "mouth", {"part": "k01"}), "can't change its", "限次的口拆不下")
	var g := H.faller1()
	t.refused(S.swap_part(H.hand(1, g), "mouth", {"part": "d01"}), ", not the ", "底装不到口上")
	var two := H.hand(1, g, 0, 1, {"mouth": {"part": "k01"}})
	t.refused(S.swap_part(two, "bottom", {"part": "d01"}), "change both", "口底都换不行")
	var full := H.hand(1, g, 0, 1, {"mouth": {"part": "k01"}, "lining": "c02"})
	t.passed(S.swap_part(full, "lining", {"part": "c04"}), "换衬不算多一件")
	t.refused(S.swap_part(H.hand(1, "luojingshi"), "mouth", {"part": "k01"}), "never", "不接雨的装接满口")


func test_type_check_pairs(t) -> void:
	var d := H.db()
	var SW := preload("res://src/systems/swap.gd")
	var def := A.resolve_star(d["items"]["gundan"], 0)
	t.ok(SW.check_pair({"on": "full"}, [{"a": "grow", "share": 50}], def, d).contains("doesn't give it one"), "裹要引起这件事的一堆，接满给不出")
	t.eq(SW.check_pair({"on": "roll_own"}, [{"a": "grow", "share": 50}], def, d), "", "滚口配裹，成立")
	t.ok(SW.check_pair({"on": "roll_own"}, [{"a": "rollall"}], def, d).contains("setting each other off"), "等滚又震滚，不成")
	t.ok(SW.check_pair({"on": "full"}, [{"a": "dump", "shape": "方"}], def, d).contains("can't save anything"), "倒却没处攒")
	t.ok(SW.check_pair({"on": "call_opp"}, [{"a": "cut", "v": 10}], def, d).contains("setting each other off"), "等数声又断声")


func test_roll_mouth_on_round(t) -> void:
	var r := S.swap_part(H.hand(1, H.faller1()), "mouth", {"part": "k13"})
	t.passed(r, "轱辘口装到落块件上（落块不是震）")


func test_lining_checks(t) -> void:
	t.refused(S.swap_part(H.hand(1, "luojingshi"), "lining", {"part": "c09"}), "no timer", "不接雨的不吃快衬")
	var g := H.faller1()
	t.refused(S.swap_part(H.hand(1, g), "lining", {"part": "c05"}), "1-slot", "一格的不吃容衬")
	var r := S.swap_part(H.hand(1, g), "lining", {"part": "c01"})
	t.passed(r, "沿衬")
	var r2 := S.swap_part(r["item"], "lining", {"part": "c02"})
	t.passed(r2, "换一层衬")
	t.eq(r2["returned"], {"part": "c01"}, "旧衬退回来")


func test_scrap_flawed_slot_refused(t) -> void:
	# 规则：带毛病的那一处，没卸掉之前不许拆、不许换，提示去找倒倒
	var f := H.pick(func(it: Dictionary) -> bool:
		var FL: Dictionary = H.db()["flaws"].get(str(it.get("flaw", "")), {})
		return not H.clean(it) and ["mouth", "bottom"].has(str(FL.get("home", ""))) \
			and H.db()["parts"].size() > 0, "带毛病、毛病住在口或底上的件")
	if f == "":
		return
	var home := str(H.db()["flaws"][str(H.db()["items"][f]["flaw"])]["home"])
	t.refused(S.scrap(H.hand(1, f), home), "Flip", "毛病那处拆不下")
	t.refused(S.swap_part(H.hand(1, f), home, {"part": "k01" if home == "mouth" else "d01"}), "Flip", "毛病那处换不掉")
	var off: Dictionary = S.strip_flaw(H.hand(1, f), "浅浅", {})["item"]
	t.passed(S.scrap(off, home), "卸了毛病就拆得下")


func test_scrap(t) -> void:
	var big := H.host3()
	var g := H.faller1()
	var r := S.scrap(H.hand(1, big, 0, 1, {"inner": H.hand(2, g, 0, 0)}), "bottom")
	t.passed(r, "拆一件没毛病的三格件")
	t.eq(r["part"]["from"], big, "得到它的底")
	t.eq(r["out"][0]["uid"], 2, "套着的回背囊")
	t.refused(S.scrap(H.hand(1, g, 0, 1, {"quest": "man"}), "mouth"), "can't take it apart", "有托付不拆")
	var both := S.scrap(H.hand(1, g), "mouth", {}, {"scrap_both": true})
	t.eq(both["parts"].size(), 2, "两头钩：口底都给")
	var back := S.scrap(H.hand(1, g, 0, 1, {"mouth": {"part": "k01"}}), "mouth")
	t.eq(back["part"], {"part": "k01"}, "换过的那处拆出来是那个外来零件")


func test_early_clash(t) -> void:
	var r := S.swap_part(H.hand(1, "shiniezi"), "lining", {"part": "c19"})
	t.refused(S.swap_part(r["item"], "mouth", {"part": "k05"}), "too much at the start", "开场敞开再配早口不成")
	var m := S.swap_part(H.hand(1, "shiniezi"), "mouth", {"part": "k05"})
	t.refused(S.accept_quest(m["item"], "geyeyu", 3), "too much at the start", "早口再收隔夜雨不成")
