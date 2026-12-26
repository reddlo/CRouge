class_name AfterTurns
extends RefCounted
## 引擎选出转折。画面只把同一拍、同一来源的转折对准演出表，点击时从动作开头重放。
const Replay := preload("res://src/view/battle/battle_replay.gd")
const Cut := preload("res://src/view/common/cut_theme.gd")
const Read := preload("res://src/rules/log_read.gd")

static func choose(game: Replay, provided: Array) -> Array[Dictionary]:
	var resolved := _resolve(game,provided)
	if not resolved.is_empty():
		return resolved
	# 旧战报里 who 是中文名，不能凭同名物品猜格号。整组从原始日志恢复。
	return _resolve(game,Read.turning_points(game.score.events,3,game.options.get("catalog")))

static func _resolve(game: Replay, picked: Array) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for p: Variant in picked:
		if result.size() == 3:
			break
		if not p is Dictionary or not p.has_all(["t","who","from","to","k"]):
			return []
		var i := _locate(game,p)
		if i < 0:
			return []
		var word := _describe(game,game.score.events[i])
		result.append({"i":i,"t":int(p.t),"before":int(p.from),"d":int(p.to),"word":word})
	return result

static func _locate(game: Replay, p: Dictionary) -> int:
	var ref := str(p.get("ref",p.who))
	var how := str(p.get("how",""))
	for e: Dictionary in game.score.events:
		if int(e.t) != int(p.t) or e.s != ref or e.k != p.k or not e.has("d"):
			continue
		if how and e.get("x",{}).get("how","") != how:
			continue
		if int(e.d)-game.diff_changes[int(e.i)] == int(p.from):
			var best := _strongest(game,e,int(p.to))
			if best >= 0:
				return best
	return -1

# LogRead 按同拍、同来源、同起因的连续压差记录分组。开头可能只粘住一块，
# 点转折应该跳到真正改变压力的那一滚，显示的仍是整组前后的差。
static func _strongest(game: Replay, first: Dictionary, target: int) -> int:
	var best := int(first.i)
	var last := int(first.d)
	for i: int in range(best+1,game.score.events.size()):
		var e: Dictionary = game.score.events[i]
		if not e.has("d"):
			continue
		if e.t != first.t or e.s != first.s or e.c != first.c:
			break
		last = int(e.d)
		if absi(game.diff_changes[i]) > absi(game.diff_changes[best]):
			best = i
	return best if last == target else -1

static func _actor(game: Replay, ref: String) -> String:
	if ref in game.names:
		var prefix := "板材" if ref in game.planks else ""
		return "%s·%s%s" % [Cut.who(game.actor_side(ref)),prefix,game.label(ref)]
	return ""

static func _describe(game: Replay,e: Dictionary) -> String:
	var src := _actor(game,str(e.s))
	var side := Cut.who(int(e.o.left(1)))
	var how := str(e.get("x",{}).get("how",""))
	match e.k:
		"落":
			if e.s == "钱":
				return side+"没花的钱压板"
			if not src:
				src = side
			return src+("顶气" if e.o[4]=="气" else "落"+e.o[4])
		"减":
			if how == "滚":
				return side+"的圆块滚落"
			if how == "吞":
				return src+"吞了"+e.o[4]+"块"
			if how in ["漏","戳"]:
				return side+"的气被戳破" if how == "戳" else side+"板底的气漏了"
			return (src if src else side)+"把"+e.o[4]+"块"+("劈" if how=="裂" else how)+"落"
		"移":
			if how == "滚":
				return side+"的圆块滚到"+["","近段","中段","梢段"][int(e.x.to[2])]
			return (src if src else side)+("劈" if how=="裂" else how)+e.o[4]+"块"
		"粘": return (src if src else side)+"粘住了"+e.o[4]+"块"
		"挡": return (src if src else side)+"挡住了"+e.o[4]+"块"
		"钉": return (src if src else side)+"钉住了"+e.o[4]+"块"
		"变": return (src if src else side)+"把"+e.o[4]+"块变成了"+str(e.x.to)+"块"
		"臂":
			if not int(e.n):
				return side+"的垫木撤下"
			var target := src+"让"+side if src else side
			return target+("按再远一段算" if int(e.x.up) else "按近一段算")
		"断": return src+"断了"+side+"的水"
		"抢": return src+"抢水"
		"崩": return "最后一根钉子崩开" if not int(e.n) else "钉子崩开"
		"沾": return side+"的斗沾水"
		"离": return side+"洒掉%d格" % int(e.n) if e.n else side+"的斗离水"
		"声": return side+"舀满第%d格" % int(e.n)
		_: return src+str(e.k)
