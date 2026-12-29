extends RefCounted
## 代码审查第二轮（docs/reports/2026-12-26-code-review-2.json）「剧情接入与跨局」归一局骨架的几条。
## run_tests.gd 的 t_review2 调 run_all。

var t: Object


func run_all(tester: Object) -> void:
	t = tester
	for f in ["s3_ransom_unlocks_ding", "s3_all_handles_all_endings", "s0_mainline_ignores_clue_cap", "s11_fresh_first", "s11_first_run_only", "s4_when_keys", "k6_story_keys_fresh", "k1_when_new_keys", "k7_next_foe_is_true", "s9_override_sticks", "s10_words", "k2_last_shelf", "k1_bind", "k3_recipient", "k5_again", "k5_again_all_scenes", "c0_bag_card_is_single", "p9_stalls", "w_dianzi_same", "r_dianzi_rest_gap", "w_report_handle_nights", "f_switch_adds", "m_map_variety", "m_map_no_repeat", "e_ending_cause", "l_loss_tip", "l_nail_tip", "f_override_own_lineup", "d_dianzi_across_runs", "d_dianzi_gap", "dao_service_real_price", "k_kept_by", "n_news_kind", "n_sell_news", "n_view_news_kind"]:
		call(f)


func ok(cond: bool, what: String) -> void:
	t.ok(cond, "审查二 " + what)


## 架上随便收下第 n 件托付，再真交一次（交货场面选第一项）。
func deliver_quest(s: Dictionary, n: int) -> Dictionary:
	for id in ["menkan", "dadutan", "hulupiao", "yaxiangdi", "guogai", "lengbandeng"]:
		var h := RunShelf.new_item(s, id, 0)
		if RunShelf.place_new(s, h) != "":
			continue
		if RunVerbs.quest_in(s, int(h["uid"]), n) == "":
			var r: Dictionary = s["quests"][-1]
			s["phase"] = "event"
			RunEvents.start_delivery(s, int(r["uid"]), str(r["id"]))
			return RunFlow.act(s, {"do": "choose", "i": 0})
	return {"ok": false, "error": "没有收得下的"}


## 走到第八晚赢下来、进结局，选 kind（选不到返回空）；next 收尾。
func end_with(s: Dictionary, kind: String) -> Dictionary:
	s["day"] = 8
	s["high"] = 0
	RunEnd.enter(s, 1 if kind == "先住下" else 0)
	var r := {"ok": true, "state": s}
	if str(s["now"]["ending"]) == "":
		if kind == "动了一下":
			r = RunFlow.act(s, {"do": "pick", "i": 0})
		else:
			var hit: Array = s["now"]["choices"].filter(func(c): return str(c["kind"]) == kind)
			if hit.is_empty():
				return {}
			r = RunFlow.act(s, {"do": "choose", "i": int(hit[0]["i"])})
	if not r["ok"] or str(r["state"]["now"]["ending"]) != kind:
		return {}
	if bool(r["state"]["now"]["done"]):
		return r["state"]
	var r2 := RunFlow.act(r["state"], {"do": "next"})
	return r2["state"] if r2["ok"] and bool(r2["state"]["now"]["done"]) else {}


## 剧情 3：真交一次赎条，再并跨局存档，一身坑解开。
func s3_ransom_unlocks_ding() -> void:
	var s := RunFlow.new_run(7, "plain", 0, {"runs": 2})
	s["day"] = 3
	var n := int(RunQuests.by_id("shutiao").get("no", 32))
	var r := deliver_quest(s, n)
	ok(r["ok"], "剧情3 赎条交得出去 %s" % str(r.get("error", "")))
	var st := end_with(r["state"], "先住下")
	ok(not st.is_empty(), "剧情3 交完赎条能收尾")
	var m := RunSave.merge_meta(RunSave.new_meta(), st)
	ok(m["unlocked"].has("ding"), "剧情3 交了赎条，一身坑解开")


## 剧情 3：六种弯法按真条件一种种解开，每种都走一次「平」，第六种走的是「差一粒」；五个结局各走到一次。
func s3_all_handles_all_endings() -> void:
	var m := RunSave.new_meta()
	m["runs"] = 2
	var hs: Array = RunSys.handles()
	var kinds := {}
	var seed := 100
	for hi in hs.size():
		var id := str(hs[hi]["id"])
		seed += 1
		var s := RunFlow.new_run(seed, "", 0, m)
		var r := RunFlow.act(s, {"do": "choose", "i": hi})
		ok(r["ok"], "剧情3 第 %d 种弯法 %s 选得了：%s" % [hi + 1, id, r.get("error", "")])
		if not r["ok"]:
			return
		s = r["state"]
		_earn_next_unlock(s, hi)
		if hi == 5:
			s["day"] = 8
			s["high"] = 0
			RunEnd.enter(s, 0)
			var last := RunEnd.ending_data("平", s)
			ok(str(RunScenesData.by_id("ending_flat_last").get("frames", [""])[0]) == str(last.get("stage", "?")), "剧情3 六种走满前最后一次「平」是「差一粒」")
		var st := end_with(s, "平")
		ok(not st.is_empty(), "剧情3 %s 走得到「平」" % id)
		if st.is_empty():
			return
		kinds["平"] = true
		m = RunSave.merge_meta(m, st)
	ok(m["ending5"].size() == 6, "剧情3 六种弯法都走过「平」：%s" % str(m["ending5"]))
	# 其余四个结局
	var s1 := RunFlow.new_run(201, "plain", 0, m)
	kinds["先住下"] = not end_with(s1, "先住下").is_empty()
	var s2 := RunFlow.new_run(202, "plain", 0, m)
	kinds["动了一下"] = not end_with(s2, "动了一下").is_empty()
	var s3 := RunFlow.new_run(203, "plain", 0, m)
	s3["flags"]["垫子.歇过"] = true
	s3["flags"]["你.站正"] = true
	kinds["今晚我来"] = not end_with(s3, "今晚我来").is_empty()
	var s4 := RunFlow.new_run(204, "plain", 0, m)
	for id in ["menkan", "pingsai", "guogai"]:
		var h := RunShelf.new_item(s4, id, 0)
		RunShelf.place_new(s4, h)
		h["quest_dead"] = true
	kinds["本户"] = not end_with(s4, "本户").is_empty()
	for k in ["先住下", "动了一下", "本户", "今晚我来", "平"]:
		ok(bool(kinds.get(k, false)), "剧情3 结局「%s」走得到" % k)


## 第 hi 局顺手做到下一种弯法的解锁条件。一身坑要真交赎条。
func _earn_next_unlock(s: Dictionary, hi: int) -> void:
	# 解锁改成累计了（重玩 2）：数从 handles.json 的 need 取，这一局一口气做够
	var need := {}
	for h in RunSys.handles():
		if h.get("need") is Dictionary:
			need[str(h["id"])] = int(h["need"]["n"])
	match hi:
		0:
			s["tier3_made"] = int(need["jia"])
		1:
			s["swaps"] = int(need["gou"])
		2:
			s["delivered"] = int(need["dou"])
		3:
			s["nests"] = int(need["tao"])
		4:
			var r := deliver_quest(s, int(RunQuests.by_id("shutiao").get("no", 32)))
			if r["ok"]:
				s.merge(r["state"], true)
			# 交完托付的场面不留在架上，「平」要架上没有别人的东西
			for h in s["shelf"]:
				h.erase("quest")
			s["quests"] = []


