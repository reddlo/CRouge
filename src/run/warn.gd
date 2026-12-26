class_name RunWarn
## 傍晚前的两三句提醒：只说事实，不给胜率（07 第 7 节）。


static func hints(s: Dictionary, foe: Dictionary) -> Array:
	var out: Array = []
	var items: Array = foe.get("items", [])
	if items.is_empty():
		return out
	var first := 99
	var rounds := 0
	var soft := 0
	for u in items:
		var it := RunData.item(str(u["id"]))
		if str(it.get("rain", "")) != "none":
			first = mini(first, int(it["secs"]))
		var tags := str(it.get("tags", ""))
		if tags.contains("圆"):
			rounds += 1
		if tags.contains("软"):
			soft += 1
	if first < 99:
		out.append("他第 %d 秒左右头一次响" % first)
	if rounds >= 2:
		out.append("他有%s件会滚的" % RunEvents.count_words(rounds))
	elif soft >= 2:
		out.append("他有%s件会粘的" % RunEvents.count_words(soft))
	var outer := RunShelf.outermost(s)
	if rounds >= 2 and not outer.is_empty() and not str(RunData.item(str(outer["id"])).get("tags", "")).contains("沿"):
		out.append("你最外面没有沿")
	if int(s["day"]) == int(RunEconomy.e("days")):
		out.append("板上钉着 %d 根钉：先崩钉子，再压板" % RunFoes.opts(s, true)["nails"])
		return out.slice(out.size() - 3 if out.size() > 3 else 0)
	return out.slice(0, 3)
