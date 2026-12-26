class_name AfterTurns
extends RefCounted
## 引擎选出转折。画面只把同一拍、同一来源的转折对准演出表，点击时从动作开头重放。
const Replay := preload("res://src/view/battle/battle_replay.gd")
const Cut := preload("res://src/view/common/cut_theme.gd")
const Read := preload("res://src/rules/log_read.gd")

static func choose(game: Replay, provided: Array) -> Array[Dictionary]:
	var canonical := Read.turning_points(game.score.events,3,game.options.get("catalog"))
	var picked := _align(canonical,provided)
	var result: Array[Dictionary] = []
	for p: Dictionary in picked:
		# 从组首开始放，文案指向真正改变压力的动作。两行序号都由规则引擎提供。
		var word := _describe(game,game.score.events[int(p.main_i)])
		result.append({"i":int(p.i),"main_i":int(p.main_i),"t":int(p.t),"before":int(p.from),"d":int(p.to),"word":word})
	return result

# 骨架可能只挑一两条；旧战报里 who 是中文名，不能凭同名物品猜格号。
# 一条对不上就整组采用日志重建的转折，不能丢掉剩下的卡。
static func _align(canonical: Array, provided: Array) -> Array:
	if provided.is_empty():
		return canonical
	var matched: Array = []
	for p: Variant in provided.slice(0,3):
		if not p is Dictionary or not p.has_all(["t","who","from","to"]):
			return canonical
		var found := false
		for row: Dictionary in canonical:
			if row.who != p.get("ref",p.who) or row.t!=int(p.t) or row in matched:
				continue
			if row.from==int(p.from) and row.to==int(p.to):
				matched.append(row)
				found = true
				break
		if not found:
			return canonical
	return matched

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