func _eligible_ids(s: Dictionary) -> Array:
	return RunScenesData.eligible(s).map(func(sc): return str(sc["id"]))


## 剧情 0：线索上限只挡非主线。
func s0_mainline_ignores_clue_cap() -> void:
	var s := RunFlow.new_run(11, "plain", 0, {})
	s["seen"] = ["day1_filler", "fengkou_bundle"]
	s["clues"] = {"nailed_flat": 3}
	s["day"] = 8
	ok(_eligible_ids(s).has("night8_eve"), "剧情0 第一局看过凑数和封口那包，第八天 night8_eve 仍能出")
	ok(not _eligible_ids(s).has("biehuang_layers"), "剧情0 非主线到数照样不出")
	var s2 := RunFlow.new_run(12, "plain", 0, {"runs": 2})
	s2["seen"] = ["biehuang_layers", "shai_luggage"]
	s2["clues"] = {"nailed_flat": 2}
	s2["day"] = 2
	ok(RunScenesData._ok(s2, RunScenesData.by_id("fengkou_bundle")), "剧情0 第二天先看过两段钉子的非主线，封口那包仍能出")


## 剧情 11：没见过的优先，都见过挑最久没见的；跨局存档记下每段最后出现在第几局。
func s11_fresh_first() -> void:
	var a := {"id": "a"}
	var b := {"id": "b"}
	var c := {"id": "c"}
	var s := {"seen_ever": ["a", "b"], "hist": {"seen_last": {"a": 1, "b": 3}}}
	ok(RunMap.fresh_first(s, [a, b, c]) == [c], "剧情11 有没见过的就只在没见过的里挑")
	ok(RunMap.fresh_first(s, [a, b]) == [a], "剧情11 都见过了挑最久没见的")
	var old := {"seen_ever": ["a", "b"], "hist": {"seen_last": {"b": 3}}}
	ok(RunMap.fresh_first(old, [a, b]) == [a], "剧情11 老存档没记第几局的算最久")
	var st := RunFlow.new_run(3, "plain", 0, {})
	st["meta_delta"]["seen"] = ["x1"]
	var m := RunSave.merge_meta(RunSave.new_meta(), st)
	st["meta_delta"]["seen"] = ["x2"]
	m = RunSave.merge_meta(m, st)
	ok(int(m["seen_last"]["x1"]) == 1 and int(m["seen_last"]["x2"]) == 2, "剧情11 跨局存档记下最后出现在第几局 %s" % str(m["seen_last"]))
	ok(RunFlow.new_run(4, "plain", 0, m)["hist"]["seen_last"].has("x2"), "剧情11 开局抄进 hist")
	# 真路口：第二局起，上一局看过的非主线不会压过没见过的
	var m2 := RunSave.new_meta()
	m2["runs"] = 3
	var s2 := RunFlow.new_run(21, "plain", 0, m2)
	s2["day"] = 3
	var cands: Array = RunScenesData.eligible(s2).filter(func(x): return str(x.get("kind", "")) != "mainline")
	if cands.size() >= 2:
		m2["seen"] = [str(cands[0]["id"])]
		m2["seen_last"] = {str(cands[0]["id"]): 3}
		var hit := 0
		for seed in 40:
			var s3 := RunFlow.new_run(300 + seed, "plain", 0, m2)
			s3["day"] = 3
			var o := RunMap._scene_opt(s3, cands, [])
			hit += 1 if str(o["pay"]["scene"]) == str(cands[0]["id"]) else 0
		ok(hit == 0, "剧情11 上一局看过的那段，还有没见过的时不出（出了 %d 次）" % hit)


## 剧情 11：第一局专用的开场（凑数）第二局起不出；同一局看过的不再出。
func s11_first_run_only() -> void:
	var s1 := RunFlow.new_run(31, "plain", 0, {})
	s1["seen"] = []
	s1["day"] = 1
	ok(_eligible_ids(s1).has("day1_filler"), "剧情11 第一局第一天有凑数")
	var s2 := RunFlow.new_run(32, "plain", 0, {"runs": 1, "seen": ["day1_filler"]})
	s2["seen"] = []
	s2["day"] = 1
	var ids := _eligible_ids(s2)
	ok(not ids.has("day1_filler") and ids.has("day1_again"), "剧情11 第二局第一天只有又凑一回，没有凑数 %s" % str(ids.filter(func(x): return str(x).begins_with("day1"))))
	s2["seen"] = ["day1_again"]
	ok(not _eligible_ids(s2).has("day1_again"), "剧情11 同一局看过的不再出")


## 剧情 4：when 里的 debt、away_at 真看局面；不认得的键当不满足。
func s4_when_keys() -> void:
	var s := RunFlow.new_run(41, "plain", 0, {"runs": 2})
	s["day"] = 4
	var sc := RunScenesData.by_id("aige_ring_grown")
	if not sc.is_empty():
		var lead := str(sc.get("cast", [""])[0])
		if s["people"].has(lead):
			s["people"][lead]["here"] = true
		ok(not RunScenesData._ok(s, sc), "剧情4 没欠债，长了一圈不出")
		s["debt"] = {"repay": 8, "due": 3, "iou": 0}
		ok(not RunScenesData._ok(s, sc), "剧情4 欠着但还没长欠条，也不出")
	ok(RunScenesData.debt_ok({"debt": {"iou": 5}}, "grown") and not RunScenesData.debt_ok({"debt": null}, "grown"), "剧情4 debt grown 看欠条")
	ok(not RunScenesData.away_at({"away": []}, "拿着呢") and RunScenesData.away_at({"away": [{"to": "拿着呢"}]}, "拿着呢"), "剧情4 away_at 看离开架子的那件在谁手里")
	ok(not RunScenesData._extra_ok(s, {"day": [1, 8], "no_such_key": 1}), "剧情4 不认得的条件键当不满足")
	ok(RunScenesData._extra_ok(s, {"day": [7, 7], "pick_lines": 2}), "剧情4 pick_lines 不挡第七天主线")


## 契约七第六节：名单重新生成一遍和库里的一致。
func k6_story_keys_fresh() -> void:
	var have := FileAccess.get_file_as_string(RunStoryKeys.PATH)
	ok(have == RunStoryKeys.text(), "契约七 data/run/story_keys.json 是最新的（不是就跑 tests/run/export_story_keys.gd）")


## 契约七第一节：history.last_ending、筛选的 nights_min、expired。
func k1_when_new_keys() -> void:
	var m := RunSave.new_meta()
	m["endings"] = ["今晚我来", "先住下"]
	var s := RunFlow.new_run(51, "plain", 0, m)
	ok(RunHistory.ok(s, {"last_ending": ["is", "settle"]}) and not RunHistory.ok(s, {"last_ending": ["is", "tonight"]}), "契约七 last_ending 只看上一局")
	var h := {"id": "menkan", "tier": 0, "cell": 1, "nights": 2, "expired": 1}
	ok(RunScenesData.match_item(s, h, {"nights_min": 2}) and not RunScenesData.match_item(s, h, {"nights_min": 3}), "契约七 nights_min")
	ok(RunScenesData.match_item(s, h, {"expired": 1}) and not RunScenesData.match_item(s, {"id": "menkan", "tier": 0, "cell": 1}, {"expired": 1}), "契约七 expired")


