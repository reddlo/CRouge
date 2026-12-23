extends RefCounted
## 跨局才有的话：只有你记得上一局，同伴、疤脸、老板娘、阿满都不记得。
## 这些场面都是你凭记忆先做了点什么（多看一眼、多问一句、先开口），对方才说出以前听不到的话。
## 你不说破同伴的事，所以他们不起疑；要当面提他们的旧事，仍走「问点事」里的提起（会起疑）。
## 条件只看本机记忆：走完几局（runs）、上一局怎么收场（last）、见过哪些结尾（endings）、听来过哪些事（facts）。
## 没有记忆的第一局一句也不会出现；也不提这一局谁背哪段（条件里没有分法，所以说不出）；
## 写的时候也避开了像线索的举动（守夜、坐到来路、提账、提过河），免得混进推断。

const T := preload("res://scripts/tp/tp_text.gd")

## [场面, 键, 条件, 在场的人]
const LIST := [
	["pro", "echo.pro.retreat", "last:retreat", ""],
	["pro", "echo.pro.held", "last:held", ""],
	["pro", "echo.pro.dead", "last:dead", ""],
	["pro", "echo.pro.stop", "last:stop_return", ""],
	["pro", "echo.pro.leave", "last:stop_leave", ""],
	["pro", "echo.pro.stay", "last:stop_stay", ""],
	["pro", "echo.pro.ask", "runs:3", ""],
	["pro", "echo.pro.hand", "runs:6", ""],
	["inn", "echo.inn.sign", "runs:1", ""],
	["inn", "echo.inn.sign2", "runs:2", ""],
	["inn", "echo.inn.lost", "runs:3", ""],
	["inn", "echo.inn.porter", "runs:4", "vani"],
	["inn", "echo.inn.wall", "end:stop", ""],
	["inn", "echo.inn.mark", "runs:6", ""],
	["inn", "echo.inn.flat", "runs:7", ""],
	["road", "echo.road.sleeve", "runs:2", "kid"],
	["road", "echo.road.weight", "fact:K3", "kid"],
	["road", "echo.road.stones", "runs:5", "monk"],
	["road", "echo.road.walked", "runs:3", "vani"],
	["road", "echo.road.north", "runs:6", "kid"],
	["ditch", "echo.ditch.eyes", "runs:1", ""],
	["ditch", "echo.ditch.knife", "runs:3", "kid"],
	["ditch", "echo.ditch.dead", "end:dead", ""],
	["n1", "echo.n1.bread", "runs:2", "kid"],
	["n1", "echo.n1.box", "fact:E2", "monk"],
	["n1", "echo.n1.road", "fact:K1", "kid"],
	["n1", "echo.n1.jisan", "fact:V3", "vani"],
	["n1", "echo.n1.ash", "runs:6", "kid"],
	["slope", "echo.slope.stones", "runs:2", "monk"],
	["slope", "echo.slope.child", "runs:4", ""],
	["slope", "echo.slope.name", "runs:7", ""],
	["n2", "echo.n2.watch", "runs:3", "monk"],
	["n2", "echo.n2.purse", "runs:5", "vani"],
	["n2", "echo.n2.count", "runs:7", ""],
	["m2", "echo.m2.jisan", "runs:2", "vani"],
	["m2", "echo.m2.abbey", "runs:4", "monk"],
	["m2", "echo.m2.few", "runs:3", ""],
	["ferry", "echo.ferry.count", "runs:1", ""],
	["ferry", "echo.ferry.stop", "end:stop", ""],
	["ferry", "echo.ferry.weight", "fact:K3", "kid"],
	["ferry", "echo.ferry.leave", "end:stop_leave", ""],
	["ferry", "echo.ferry.held", "end:held", ""],
	["end", "echo.end.walked", "ends:2", ""],
	["end", "echo.end.brother", "runs:5", ""],
	["end", "echo.end.many", "ends:4", ""],
	["end", "echo.end.weight", "runs:6", ""],
	["pro", "echo.pro.lamp", "runs:8", ""],
	["inn", "echo.inn.knock", "runs:9", ""],
	["road", "echo.road.vani", "runs:8", "vani"],
	["road", "echo.road.monk", "runs:9", "monk"],
	["ditch", "echo.ditch.stick", "runs:7", ""],
	["n1", "echo.n1.vani", "runs:8", "vani"],
	["n1", "echo.n1.monk", "runs:9", "monk"],
	["slope", "echo.slope.vani", "runs:8", "vani"],
	["n2", "echo.n2.kid", "runs:8", "kid"],
	["m2", "echo.m2.monk", "runs:9", "monk"],
	["ferry", "echo.ferry.tian", "runs:7", ""],
	["end", "echo.end.vani", "runs:8", "vani"],
]


static func ok(g, cond: String) -> bool:
	var mem: Dictionary = g.st["memory"]
	var p := cond.split(":")
	match p[0]:
		"runs":
			return int(mem.get("runs", 0)) >= int(p[1])
		"last":
			return str(mem.get("last", "")).begins_with(p[1])
		"end":
			for e in mem.get("endings", []):
				if str(e).begins_with(p[1]):
					return true
			return false
		"ends":
			return mem.get("endings", []).size() >= int(p[1])
		"fact":
			return p[1] in mem.get("facts", []) and not g.knows(p[1])
	return false


## 在这个场面印一句该出现的跨局对白（一局一个场面最多一句）。
static func at(g, place: String) -> void:
	for e in LIST:
		# 每句跨局对白只在头一回碰上时印；以后同样的条件也不再重复。
		if e[0] != place or e[1] in g.st["echoed"] or e[1] in g.st["memory"].get("read", []) or not T.has(e[1]):
			continue
		if str(e[3]) != "" and not g.present(str(e[3])):
			continue
		if not ok(g, str(e[2])):
			continue
		g.st["echoed"].append(e[1])
		g.say(e[1])
		# 一个场面一局只出一句，其余留到以后的局。
		return
