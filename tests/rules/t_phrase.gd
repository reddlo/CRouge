## 卡片句子：物品表每件每档都要拼得出来，至多三行，每行不超过 22 个字，不留没换掉的占位符。
extends RefCounted

const CatalogT := preload("res://src/rules/catalog.gd")
const PhraseT := preload("res://src/rules/phrase.gd")


static func run() -> bool:
	var cat: RefCounted = CatalogT.default_catalog()
	var bad: Array = []
	var count := 0
	for id in cat.items:
		for tier in 4:
			var lines: Array = PhraseT.item_lines(id, tier)
			count += 1
			if lines.is_empty() and not cat.items[id]["abil"].is_empty():
				bad.append("%s 档%d：一行都没有" % [id, tier])
			if lines.size() > PhraseT.MAX_LINES:
				bad.append("%s 档%d：%d 行" % [id, tier, lines.size()])
			for l in lines:
				var text := "%s|%s|%s|%s" % [l["on"], l["do"], l["to"], l["limit"]]
				if PhraseT.line_len(l) > PhraseT.MAX_CHARS:
					bad.append("%s 档%d：%d 字 %s" % [id, tier, PhraseT.line_len(l), text])
				if text.contains("{") or text.contains("}"):
					bad.append("%s 档%d：占位符没换 %s" % [id, tier, text])
	var def := {"id": "x", "name": "拼的", "cells": 1, "secs": 5, "tags": "方",
		"abil": [{"on": "full", "do": [{"a": "fall", "shape": "圆", "share": 100}]}]}
	var dl: Array = PhraseT.def_lines(def, 1)
	if dl.size() != 1 or not str(dl[0]["do"]).begins_with("落圆"):
		bad.append("现拼的 def 拼不出句子：%s" % [dl])
	for line in bad.slice(0, 8):
		print("    " + line)
	print("  %d 件次，问题 %d 处" % [count, bad.size()])
	return bad.is_empty()