## 契约七第七节 / 剧情 9：打听到的明晚对手第二天真来；没问过的不动随机流。
func k7_next_foe_is_true() -> void:
	var s := RunFlow.new_run(61, "plain", 0, {"runs": 2})
	s["day"] = 3
	var plain: Dictionary = s.duplicate(true)
	var f := RunFoes.next_foe(s)
	ok(not f.is_empty() and str(f.get("name", "")) != "", "剧情9 问得到明晚的对手")
	ok(s["rng"] == plain["rng"], "剧情9 打听不动今天的随机流")
	ok(RunFoes.next_foe(s) == f, "剧情9 再问还是同一位")
	RunFlow.start_day(s)
	ok(str(s["tonight"]["name"]) == str(f["name"]) and s["tonight"]["items"] == f["items"], "剧情9 第二天真来的就是打听到的那位（%s / %s）" % [s["tonight"]["name"], f["name"]])
	s["day"] = 7
	ok(str(RunFoes.next_foe(s).get("name", "")) == "封口", "剧情9 第七天问明晚是封口")
	s["day"] = 8
	ok(RunFoes.next_foe(s).is_empty(), "剧情9 第八天没有明晚")


## 剧情 9：清早换的对手不被 start_day 重抽盖掉；旧提手 old:$old 换成往局的你；第八晚换不掉。
func s9_override_sticks() -> void:
	var s := RunFlow.new_run(62, "plain", 0, {"runs": 2})
	s["day"] = 5
	RunLater.add(s, {"after": "next_morning", "do": {"foe": "who:没拆"}}, {}, "test")
	RunFlow.start_day(s)
	ok(int(s["day"]) == 6 and str(s["tonight"]["name"]) == "没拆", "剧情9 清早换的对手第六晚真是没拆（%s）" % s["tonight"]["name"])
	var past := {"id": "past_1_9", "run": 1, "by_day": {"3": {"items": [{"id": "gundan", "tier": 0, "cell": 1}]}}, "origin": "你第 1 局", "hint": "滚", "line": ""}
	var s2 := RunFlow.new_run(63, "plain", 0, {"runs": 3, "past": [past]})
	s2["day"] = 3
	RunFoes.override(s2, "old:$old")
	ok(str(s2["tonight"].get("kind", "")) == "往局", "剧情9 旧提手「今晚跟它压」真换成往局的你")
	var s3 := RunFlow.new_run(64, "plain", 0, {"runs": 2})
	s3["day"] = 8
	s3["tonight"] = RunFoes.tonight(s3)
	var before := str(s3["tonight"]["name"])
	RunFoes.override(s3, "who:没拆")
	ok(str(s3["tonight"]["name"]) == before, "剧情9 第八晚的封口换不掉")


## 剧情 10 / 契约七第四节：天色、占位符、缺数据整句不出、一堆少一粒按三十九。
func s10_words() -> void:
	var s := RunFlow.new_run(71, "plain", 0, {"runs": 2})
	s["step"] = 2
	ok(not RunWords.sky_ok(s, "early") and not RunWords.sky_ok(s, "late"), "剧情10 第二步既不是早也不是晚")
	s["step"] = 1
	ok(RunWords.sky_ok(s, "early") and not RunWords.sky_ok(s, "late"), "剧情10 第一步是早")
	ok(str(RunWords.fill_line(s, "{vote:20}。")) == "20 to 20。", "剧情10 四十粒时二十比二十")
	s["flags"]["一堆.少一粒"] = true
	ok(str(RunWords.fill_line(s, "{vote:20}。")) == "20 to 19。", "剧情10 少一粒以后二十比十九")
	ok(RunWords.fill_line(s, "第{old.run}局吞下的{old.ate}。") == null, "契约七 没有往局，这句整句不出")
	ok(str(RunWords.fill_line(s, "{x}在{foe}那儿")).begins_with("{x}在"), "契约七 bind 变量原样留着")
	var past := {"id": "p", "run": 2, "swallowed": {"id": "gundan", "tier": 0}, "lost_night": 5, "lost_to": "撑着", "by_day": {}}
	var s2 := RunFlow.new_run(72, "plain", 0, {"runs": 3, "past": [past]})
	ok(str(RunWords.fill_line(s2, "第{old.run}局吞下的{old.ate}，第{old.lost_night}晚输给{old.lost_to}")) == "第2局吞下的%s，第5晚输给%s" % [RunData.item("gundan")["name"], RunWords.who_show("撑着")], "契约七 old.* 从存档那一局填")
	s2["day"] = 3
	var nf := RunFoes.next_foe(s2)
	ok(str(RunWords.fill_line(s2, "明晚是{next_foe}")) == "明晚是%s" % RunWords.who_show(str(nf["name"])), "契约七 next_foe 和打听到的一样")


## 契约七第二节（系统那半）：结局一把架上最沉三件存进 meta，下一局 hist 里看得到；往局记下输给谁、托付给谁。
func k2_last_shelf() -> void:
	var s := RunFlow.new_run(81, "plain", 0, {})
	for id in ["menkan", "dadutan", "hulupiao", "gundan"]:
		RunShelf.place_new(s, RunShelf.new_item(s, id, 1))
	s["history"] = [{"day": 2, "winner": 1, "foe": "撑着", "lineup": []}]
	var st := end_with(s, "先住下")
	var m := RunSave.merge_meta(RunSave.new_meta(), st)
	ok(m["last_shelf"].size() == 3, "契约七 结局一存三件 %s" % str(m["last_shelf"]))
	ok(RunFlow.new_run(82, "plain", 0, m)["hist"]["last_shelf"].size() == 3, "契约七 下一局 hist 里有 last_shelf")
	var s2 := RunFlow.new_run(83, "plain", 0, m)
	s2["history"] = [{"day": 4, "winner": 1, "foe": "别晃", "lineup": []}]
	var st2 := end_with(s2, "动了一下")
	var m2 := RunSave.merge_meta(m, st2)
	ok(m2["last_shelf"].is_empty(), "契约七 不是结局一，last_shelf 清空")
	ok(int(m2["past"][-1]["lost_night"]) == 4 and str(m2["past"][-1]["lost_to"]) == "别晃", "契约七 往局记下第几晚输给谁")


## 契约七第一节：optional 挑不到绑 0 并压暗「手里没有」；away_item 绑到存在那位手里的那件。
func k1_bind() -> void:
	var s := RunFlow.new_run(91, "plain", 0, {"runs": 2})
	var sc := {"id": "t", "bind": {"x": {"pick": "first", "from": "shelf", "filter": {"id": "menkan"}, "optional": true}},
		"choices": [{"text": "拿{x}来", "now": [{"lose_item": "$x"}]}, {"text": "走", "now": []}]}
	var b := RunScenesData.bind(s, sc)
	ok(not b.has("_fail") and int(b["x"]) == 0, "契约七 optional 挑不到绑成 0，整段照出")
	ok(RunScenesData.choice_dim(s, sc["choices"][0], b) == RunScenesData.NOT_HELD and RunScenesData.choice_dim(s, sc["choices"][1], b) == "", "契约七 用到它的选项压暗写手里没有")
	var h := RunShelf.new_item(s, "menkan", 0)
	s["away"] = [{"item": h, "back_day": 9, "back": {}, "to": "拿着呢"}]
	var sc2 := {"id": "t2", "bind": {"kept": {"pick": "away_item", "from": "away", "filter": {"to": "拿着呢"}}}, "choices": []}
	ok(int(RunScenesData.bind(s, sc2).get("kept", 0)) == int(h["uid"]), "契约七 away_item 绑到存在拿着呢那儿的那件")
	s["away"][0]["to"] = "别人"
	ok(RunScenesData.bind(s, sc2).has("_fail"), "契约七 不在那位手里就绑不上")


