class_name RunDay
## 接功能系统的白天效果（src/systems/day.gd，03 第 13 节时刻表）。
## Day 的函数是纯的、返回新状态；这里把新状态抄回骨架手里的副本，要说的话进 notes。


static func adopt(s: Dictionary, ns: Dictionary) -> void:
	for k in s.keys():
		if not ns.has(k):
			s.erase(k)
	for k in ns:
		s[k] = ns[k]


## 付钱：买货 buy、重看 reroll、倒倒的服务 service、买零件 part。钱和 spent 都由 Day 记，骨架不再扣。
## 成功返回空串，并把真付了多少放在 s["last_paid"]。
static func pay(s: Dictionary, what: String, base: int) -> String:
	var r := Day.pay(s, what, base)
	if not bool(r["ok"]):
		return str(r["error"])
	var notes: Array = s["notes"]
	adopt(s, r["state"])
	s["notes"] = notes + r["lines"]
	s["spent_total"] = int(s.get("spent_total", 0)) + int(r["price"])
	s["last_paid"] = int(r["price"])
	return ""


static func on(s: Dictionary, ev: Dictionary) -> void:
	var r := Day.on(s, ev)
	var notes: Array = s["notes"]
	adopt(s, r["state"])
	s["notes"] = notes + r["lines"]


static func spendable(s: Dictionary) -> int:
	return Day.spendable(s)
