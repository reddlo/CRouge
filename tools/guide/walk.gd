extends "res://tools/capture/driver.gd"
## 引导走查：开真外壳（main.tscn），存档放 --data 给的临时目录，按计划点真按钮、截图、记下每一屏的提示。
## 由 tools/guide/walk.py 在独立桌面里启动（或 headless 跑，不截图）。
##
## 计划在 capture 驱动的动作之外多几样：
##   "args": {...}                 并进外壳的命令行参数（data、seed、fresh……）
##   {"zone": "热区名"}             点当前页这个热区的正中（走真输入）
##   {"zone_drag": ["从", "到"]}    从一个热区拖到另一个
##   {"idle": 帧数}                 等外壳算完、画面稳下来，再多等几帧（默认 20）
##   {"dump": "名字"}               把这一屏写成 <名字>.json：阶段、提示、热区
##   {"battle_end": true}           等战斗演到头（4 倍速）
##   {"beat": "拍名", "timeout": 秒} 等开场小课走到这一拍
## 每个动作做完都往 trail.jsonl 记一行：这一屏的阶段、提示编号和字、提示指的热区。

var trail: Array = []


func _load_scene() -> bool:
	if not super._load_scene():
		return false
	var extra: Variant = plan.get("args", {})
	if extra is Dictionary and "args" in scene:
		(scene.get("args") as Dictionary).merge(extra, true)
	return true


func page() -> Control:
	var stage: Variant = scene.get("stage")
	return stage.call("page") if stage != null else null


func _do(a: Dictionary) -> void:
	if a.has("zone"):
		var r: Variant = _zone_rect(str(a.zone))
		if r == null:
			_fail("这一屏没有热区 %s（%s）" % [a.zone, _zone_ids()])
		else:
			await _mouse((r as Rect2).get_center(), true)
			await _idle(int(a.get("after", 20)))
	elif a.has("zone_drag"):
		var from: Variant = _zone_rect(str(a.zone_drag[0]))
		var to: Variant = _zone_rect(str(a.zone_drag[1]))
		if from == null or to == null:
			_fail("拖不了 %s（%s）" % [a.zone_drag, _zone_ids()])
		else:
			await _drag((from as Rect2).get_center(), (to as Rect2).get_center())
			await _idle(int(a.get("after", 20)))
	elif a.has("idle"):
		await _idle(int(a.idle))
	elif a.has("dump"):
		_dump(str(a.dump))
	elif a.has("battle_end"):
		await _battle_end()
	elif a.has("beat"):
		await _beat(str(a.beat), float(a.get("timeout", 40)))
	else:
		await super._do(a)
		if a.has("click") or a.has("drag") or a.has("key"):
			await _idle(int(a.get("after", 20)))
	_note(a)


func _zone_rect(id: String) -> Variant:
	var p := page()
	if p == null or not p.has_method("zone"):
		return null
	var z: Dictionary = p.call("zone", id)
	if z.is_empty():
		return null
	var m: Vector2 = p.get("margin")
	return Rect2((z.rect as Rect2).position + m + p.global_position, (z.rect as Rect2).size)


func _zone_ids() -> String:
	var p := page()
	if p == null or not "zones" in p:
		return "这一页没有热区表"
	return " ".join((p.get("zones") as Array).map(func(z: Dictionary) -> String: return str(z.id)))


func _idle(frames: int) -> void:
	var guard := 0
	while scene.has_method("busy") and scene.call("busy") and guard < 1200:
		await process_frame
		guard += 1
	for i: int in frames:
		await process_frame


func _battle_end() -> void:
	var p := page()
	if p == null or not p.has_method("set_speed"):
		_fail("现在不在战斗画面")
		return
	p.call("set_speed", 4.0)
	var guard := 0
	while guard < 20000:
		var replay: Variant = p.get("replay")
		if replay != null and float(p.get("clock")) >= float(replay.get("score").get("duration")) - 0.01:
			break
		if not (p.get("guide_hold") as Dictionary).is_empty():
			await _key("SPACE")   # 停顿提示：像玩家一样按一下继续
		elif not bool(p.get("playing")):
			p.call("play")
		await process_frame
		guard += 1
	await _idle(30)


## 等开场小课走到某一拍。
func _beat(name: String, timeout: float) -> void:
	var end := Time.get_ticks_msec() + int(timeout * 1000)
	while Time.get_ticks_msec() < end:
		var p := page()
		if p != null and str(p.get("beat")) == name:
			for i: int in 12:
				await process_frame
			return
		await process_frame
	_fail("等不到小课的 %s（现在是 %s）" % [name, page().get("beat") if page() != null else "?"])


func snapshot() -> Dictionary:
	var shown: Dictionary = scene.get("shown") if scene.get("shown") is Dictionary else {}
	var p := page()
	var out := {"phase": str(shown.get("phase", "")), "day": int(shown.get("top", {}).get("day", 0)),
		"step": int(shown.get("top", {}).get("step", 0)), "guide": shown.get("guide", {}),
		"overlay": str(p.get("overlay")) if p != null and "overlay" in p else ""}
	if p != null and p.has_method("guided_zone") and p.call("guiding"):
		var id: String = p.call("guided_zone")
		out["points"] = id
		var z: Dictionary = p.call("zone", id)
		if not z.is_empty():
			out["points_rect"] = _rect(z.rect)
		var plate: Variant = p.get("plate")
		if plate != null and plate.visible:
			out["plate_rect"] = _rect(plate.call("box"))
	if p != null and p.has_method("guide_report"):
		out["page"] = p.call("guide_report")
	if p != null and p.has_method("guide_overlaps") and not (p.call("guide_overlaps") as Array).is_empty():
		out["covers"] = p.call("guide_overlaps")
	if p != null and "guide_missing" in p and str(p.get("guide_missing")) != "":
		out["missing"] = str(p.get("guide_missing"))
	if p != null and "guide_hold" in p:
		out["hold"] = (p.get("guide_hold") as Dictionary).get("text", "")
		out["hold_key"] = (p.get("guide_hold") as Dictionary).get("key", "")
		out["coach_left"] = (p.get("coach") as Array).map(func(b: Dictionary) -> String: return "%s@%.1f" % [b.key, b.t])
		out["clock"] = snappedf(float(p.get("clock")), 0.01)
	return out


static func _rect(r: Rect2) -> Array:
	return [roundi(r.position.x), roundi(r.position.y), roundi(r.size.x), roundi(r.size.y)]


func _note(a: Dictionary) -> void:
	var row := snapshot()
	row["after"] = a
	trail.append(row)
	var f := FileAccess.open(out.path_join("trail.jsonl"), FileAccess.WRITE)
	if f != null:
		for r: Dictionary in trail:
			f.store_line(JSON.stringify(r))
		f.close()


func _dump(name: String) -> void:
	var row := snapshot()
	var p := page()
	var zs: Array = []
	if p != null and "zones" in p:
		for z: Dictionary in p.get("zones"):
			zs.append({"id": z.id, "rect": _rect(z.rect), "why": z.get("why", ""), "action": z.get("action", {}),
				"card": str(z.get("card", {}).get("name", ""))})
	row["zones"] = zs
	var shown: Dictionary = scene.get("shown")
	row["can"] = shown.get("can", [])
	row["money"] = shown.get("top", {}).get("money", 0)
	var f := FileAccess.open(out.path_join(name + ".json"), FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(row, " "))
		f.close()