## 契约七第三节 / 剧情 7：收件人不在按 to_else 换人；都不在压暗那一项；收过的压暗；路口不派收件人不在的托付。
func k3_recipient() -> void:
	var s := RunFlow.new_run(92, "plain", 0, {"runs": 2})
	var here: String = s["cast"][0]
	var gone := ""
	for n in ["垫子", "一堆", "倒倒", "浅浅", "封口", "晒两天", "一肚子", "响得很", "隔代", "撑着", "拿着呢", "沾光", "漏网", "别晃", "两片", "挨个儿", "先押着", "过堂", "没拆", "掂掂"]:
		if not s["cast"].has(n):
			gone = n
			break
	ok(gone != "", "契约七 第二局起有没来的人")
	var q := {"n": 999, "id": "tq", "to": gone, "deliver": [{"who": gone, "text": "a"}], "to_else": [{"to": here, "deliver": [{"who": here, "text": "b"}]}]}
	var r := RunMap.recipient(s, q)
	ok(str(r.get("to", "")) == here and str(r["deliver"][0]["text"]) == "b", "契约七 收件人不在，按 to_else 换成在场的，用他那份话")
	ok(RunMap.recipient(s, {"to": gone}).is_empty(), "契约七 都不在就没有收件人")
	var real: Dictionary = {}
	for n in RunQuests.all():
		var qq := RunQuests.by_n(int(n))
		if str(qq.get("to", "")) == gone and qq.get("to_else", []).is_empty():
			real = qq
			break
	if not real.is_empty():
		var ch := {"text": "收下", "now": [{"quest_in": {"quest": int(real["n"]), "into": "pick"}}]}
		ok(RunScenesData.choice_dim(s, ch, {}) == "%s isn't here this run" % RunWords.who_show(gone), "剧情7 场面里收件人没来，只压暗那一项")
		s["offered"].append(int(real["n"]))
		ok(RunScenesData.choice_dim(s, ch, {}) == RunScenesData.TAKEN, "剧情7 这一局收过的那项压暗")


## 契约七第五节：上回选的第几项决定这回的开头；没记录走 seen_again；第四次起 from_4th。
func k5_again() -> void:
	var sc := {"id": "tt", "stage": "原样", "lines": [{"who": "a", "text": "1"}],
		"again": [{"last": [0], "stage": "上回收了", "lines": []}, {"last": [1, 2], "stage": "上回没收", "lines": []}],
		"seen_again": {"stage": "又来了", "lines": []}, "choices": []}
	var s := RunFlow.new_run(93, "plain", 0, {"runs": 2})
	ok(str(RunScenesData.version(s, sc)["stage"]) == "原样", "契约七 没见过的原样")
	s["seen_ever"] = ["tt"]
	ok(str(RunScenesData.version(s, sc)["stage"]) == "又来了", "契约七 见过没记录走 seen_again")
	RunScenesData.record_pick(s, "tt", 2)
	var m := RunSave.merge_meta(RunSave.new_meta(), s)
	var s2 := RunFlow.new_run(94, "plain", 0, m)
	s2["seen_ever"] = ["tt"]
	ok(str(RunScenesData.version(s2, sc)["stage"]) == "上回没收", "契约七 按上回选的第几项换开头")
	var fb := RunScenesData.by_id("fengkou_bundle")
	if fb.get("repeat") is Dictionary and fb["repeat"].get("from_4th") is Dictionary:
		var s3 := RunFlow.new_run(95, "plain", 0, {"runs": 3, "seen": ["fengkou_bundle"], "seen_n": {"fengkou_bundle": 3}})
		ok(str(RunScenesData.version(s3, fb)["stage"]) == str(fb["repeat"]["from_4th"]["stage"]), "契约七 封口那包第四次起用 from_4th")


## 剧情 11 / 契约七第五节：写了 again 的三十段逐段、每个选项走一遍——这局选第 i 项，下一局再遇到，念的是对着第 i 项的那一版，没有空词。
## 骨架线在 events.gd 接上 version、record_pick 以前，只验系统这半（record_pick 直接记）；接上以后自动走真局。
func k5_again_all_scenes() -> void:
	var src: String = (load("res://src/run/events.gd") as GDScript).source_code
	var wired: bool = src.contains("RunScenesData.version") and src.contains("record_pick")
	if not wired:
		print("  （审查二 again 真局那半跳过：等骨架线在 events.gd 接 RunScenesData.version 和 record_pick）")
	var bad: Array = []
	var n := 0
	for sc in RunData.get_all()["scenes"]:
		if not sc.get("again") is Array or (sc["again"] as Array).is_empty():
			continue
		n += 1
		for i in sc.get("choices", []).size():
			var why := _again_once(sc, i, wired)
			if why != "":
				bad.append("%s 第 %d 项：%s" % [sc["id"], i, why])
	ok(n >= 30, "剧情11 写了 again 的有 %d 段" % n)
	ok(bad.is_empty(), "剧情11 again 逐段逐项都对：%s" % "；".join(bad.slice(0, 6)))


func _again_once(sc: Dictionary, i: int, wired: bool) -> String:
	var id := str(sc["id"])
	var days: Array = sc.get("when", {}).get("day", [3, 3])
	var s := RunFlow.new_run(500 + i, "plain", 0, {"runs": 2})
	s["day"] = int(days[0])
	s["phase"] = "event"
	RunEvents.start_scene(s, sc)
	var st := s
	var r := RunFlow.act(s, {"do": "choose", "i": i})
	if r["ok"]:
		st = r["state"]
		while str(st["phase"]) == "pick" and r["ok"]:  # 选项要挑一件的，挑第一件接着结算
			r = RunFlow.act(st, {"do": "pick", "i": 0})
			if r["ok"]:
				st = r["state"]
	if not wired or not r["ok"]:
		RunScenesData.record_pick(st, id, i)
	var fin := end_with(st, "先住下")
	if fin.is_empty():
		return "收不了尾"
	var m := RunSave.merge_meta(RunSave.new_meta(), fin)
	m["runs"] = 3
	var want: Dictionary = {}
	for a in sc["again"]:
		if a.get("last", []).has(i):
			want = a
	var s2 := RunFlow.new_run(600 + i, "plain", 0, m)
	s2["day"] = int(days[0])
	var v := RunScenesData.version(s2, sc)
	if want.is_empty():
		return ""  # 这一项没写专门那版，走 seen_again
	if str(v["stage"]) != str(want["stage"]):
		return "开头不是对着上回那项的"
	var texts: Array = [str(v["stage"])]
	for l in v.get("lines", []):
		texts.append(str(l.get("text", "")) if l.get("text") != null else str(l.get("aside", "")))
	if wired:
		s2["phase"] = "event"
		RunEvents.start_scene(s2, sc)
		var b := RunEvents.body(s2)
		texts = [str(b["stage"])] + b["lines"].map(func(l): return str(l["text"]))
	for t in texts:
		var f: Variant = RunWords.fill_line(s2, t)
		var shown := str(f) if f != null else ""
		if f == null and wired:
			continue
		if t.strip_edges() == "" or shown.contains("<null>") or (wired and shown.contains("{")):
			return "有空词「%s」" % t
	return ""


