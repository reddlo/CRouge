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
		out.append("It first triggers at about %ds" % first)
	if rounds >= 2:
		out.append("%s of its items drop balls" % RunWords.qty(rounds))
	elif soft >= 2:
		out.append("%s of its items drop mud" % RunWords.qty(soft))
	var outer := RunShelf.outermost(s)
	if rounds >= 2 and not outer.is_empty() and not str(RunData.item(str(outer["id"])).get("tags", "")).contains("沿"):
		out.append("Your outermost item has no wall")
	if int(s["day"]) == int(RunEconomy.e("days")):
		out.append("%s. Pop them all before the board moves." % Plural.of(int(RunFoes.opts(s, true)["nails"]), "nail"))
		return out.slice(out.size() - 3 if out.size() > 3 else 0)
	return out.slice(0, 3)
