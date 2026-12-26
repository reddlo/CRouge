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
	var r := S.swap_part(H.hand(1, "gundan"), "mouth", {"part": "k01"})
	t.passed(r, "装歪嘴")
	var bi := A.item(r["item"])
	var ab: Dictionary = bi["def"]["abil"][0]
	t.eq(ab["if"], "low", "口换成低着才做")
	t.eq(ab["do"][0]["share"], 170, "数字按口价重算：100 × 170%")


func test_swap_mouth_clamped(t) -> void:
	var r := S.swap_part(H.hand(1, "gundan"), "mouth", {"part": "k19"})
	var ab: Dictionary = A.item(r["item"])["def"]["abil"][0]
	t.eq(ab["do"][0]["share"], 450, "每场一次的口封顶 450%")


func test_swap_bottom_normalized(t) -> void:
	var r := S.swap_part(H.hand(1, "niwanzi"), "bottom", {"part": "d10"})
	t.passed(r, "泥丸子换钉底")
	var acts: Array = A.item(r["item"])["def"]["abil"][0]["do"]
	t.eq(acts[0]["a"], "nail", "动作换了")
	t.eq(B.share_sum(acts), 81, "新底的总额：旧底 72 × 动块类 115%")


func test_swap_from_item(t) -> void:
	var r := S.swap_from(H.hand(1, "gundan"), "bottom", H.hand(2, "saozhou", 0, 0))
	t.passed(r, "拆扫帚的底装到滚蛋上")
	t.eq(r["gone"], 2, "扫帚没了")
	t.eq(r["item"]["bottom"]["from"], "saozhou", "记着来历")


func test_swap_refusals(t) -> void:
	t.refused(S.swap_part(H.hand(1, "xintoushi"), "mouth", {"part": "k01"}), "长死", "限次的口拆不下")
	t.refused(S.swap_part(H.hand(1, "gundan"), "mouth", {"part": "d01"}), "装不到", "底装不到口上")
	var two := H.hand(1, "gundan", 0, 1, {"mouth": {"part": "k01"}})
	t.refused(S.swap_part(two, "bottom", {"part": "d01"}), "不是它了", "口底都换不行")
	var full := H.hand(1, "gundan", 0, 1, {"mouth": {"part": "k01"}, "lining": "c02"})
	t.passed(S.swap_part(full, "lining", {"part": "c04"}), "换衬不算多一件")
	t.refused(S.swap_part(H.hand(1, "luojingshi"), "mouth", {"part": "k01"}), "张不开", "不接雨的装接满口")


func test_type_check_pairs(t) -> void:
	var d := H.db()
	var SW := preload("res://src/systems/swap.gd")
	var def := A.resolve_star(d["items"]["gundan"], 0)
	t.ok(SW.check_pair({"on": "full"}, [{"a": "grow", "share": 50}], def, d).contains("给不出来"), "裹要引起这件事的一堆，接满给不出")
	t.eq(SW.check_pair({"on": "roll_own"}, [{"a": "grow", "share": 50}], def, d), "", "滚口配裹，成立")
	t.ok(SW.check_pair({"on": "roll_own"}, [{"a": "rollall"}], def, d).contains("自己喂自己"), "等滚又震滚，不成")
	t.ok(SW.check_pair({"on": "full"}, [{"a": "dump", "shape": "方"}], def, d).contains("什么都不进"), "倒却没处攒")
	t.ok(SW.check_pair({"on": "call_opp"}, [{"a": "cut", "v": 10}], def, d).contains("自己喂自己"), "等数声又断声")


func test_roll_mouth_on_round(t) -> void:
	var r := S.swap_part(H.hand(1, "gundan"), "mouth", {"part": "k13"})
	t.passed(r, "滚口装到滚蛋上（落圆不是震）")


func test_lining_checks(t) -> void:
	t.refused(S.swap_part(H.hand(1, "luojingshi"), "lining", {"part": "c09"}), "不接雨", "不接雨的不吃快衬")
	t.refused(S.swap_part(H.hand(1, "gundan"), "lining", {"part": "c05"}), "一格", "一格的不吃容衬")
	var r := S.swap_part(H.hand(1, "gundan"), "lining", {"part": "c01"})
	t.passed(r, "沿衬")
	var r2 := S.swap_part(r["item"], "lining", {"part": "c02"})
	t.passed(r2, "换一层衬")
	t.eq(r2["returned"], {"part": "c01"}, "旧衬退回来")


func test_scrap(t) -> void:
	var r := S.scrap(H.hand(1, "shiniezi", 0, 1, {"inner": H.hand(2, "gundan", 0, 0)}), "bottom")
	t.passed(r, "拆石碾子")
	t.eq(r["part"]["from"], "shiniezi", "得到它的底")
	t.eq(r["out"][0]["uid"], 2, "套着的回背囊")
	t.refused(S.scrap(H.hand(1, "gundan", 0, 1, {"quest": "man"}), "mouth"), "拆不得", "有托付不拆")
	var both := S.scrap(H.hand(1, "gundan"), "mouth", {}, {"scrap_both": true})
	t.eq(both["parts"].size(), 2, "勾提：口底都给")
	var back := S.scrap(H.hand(1, "gundan", 0, 1, {"mouth": {"part": "k01"}}), "mouth")
	t.eq(back["part"], {"part": "k01"}, "换过的那处拆出来是那个外来零件")


func test_early_clash(t) -> void:
	var r := S.swap_part(H.hand(1, "shiniezi"), "lining", {"part": "c19"})
	t.refused(S.swap_part(r["item"], "mouth", {"part": "k05"}), "太便宜", "开场敞开再配早口不成")
	var m := S.swap_part(H.hand(1, "shiniezi"), "mouth", {"part": "k05"})
	t.refused(S.accept_quest(m["item"], "geyeyu", 3), "太便宜", "早口再收隔夜雨不成")