## 卡面走引擎 single_card：同一件在背囊里的卡和单独摆一格建出来的，lines 一字不差（肚子、凹痕都算进数）。
func c0_bag_card_is_single() -> void:
	var s := RunFlow.new_run(101, "plain", 0, {"runs": 3})
	s["day"] = 4
	var host := RunShelf.new_item(s, "hulupiao", 1)
	host["inner"] = {"uid": 77, "id": "gundan", "tier": 1, "cell": 0}
	host["dents"] = ["men"]
	host["cell"] = 0
	s["bag"] = [host]
	var v := RunFlow.view(s)
	var bag_cards: Array = v["bag"]["items"]
	ok(not bag_cards.is_empty(), "卡面 背囊里有那件")
	if bag_cards.is_empty():
		return
	var built := Assemble.build(host, {}, SysData.db())
	var want := PhraseLive.single_card(built["bi"], RunCards.side_of(s))
	ok(JSON.stringify(bag_cards[0]["lines"]) == JSON.stringify(want["lines"]), "卡面 背囊里的卡和单独摆一格一字不差")
	var good := RunCards.card({"uid": 0, "id": "menkan", "tier": 2})
	ok(JSON.stringify(good["lines"]) == JSON.stringify(PhraseLive.single_card({"id": "menkan", "tier": 2})["lines"]), "卡面 摊上的货走同一个出口")


## 剧情 9：剧情给了摊子的六位也摆得出摊；第一局名单没有掂掂，第一局的场面、摊子也不让他出来。
func p9_stalls() -> void:
	for n in ["挨个儿", "两片", "响得很", "一肚子", "没拆", "沾光"]:
		ok(RunPeople.STALLS.has(n), "剧情9 %s 摆得出摊" % n)
	var seen := {}
	for seed in 30:
		var s := RunFlow.new_run(700 + seed, "plain", 0, {"runs": 3})
		for k in RunPeople.stall_keepers(s):
			seen[k] = true
	for n in ["挨个儿", "两片", "响得很", "一肚子", "没拆", "沾光"]:
		ok(seen.has(n), "剧情9 %s 真在路口摆过摊" % n)
	var s1 := RunFlow.new_run(731, "plain", 0, {})
	ok(not s1["cast"].has("掂掂") and not RunPeople.stall_keepers(s1).has("掂掂"), "剧情9 第一局没有掂掂，也不摆摊")
	var bad: Array = []
	for sc in RunData.get_all()["scenes"]:
		var w: Dictionary = sc.get("when", {})
		var h: Variant = w.get("history")
		var first_ok: bool = not (h is Dictionary and h.has("runs") and str(h["runs"][0]) == ">=" and int(h["runs"][1]) >= 1)
		if first_ok and str(sc.get("kind", "")) == "mainline" and sc.get("cast", []).has("掂掂"):
			bad.append(str(sc["id"]))
	ok(bad.is_empty(), "剧情9 第一局的主线不让掂掂出场 %s" % str(bad))


## {dianzi_n} 和骨架的计数同一份：歇过以后从一数起。
func w_dianzi_same() -> void:
	var s := RunFlow.new_run(111, "plain", 0, {"runs": 2})
	s["day"] = 5
	ok(str(RunWords.fill_value(s, "dianzi_n")) == RunEvents.count_words(RunEvents.dianzi_count(s)), "垫子的数和骨架同一份")
	s["dianzi_rest"] = 3
	ok(str(RunWords.fill_value(s, "dianzi_n")) == "2", "垫子歇过以后从一数起")


func _rest_state(m: Dictionary, seed: int) -> Dictionary:
	var s := RunFlow.new_run(seed, "plain", 0, m)
	s["day"] = 5
	RunShelf.place_new(s, RunShelf.new_item(s, "menkan", 2))
	return s


## 垫子歇晚：没到过结局四，连着两局都能遇到；到过以后，接下来两局遇不到，第三局起能遇到，只说 repeat 那一句。
func r_dianzi_rest_gap() -> void:
	var sc := RunScenesData.by_id("dianzi_rest")
	if sc.is_empty():
		return
	var m := {"runs": 2, "seen": ["dianzi_rest"], "seen_last": {"dianzi_rest": 2}, "endings": ["先住下", "先住下"]}
	ok(RunScenesData._ok(_rest_state(m, 121), sc), "垫子歇晚 没到过结局四，第三局能遇到")
	m["runs"] = 3
	m["seen_last"] = {"dianzi_rest": 3}
	ok(RunScenesData._ok(_rest_state(m, 122), sc), "垫子歇晚 没到过结局四，第四局也能遇到")
	var m2 := {"runs": 2, "seen": ["dianzi_rest"], "seen_last": {"dianzi_rest": 2}, "endings": ["先住下", "今晚我来"]}
	ok(not RunScenesData._ok(_rest_state(m2, 123), sc), "垫子歇晚 到过结局四，下一局遇不到")
	m2["runs"] = 3
	m2["endings"] = ["先住下", "今晚我来", "先住下"]
	ok(not RunScenesData._ok(_rest_state(m2, 124), sc), "垫子歇晚 到过结局四，再下一局也遇不到")
	m2["runs"] = 4
	m2["endings"] = ["先住下", "今晚我来", "先住下", "先住下"]
	var s5 := _rest_state(m2, 125)
	ok(RunScenesData._ok(s5, sc), "垫子歇晚 到过结局四，第三局起能遇到")
	var v := RunScenesData.version(s5, sc)
	ok(v["lines"].size() == 1 and str(v["lines"][0]["text"]).begins_with("I had a night off last time"), "垫子歇晚 再提只说那一句")


