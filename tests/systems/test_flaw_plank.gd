extends RefCounted

const H := preload("res://tests/systems/h.gd")
const S := preload("res://src/systems/ops.gd")
const A := preload("res://src/systems/assemble.gd")

const FLAWED := {"id": "shixinbian", "name": "试心鞭", "cells": 1, "secs": 5, "tags": "方", "fam": "滚", "main": "落块",
	"text": "接满：落方（每场一次）", "tune": 100, "flaw": 1,
	"abil": [{"on": "full", "max": 1, "do": [{"a": "fall", "shape": "方", "share": 220}]}], "swap": ["mouth", "bottom"]}
const HIGH := {"id": "qiaoqiao", "name": "翘翘", "cells": 1, "secs": 5, "tags": "方", "fam": "晃", "main": "落块",
	"text": "接满：高着才落方", "tune": 100, "flaw": 5,
	"abil": [{"on": "full", "if": "high", "do": [{"a": "fall", "shape": "方", "share": 170}]}], "swap": ["mouth", "bottom"]}


func test_strip_flaw(t) -> void:
	var d := H.with_items([FLAWED])
	var r := S.strip_flaw(H.hand(1, "shixinbian"), "浅浅", {}, d)
	t.passed(r, "卸给浅浅")
	t.eq(r["people"]["浅浅"]["flaw"], 1, "浅浅身上带着 1 号")
	var ab: Dictionary = A.item(r["item"], {}, d)["def"]["abil"][0]
	t.ok(not ab.has("max"), "次数限制没了")
	t.eq(ab["do"][0]["share"], 100, "数字退回：220 ÷ 2.2")


func test_strip_refusals(t) -> void:
	var d := H.with_items([FLAWED])
	t.refused(S.strip_flaw(H.hand(1, "shixinbian"), "垫子", {}, d), "If I tilt", "垫子不收")
	t.refused(S.strip_flaw(H.hand(1, "shixinbian"), "浅浅", {"浅浅": {"flaw": 4}}, d), "already has a flaw", "一人一条")
	t.refused(S.strip_flaw(H.hand(1, "gundan"), "浅浅", {}, d), "no flaw to fix", "没毛病的")


func test_flaw_blocks_swap(t) -> void:
	var d := H.with_items([HIGH])
	t.refused(S.swap_part(H.hand(1, "qiaoqiao"), "mouth", {"part": "k01"}, d), "flaw", "带毛病的口换不掉")
	t.refused(S.swap_from(H.hand(2, "gundan"), "mouth", H.hand(1, "qiaoqiao"), d), "flaw", "带毛病的口拆不走")
	t.passed(S.swap_part(H.hand(1, "qiaoqiao"), "bottom", {"part": "d02"}, d), "毛病不在底上，底照换")
	var clean: Dictionary = S.strip_flaw(H.hand(1, "qiaoqiao"), "撑着", {}, d)["item"]
	var r := S.swap_from(H.hand(2, "gundan"), "mouth", clean, d)
	t.passed(r, "卸了毛病，口就拆得走")


func test_lay_plank(t) -> void:
	var r := S.lay_plank([], "shuanban", 2)
	t.passed(r, "铺上闩")
	var r2 := S.lay_plank(r["planks"], "fanban", 2)
	t.eq(r2["planks"].size(), 2, "一段能铺两块")
	t.refused(S.lay_plank(r2["planks"], "dingban", 2), "Pick one to swap out", "一段满了要换")
	var r3 := S.lay_plank(r2["planks"], "dingban", 2, {}, "shuanban")
	t.eq(r3["removed"], "shuanban", "换下来的退回")
	t.passed(S.lay_plank(r3["planks"], "shuanban", 3), "换下来的挪去别段")
	t.refused(S.lay_plank(r["planks"], "shuanban", 3), "already laid", "同一块不铺两次")
	t.refused(S.lay_plank([], "pingban", 1), "only fits in the middle", "平板只铺中段")
	t.passed(S.lay_plank([], "pingban", 2), "带 segs 的板材铺得上（JSON 小数比整数）")
	t.refused(S.lay_plank([], "shuanban", 4), "inner", "没有第四段")
	t.refused(S.lay_plank([], "jinban", 3), "only fits in", "往外推自家的板不许铺梢段")


func test_unlock(t) -> void:
	t.ok(not S.unlocked("swap", 3, true), "第一局第三天还不能换件")
	t.ok(S.unlocked("swap", 4, true), "第四天能")
	t.ok(S.unlocked("swap", 1, false), "以后各局全开")
