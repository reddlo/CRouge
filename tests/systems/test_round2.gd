## 第二轮审查（docs/reports/2026-12-26-systems-review.json）要的修正，每条一个测试。
extends RefCounted

const H := preload("res://tests/systems/h.gd")
const S := preload("res://src/systems/ops.gd")
const A := preload("res://src/systems/assemble.gd")
const B := preload("res://src/systems/budget.gd")
const TX := preload("res://src/systems/sys_text.gd")


func test_event_mouths_priced_by_secs(t) -> void:
	var d := H.db()
	t.eq(B.mouth_k({"on": "rise"}, 10, d), 21, "涨口装十秒件：210 ÷ 10")
	t.eq(B.mouth_k({"on": "in_fall"}, 3, d), 83, "里应装三秒件：250 ÷ 3")
	var r := S.swap_part(H.hand(1, "yacangshi", 1, 1), "mouth", {"part": "k22"})
	var share: int = A.item(r["item"])["def"]["abil"][0]["do"][0]["share"]
	t.ok(share < 40, "十秒的压舱石装涨口，每次只剩两成多（%d）" % share)


func test_once_mouth_cap_and_start(t) -> void:
	var d := H.db()
	t.eq(B.clamp_pct(900, {"on": "call_opp", "nth": 2, "max": 1}, d), 450, "每场一次封顶 450")
	t.eq(B.clamp_pct(900, {"on": "full"}, d), 240, "别的 240")
	t.eq(B.mouth_k({"on": "start"}, 5, d), 300, "开场白一次顶三次")


func test_dents_shrink_with_mouth(t) -> void:
	# 期望值不写死：按唠叨口装在这件宿主上的换口比例现算（宿主的秒数、口价表改了也跟着走）
	var host := H.hand(1, "yacangshi", 1, 1)
	var secs := int(H.db()["items"]["yacangshi"]["secs"])
	var ratio: int = B.mouth_ratio({"on": "full"}, H.db()["parts"]["k20"]["mouth"], secs, H.db())[0]
	var furuan: int = int(H.db()["dents"]["furuan"]["fx"]["add_act"][0]["share"])
	var want := maxi(1, furuan * mini(100, ratio) / 100)
	var h := host.duplicate(true)
	h["mouth"] = {"part": "k20"}
	h["dents"] = [{"id": "furuan"}]
	var acts: Array = A.item(h)["def"]["abil"][0]["do"]
	t.eq(acts[acts.size() - 1]["share"], want, "唠叨装 %d 秒件比例 %d%%，服软的 %d 跟着缩" % [secs, ratio, furuan])
	t.ok(want < furuan, "确实缩了")


func test_bottom_total_rules(t) -> void:
	var r := S.swap_part(H.hand(1, "dingzhen", 1, 1), "bottom", {"part": "d01"})
	t.passed(r, "顶针换敦实")
	var bi := A.item(r["item"])
	t.eq(bi["def"]["tune"], 100, "高校准系数不跟着新底走")
	t.eq(bi["def"]["abil"][0]["do"][0]["share"], 85, "落块类乘 85%")


func test_main_index_pinned(t) -> void:
	var r := S.swap_part(H.hand(1, "qiaomenzhuan", 0, 1), "mouth", {"part": "k09"})
	t.passed(r, "敲门砖换里应")
	var b := A.build(r["item"], {}, H.db())
	t.eq(str(b["def"]["abil"][b["def"]["_main"]]["on"]), "in_fall", "主效果还是原来那条（换了口以后不漂回开场那条）")


func test_early_clash_three_paths(t) -> void:
	var a: Dictionary = S.swap_part(H.hand(1, "shiniezi", 1, 1), "mouth", {"part": "k05"})["item"]
	var b: Dictionary = S.swap_part(H.hand(2, "shiniezi", 1, 0), "lining", {"part": "c19"})["item"]
	t.refused(S.merge(a, b), "too much at the start", "合档带进开场敞开和赶早")
	t.refused(S.add_dent(a, {"id": "men"}), "too much at the start", "后来压出闷也不行")
	var q: Dictionary = S.accept_quest(H.hand(3, "shiniezi", 1, 1), "douhao", 3)["item"]
	t.refused(S.swap_part(q, "mouth", {"part": "k21"}), "too much at the start", "开场白撞开场水")


func test_deliver_dent_from(t) -> void:
	var h: Dictionary = S.accept_quest(H.hand(1, "gundan"), "menkan", 3)["item"]
	var d: Dictionary = S.deliver(h)["item"]
	t.eq(d["dents"][0], {"id": "yan", "from": "menkan"}, "痕记着是哪件托付磕的")
	t.eq(TX.dent_text(d["dents"][0]), "From delivering Half a Door Sill. Your balls stop at this item and don't roll away.", "说明前头接来历")


func test_handles(t) -> void:
	t.refused(S.merge(H.hand(1, "gundan"), H.hand(2, "gundan"), [], {}, {"no_merge": true}), "can't merge", "两头钩不许合")
	var two := H.hand(1, "gundan", 0, 1, {"mouth": {"part": "k01"}})
	t.passed(S.swap_part(two, "bottom", {"part": "d02"}, {}, {"both_parts": true, "foreign_max": 3}), "两头钩口底都能换")
	var nap := A.item(H.hand(1, "gundan"), {"opts": {"nap_empty": 30}})
	t.eq(nap["def"]["abil"][1]["on"], "start", "塌腰：空肚子开场睡")
	t.ok(not A.item(H.hand(1, "gundan"), {"opts": {"nail_all": true}}).has("def"), "一身坑只拨开关")
	t.eq(A.item(H.hand(1, "gundan"), {"opts": {"nail_all": true}})["nailed"], true, "一身坑：全钉")
	t.passed(S.nest(H.hand(1, "gundan"), H.hand(2, "menkan"), {}, {"nest_any_size": true}), "弯里弯：一样大也套得进")


func test_belly_free_dent(t) -> void:
	var h := H.hand(1, "shiniezi", 0, 1, {"quest": "changding", "dents": [{"id": "busuan"}]})
	t.passed(S.nest(h, H.hand(2, "gundan")), "不算：装着托付也能再套")


func test_pct_words(t) -> void:
	t.eq(TX.pct(100), "100%", "原样")
	t.eq(TX.pct(55), "55%", "五十五")
	t.eq(TX.pct(61), "61%", "写真数，不凑整（第五轮试玩）")
	t.eq(TX.pct(170), "170%", "超过一倍")


func test_texts_have_numbers(t) -> void:
	var s := TX.plank_text("dingban", 5)
	t.ok(not s.contains("{n}") and s != "", "板材的数填上了：%s" % s)
	var p := TX.part_text("k09", H.hand(1, "yacangshi", 1, 1))
	t.ok(p.contains("%") and not p.contains("{pct}"), "里应装在压舱石上写明效果是原来的百分之几：%s" % p)
	t.ok(TX.flaw_off_text(1, "xintoushi").contains("%"), "修好缺陷写明效果是原来的百分之几")


func test_no_placeholder_left(t) -> void:
	for id in H.db()["planks"]:
		var s := TX.plank_text(id, 5)
		t.ok(not s.contains("{"), "板材 %s 说明没填完：%s" % [id, s])
	for id in H.db()["parts"]:
		t.ok(not TX.part_text(id).contains("{"), "零件 %s 说明没填完" % id)