## {report}、{report_item}、{handle_nights} 存上了数据，不再整句不出。
func w_report_handle_nights() -> void:
	var sum := {"winner": 1, "pressure": [30, 32], "calls": [{"t": 70, "side": 1, "n": 1}, {"t": 80, "side": 1, "n": 2}, {"t": 90, "side": 1, "n": 3}],
		"shares": [{"name": "门槛", "idle": 5}, {"name": "滚蛋", "idle": 40}]}
	var rp := RunWords.battle_report(sum)
	ok(str(rp["text"]) == "when they filled bucket 3, you were 2 lighter" and str(rp["item"]) == "滚蛋", "报数 %s" % str(rp))
	ok(RunWords.battle_report({"winner": 2}).is_empty(), "打平不报")
	# 真打一晚：战后记下，明早的 {report} 填得出；并进跨局存档，下一局第一天也填得出
	var s := RunFlow.new_run(131, "plain", 0, {})
	var st := s
	for k in 80:
		if str(st["phase"]) == "night" or int(st["history"].size()) > 0:
			break
		var r := RunFlow.act(st, _first_ok(st))
		if not r["ok"]:
			break
		st = r["state"]
	ok(not st["history"].is_empty(), "报数 真打了一晚")
	if not st["history"].is_empty():
		var w := int(st["history"][-1]["winner"])
		ok((RunWords.fill_line(st, "昨晚{report}。") != null) == (w == 0 or w == 1), "报数 战后记下那句，明早填得出")
	var m := RunSave.merge_meta(RunSave.new_meta(), st)
	ok(m["report"] == st.get("report", {}), "报数 并进跨局存档")
	# 提手撑过几晚：到过结局四以后的局才记
	var m2 := RunSave.new_meta()
	var s4 := RunFlow.new_run(132, "plain", 0, m2)
	s4["history"] = [{"day": 1, "winner": 0, "foe": "a", "lineup": []}, {"day": 2, "winner": 0, "foe": "a", "lineup": []}]
	s4["flags"]["垫子.歇过"] = true
	s4["flags"]["你.站正"] = true
	m2 = RunSave.merge_meta(m2, end_with(s4, "今晚我来"))
	ok(int(m2["handle_nights"]) == 0, "提手 走到结局四那一局不算")
	var s5 := RunFlow.new_run(133, "plain", 0, m2)
	s5["history"] = [{"day": 1, "winner": 0, "foe": "a", "lineup": []}, {"day": 2, "winner": 1, "foe": "a", "lineup": []}, {"day": 3, "winner": 0, "foe": "a", "lineup": []}]
	m2 = RunSave.merge_meta(m2, end_with(s5, "先住下"))
	ok(int(m2["handle_nights"]) == 3, "提手 结局四以后那局撑过三晚")
	var s6 := RunFlow.new_run(134, "plain", 0, m2)
	ok(str(RunWords.fill_line(s6, "有{handle_nights}场是你们提手顶的")) == "有3场是你们提手顶的", "提手 {handle_nights} 填得出")


func _first_ok(st: Dictionary) -> Dictionary:
	var ph := str(st["phase"])
	match ph:
		"map":
			for o in st["now"]["options"]:
				if str(o["kind"]) == RunMap.KIND_WILD:
					return {"do": "go", "i": int(o["i"])}
			return {"do": "go", "i": 0}
		"shop", "pick":
			return {"do": "leave"}
		"event":
			return {"do": "choose", "i": 0} if RunEvents.body(st)["choices"].size() > 0 else {"do": "next"}
		"wild", "rack":
			return {"do": "fight"}
		"plank":
			return {"do": "leave"}
	return {"do": "next"}


## 场面给的开关叠在原有加成上，不盖掉。
func f_switch_adds() -> void:
	var u := {"belly": 135, "pct": 15, "tags": "沿圆"}
	RunFoes._apply_sw(u, {"belly": 10})
	RunFoes._apply_sw(u, {"pct": 10})
	RunFoes._apply_sw(u, {"tags": "软"})
	ok(int(u["belly"]) == 145, "开关 捎了三晚的件再坐一晚更沉（%d）" % int(u["belly"]))
	ok(int(u["pct"]) == 25, "开关 隔着的快一成五再加一成（%d）" % int(u["pct"]))
	ok(str(u["tags"]).contains("沿") and str(u["tags"]).contains("软"), "开关 带沿的给了软还带沿")
	var v := {}
	RunFoes._apply_sw(v, {"belly": 10})
	ok(int(v["belly"]) == 110, "开关 原来没有的从一百加起")


## 路口：第一局头三天不会三个全是摊子；同一步没有两个一样的小板、两个一样的「托你捎一样」。
func m_map_variety() -> void:
	var all_shop := 0
	var dup := 0
	for seed in 80:
		for runs in [0, 3]:
			var s := RunFlow.new_run(900 + seed, "plain", 0, {"runs": runs})
			for day in [1, 2, 3]:
				for step in [1, 2, 3]:
					var st: Dictionary = s.duplicate(true)
					st["day"] = day
					st["step"] = step
					st["day_wild"] = step > 1
					var opts := RunMap.roll_options(st)
					var kinds: Array = opts.map(func(o): return str(o["kind"]))
					if runs == 0 and kinds.count(RunMap.KIND_SHOP) == 3:
						all_shop += 1
					var keys: Array = opts.filter(func(o): return str(o["kind"]) != RunMap.KIND_SHOP).map(func(o): return "%s|%s|%s" % [o["kind"], o["name"], o["who"]])
					for k in keys:
						if keys.count(k) > 1:
							dup += 1
	ok(all_shop == 0, "路口 第一局头三天没有三个全是摊子（%d 次）" % all_shop)
	ok(dup == 0, "路口 同一步没有两个一样的小板或托付（%d 次）" % dup)


## 路口不重摆（day5 包截图：第一局第一天三步都摆着「凑数」）：同一天摆过没选的「事」后面几步不再摆，
## 只开到今天的主线例外：第一步、最后一步各摆一次（统筹 12-27）；
## 第一局头三天，场面种类够就不跨天重摆（开好几天的主线例外：没选隔天再来）。这里每步都不选「事」，看下一步摆什么。
func m_map_no_repeat() -> void:
	var same_day := 0
	var cross_day := 0
	var filler := 0
	var no_tag := 0
	for seed in 60:
		var s := RunFlow.new_run(700 + seed, "plain", 0, {"runs": 0})
		var by_day := {}
		for day in [1, 2, 3]:
			s["day"] = day
			s["day_shown"] = []
			s["day_wild"] = false
			var today: Array = []
			for step in [1, 2, 3]:
				s["step"] = step
				var fresh: int = RunScenesData.eligible(s).filter(func(x): return not (s.get("run_shown", []) as Array).has(str(x["id"]))).size()
				for o in RunMap.roll_options(s):
					var pay: Dictionary = o["pay"]
					var key := str(pay["scene"]) if pay.has("scene") else ("offer_%d" % int(pay["offer"]) if pay.has("offer") else "")
					if key == "":
						continue
					var again_ok: bool = step == 3 and str(o.get("last", "")) == RunMap.LAST_CHANCE
					if today.has(key) and not again_ok:
						same_day += 1
					if step == 2 and key == "day1_filler":
						same_day += 1
					today.append(key)
					if key == "day1_filler":
						filler += 1
						if step == 3 and not again_ok:
							no_tag += 1
					if pay.has("scene"):
						# 开好几天的主线没选就隔天再来一次（封口坛那包东西开在第 2 到 4 天），不算重摆
						var main: bool = str(RunScenesData.by_id(key).get("kind", "")) == "mainline"
						for d in by_day:
							if not main and int(d) != day and (by_day[d] as Array).has(key) and fresh > 0:
								cross_day += 1
			by_day[day] = today
	ok(same_day == 0, "路口 同一天摆过没选的「事」不再摆（%d 次）" % same_day)
	ok(cross_day == 0, "路口 第一局头三天场面够就不跨天重摆（%d 次）" % cross_day)
	# 牌上那句要真的送到界面（day7 漏传，标签在真局里从没出过）
	var s8 := RunFlow.new_run(700, "plain", 0, {"runs": 0})
	s8["phase"] = "map"
	s8["now"] = {"options": [{"i": 0, "kind": RunMap.KIND_EVENT, "place": "当中", "who": "", "name": "试", "line": "试。", "reward": "", "pay": {}, "last": RunMap.LAST_CHANCE}]}
	ok(str(RunView._map(s8)["options"][0].get("last", "")) == RunMap.LAST_CHANCE, "路口 「今天过了就没了」传到界面")
	ok(filler == 120 and no_tag == 0, "路口 第一天的「凑数」第一步、最后一步各摆一次，最后那次写「今天过了就没了」（60 局共 %d 次，没写 %d 次）" % [filler, no_tag])


## 结局开头按真实原因（第六轮试玩一 1）：输满三晚照原文；第八晚没拿下、还没输满的，头一句换成第八晚那句。
func e_ending_cause() -> void:
	var s := RunFlow.new_run(77, "plain", 0, {"runs": 1})
	s["day"] = 8
	s["high"] = 1
	var last := str(RunEnd.ending_data("先住下", s)["stage"])
	ok(not last.contains("three nights") and last.begins_with("You weren't heavy enough"), "结局 第八晚没拿下不写输满三晚（%s）" % last.left(24))
	s["high"] = 3
	var full := str(RunEnd.ending_data("先住下", s)["stage"])
	ok(full.begins_with("You lost three nights"), "结局 输满三晚照原文（%s）" % full.left(24))
	ok(bool(RunView.top(s).get("last_night", false)), "顶栏 第八天标最后一晚")
	s["day"] = 7
	ok(not bool(RunView.top(s).get("last_night", false)), "顶栏 第七天还不是最后一晚")


## 第八晚输在钉子上：说还剩几根、要重多少、最多重过多少（第八轮试玩：总重比对方大却判输，不知道差多少）。
## 用第一晚的两副架子真打一场带钉子的：弱对弱崩不光，三档门槛各打一次，数和引擎自己记的对得上。
func l_nail_tip() -> void:
	var bad: Array = []
	var seen := 0
	for line in [60, 200, 1150]:
		for flip in [false, true]:
			var s := RunFlow.new_run(3300, "plain", 0, {"runs": 2})
			var me := RunFoes.my_side(s)
			var foe := RunFoes.foe_side(s, s["tonight"])
			var opts := {"line": line, "nails": 4, "log": true}
			var res := RunBattle.run(foe if flip else me, me if flip else foe, opts)
			var tip := RunLossTip.nails(opts, res)
			if str(res["reason"]) != "钉子没崩完":
				if tip != "":
					bad.append("不是输在钉子上也写了：%s" % tip)
				continue
			seen += 1
			var popped: int = res["log"].filter(func(e): return str(e["k"]) == "崩").size()
			var need := ceili(line * (popped + 1) / 4.0)
			if not tip.begins_with("%s left. Be %d heavier to pop the next one.\n" % [Plural.of(4 - popped, "nail"), need]):
				bad.append("数不对：%s" % tip)
			var m := RegEx.create_from_string("best lead was (\\d+)").search(tip)
			if m != null and int(m.get_string(1)) >= need:
				bad.append("最多重过的已经够崩了：%s" % tip)
	ok(seen >= 2 and bad.is_empty(), "第八晚输在钉子上说清差多少（%d 场）%s" % [seen, str(bad.slice(0, 3))])


## 输了失败框多一句「可以试试：……」（第七轮试玩）：输了才有、第八晚输了没有、赢了没有；
## 挪到外侧那条照做再打同一场，我方确实更重。
func l_loss_tip() -> void:
	var lost := 0
	var nailed := 0
	var bad: Array = []
	for seed in 8:
		var s := RunFlow.new_run(3100 + seed, "plain", 0, {"runs": 1})
		var rng := RandomNumberGenerator.new()
		rng.seed = 3100 + seed
		for step in 700:
			var v := RunFlow.view(s)
			if str(v["phase"]) == "end":
				break
			if str(s["phase"]) == "battle":
				var now: Dictionary = s["now"]
				var sum: Dictionary = now["sum"]
				var tip := str(sum.get("tip", ""))
				var last := str(now["kind"]) == "night" and int(s["day"]) >= 8
				if int(sum["winner"]) == 1 and not last:
					lost += 1
					if not tip.begins_with("Try this: "):
						bad.append("输了没给：%s" % tip)
				elif last and str(sum.get("reason", "")) == "钉子没崩完" and int(sum["winner"]) == 1:
					nailed += 1
					if not "left. Be " in tip or not "to pop the next one" in tip:
						bad.append("第八晚输在钉子上没说差多少：%s" % tip)
				elif tip != "":
					bad.append("不该给：第 %d 天 %s 胜负 %d" % [int(s["day"]), now["kind"], int(sum["winner"])])
				if tip.contains("{") or tip.contains("%"):
					bad.append("露出原始数据：%s" % tip)
				if tip != "" and lost <= 6 and not last:
					var res := RunBattle.run(now["me"], now["foe"], now["opts"])
					var p := RunLossTip.plan(s, now["me"], now["foe"], now["opts"], res)
					if str(p.get("kind", "")) == "move":
						var t: Dictionary = s.duplicate(true)
						RunShelf.move(t, int(p["uid"]), int(p["cell"]))
						var again := RunBattle.run(RunFoes.my_side(t), now["foe"], now["opts"])
						if int(again["pressure"][0]) <= int(res["pressure"][0]):
							bad.append("照做没更重：%s" % p["text"])
			var r := RunFlow.act(s, BotBrain.decide("random", v, rng))
			if not r["ok"]:
				r = RunFlow.act(s, BotBrain.fallback(v))
			s = r["state"]
	ok(lost > 0 and bad.is_empty(), "可以试试 输了给、该不给的不给、挪外侧照做更重（输 %d 场）%s" % [lost, str(bad.slice(0, 3))])


## 换对手是换人：没拆第六晚没有自己的阵容，就用他最近一天的那套，不是别人的阵容改个名字。
func f_override_own_lineup() -> void:
	var s := RunFlow.new_run(141, "plain", 0, {"runs": 2})
	s["day"] = 6
	RunFoes.override(s, "who:没拆")
	var sets: Array = []
	for d in [5, 4, 3, 2, 1]:
		for x in RunData.cached_json("res://data/foes/d%d.json" % d, []):
			if str(x["who"]) == "没拆":
				sets.append(RunFoes.lay(RunFoes.rank_items(s, x)))  # 还没赢过的那一段第 3–5 晚的阵容是放软的
		if not sets.is_empty():
			break
	ok(str(s["tonight"]["name"]) == "没拆" and sets.has(s["tonight"]["items"]), "换对手 第六晚的没拆用的是他自己的阵容")
	var s2 := RunFlow.new_run(142, "plain", 0, {"runs": 2})
	s2["day"] = 2
	RunFoes.override(s2, "who:先押着")
	var own: Array = RunData.cached_json("res://data/foes/d2.json", []).filter(func(x): return str(x["who"]) == "先押着").map(func(x): return RunFoes.lay(x["items"]))
	ok(own.has(s2["tonight"]["items"]), "换对手 当天有自己阵容的用当天的")


## 垫子的数跨局往下接：上一局最后报到几，下一局第一天就是几加一。
func d_dianzi_across_runs() -> void:
	var s := RunFlow.new_run(151, "plain", 0, {"runs": 1})
	s["day"] = 5
	s["meta_delta"]["dianzi_last"] = RunEvents.dianzi_count(s)
	var last := RunEvents.dianzi_count(s)
	var m := RunSave.merge_meta(RunSave.new_meta(), end_with(s, "先住下"))
	ok(int(m.get("dianzi_last", -1)) == last, "垫子的数 并进跨局存档")
	var s2 := RunFlow.new_run(152, "plain", 0, m)
	s2["day"] = 1
	ok(RunEvents.dianzi_count(s2) == last + 1, "垫子的数 下一局第一天接着数（%d → %d）" % [last, RunEvents.dianzi_count(s2)])


func d_dianzi_gap() -> void:
	var s := RunFlow.new_run(153, "plain", 0, {"runs": 2, "dianzi_last": 2020})
	s["day"] = 1
	var f := int(s["hist"]["fengkou_n"])
	ok(str(RunWords.fill_value(s, "dianzi_gap")) == RunEvents.count_words(absi(f - 2021)), "垫子的数 差几按真差（封口 %d，垫子 2021）" % f)


## 倒倒的服务价签和真付走同一个算价：煎蛋、昨晚输了，便宜一块。
func dao_service_real_price() -> void:
	var s := RunFlow.new_run(161, "plain", 0, {"runs": 4, "unlocked": ["plain"]})
	s["day"] = 4
	s["unlocked"] = ["plain"]
	RunShelf.place_new(s, RunShelf.new_item(s, "biegguo", 0))
	s["history"] = [{"day": 3, "winner": 1, "foe": "a", "lineup": []}]
	s["phase"] = "shop"
	s["now"]["keeper"] = "倒倒"
	var sv: Variant = RunDao.service_view(s)
	ok(sv is Dictionary and not sv.is_empty(), "倒倒 有服务")
	if not sv is Dictionary:
		return
	for k in sv:
		var q := RunView.quote(s, "service", RunDao.service_price(k))
		ok(int(sv[k]["price"]) == int(q["price"]), "倒倒 %s 的价签和真付一样" % k)
	var k0: String = sv.keys()[0]
	ok(int(sv[k0]["price"]) < int(sv[k0]["list_price"]), "倒倒 煎蛋昨晚输了便宜（%d < %d）" % [int(sv[k0]["price"]), int(sv[k0]["list_price"])])


## 扣不起归了先押着的那件：它来当对手时挂在它架子最外头压你；出双倍赎回来的就是那一件原样。
func k_kept_by() -> void:
	var s := RunFlow.new_run(171, "plain", 0, {"runs": 3})
	s["day"] = 4
	var h := RunShelf.new_item(s, "dadutan", 2)
	s["kept_by"] = [{"to": "先押着", "item": h}]
	s["flags"]["先押着.收了你的"] = true
	RunFoes.override(s, "who:先押着")
	var items: Array = s["tonight"]["items"]
	ok(str(s["tonight"]["name"]) == "先押着" and str(items[-1]["id"]) == "dadutan" and int(items[-1]["tier"]) == 2, "扣下的 先押着把你那件挂在最外头")
	var cells := int(RunData.rules()["cells_by_day"][3])
	var end := int(items[-1]["cell"]) + int(RunData.item("dadutan")["cells"]) - 1
	ok(end <= cells, "扣下的 挂上去也摆得下（%d ≤ %d）" % [end, cells])
	var fs := RunFoes.foe_side(s, s["tonight"])
	ok(not fs.has("error"), "扣下的 对面那边拼得成")
	var n0: int = s["shelf"].size() + s["bag"].size()
	RunGain.gain(s, {"from": "先押着", "tier": "today"})
	var back: Array = (s["shelf"] + s["bag"]).filter(func(x): return int(x["uid"]) == int(h["uid"]))
	ok(back.size() == 1 and int(back[0]["tier"]) == 2 and s["kept_by"].is_empty(), "扣下的 赎回来的就是那一件原样")


## top.news 的 kind：清早的话是 later；这次动作当场的是 now；now 的下一次 act 就丢，later 的留到 news_read。
func n_news_kind() -> void:
	var s := RunFlow.new_run(181, "plain", 0, {"runs": 2})
	RunGain.gain(s, {"id": "menkan", "tier": 0, "tonight_only": true})
	ok(s["notes"].any(func(n): return str(n).contains("for tonight only")), "news 借来的那条写着只借今晚")
	s["notes"] = []
	s["says"] = []
	RunFlow._morning(s)
	RunFlow._keep_news(s)
	var later: Array = s["news"].filter(func(n): return str(n["text"]).contains("went back"))
	ok(not later.is_empty() and str(later[0]["kind"]) == "later", "news 借的还回去是 later")
	s["notes"] = ["得了一件门槛·薄"]
	s["says"] = []
	RunFlow._keep_news(s)
	var nows: Array = s["news"].filter(func(n): return str(n["kind"]) == "now")
	ok(nows.size() == 1 and str(nows[0]["text"]) == "得了一件门槛·薄", "news 这次动作当场得的是 now")
	var st: Dictionary = s
	var keep: Dictionary = st["shelf"][0]
	var r2 := RunFlow.act(st, {"do": "move", "uid": int(keep["uid"]), "cell": int(keep["cell"])})
	var st2: Dictionary = r2["state"]
	ok(st2["news"].all(func(n): return str(n["kind"]) != "now" or not nows.has(n)), "news 再动一下架子，now 的没了")
	ok(st2["news"].any(func(n): return str(n["text"]).contains("went back")), "news later 的还在")
	var r3 := RunFlow.act(st2, {"do": "news_read"})
	ok(r3["state"]["news"].is_empty(), "news 看完才清 later")


## 卖东西出一句 now：「卖了滚蛋，得 2 块」；肚里有东西的接着「肚里的顶针还你」。
func n_sell_news() -> void:
	var s := RunFlow.new_run(191, "plain", 0, {"runs": 2})
	var host := RunShelf.new_item(s, "hulupiao", 0)
	RunShelf.place_new(s, host)
	host["inner"] = {"uid": 0, "id": "gundan", "tier": 0}
	var got := RunEconomy.sell_value(host)
	var r := RunFlow.act(s, {"do": "sell", "uid": int(host["uid"])})
	ok(r["ok"], "卖 卖得掉")
	if not r["ok"]:
		return
	var texts: Array = r["state"]["news"].filter(func(n): return str(n["kind"]) == "now").map(func(n): return str(n["text"]))
	var hn := str(RunData.item("hulupiao")["name"])
	var gn := str(RunData.item("gundan")["name"])
	ok(texts.has("Sold %s for %s" % [hn, Plural.of(got, "coin")]), "卖 出一句卖了几块 %s" % str(texts))
	ok(texts.has("You get back %s from inside" % gn), "卖 肚里那件还你")


## 画面数据里的 top.news 也带 kind：卖一件（now）加一条清早的话（later），view 里两种都在、kind 对得上。
func n_view_news_kind() -> void:
	var s := RunFlow.new_run(192, "plain", 0, {"runs": 2})
	s["news"] = [{"who": "", "text": "门槛还回去了", "kind": "later"}]
	var h := RunShelf.new_item(s, "dadutan", 0)
	RunShelf.place_new(s, h)
	var r := RunFlow.act(s, {"do": "sell", "uid": int(h["uid"])})
	ok(r["ok"], "画面 news 卖得掉")
	if not r["ok"]:
		return
	var news: Array = RunFlow.view(r["state"])["top"]["news"]
	ok(not news.is_empty() and news.all(func(n): return ["now", "later"].has(str(n.get("kind", "")))), "画面 top.news 每条带 kind %s" % str(news))
	ok(news.any(func(n): return str(n["kind"]) == "now" and str(n["text"]).begins_with("Sold")), "画面 卖了那条是 now")
	ok(news.any(func(n): return str(n["kind"]) == "later" and str(n["text"]) == "门槛还回去了"), "画面 清早那条是 later")
