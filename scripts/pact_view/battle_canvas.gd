extends Control
## 战斗画面：只读 PactBattle，按固定步长推进它，并把事件画成占位演出。
## 约定触发时放慢，并在字幕里显示当晚的原话。战斗中只有暂停和倍速。

signal finished
signal pact_fired(text: String)
signal logged(text: String)

const Rules := preload("res://scripts/pact/pact_rules.gd")
const Report := preload("res://scripts/pact/battle_report.gd")

const SLOW_RATE := 0.2
const SLOW_SECONDS := 1.8
const FLASH_SECONDS := 0.35
const UNIT_SIZE := Vector2(60, 76)

const ALLY_POS := {
	"vani": Vector2(360, 190), "hero": Vector2(360, 330), "monk": Vector2(190, 160), "xiaoke": Vector2(190, 330),
}
const COLORS := {
	"vani": Color(0.75, 0.45, 0.25), "hero": Color(0.3, 0.5, 0.85), "monk": Color(0.85, 0.85, 0.7), "xiaoke": Color(0.45, 0.7, 0.4),
}

var battle = null
var names := {}
var font: Font
var speed := 1.0
var paused := false

var _acc := 0.0
var _slow := 0.0
var _seen := 0
var _effects: Array = []  # {kind, a, b, until, color}
var _flash := {}  # unit id → until（真实时间）
var _caption := ""
var _caption_until := 0.0
var _clock := 0.0
var _done := false


func _ready() -> void:
	clip_contents = true


func setup(b, unit_names: Dictionary, f: Font) -> void:
	battle = b
	names = unit_names
	font = f
	_done = false
	_acc = 0.0
	_slow = 0.0
	_effects.clear()
	_flash.clear()
	_caption = ""
	battle.start()
	_seen = 0
	_consume_events()
	queue_redraw()


func _process(delta: float) -> void:
	_clock += delta
	if battle == null:
		return
	if not paused and not _done:
		var rate := speed * (SLOW_RATE if _slow > 0.0 else 1.0)
		if _slow > 0.0:
			_slow -= delta
		_acc += delta * rate
		while _acc >= Rules.DT and not battle.is_over():
			_acc -= Rules.DT
			battle.step()
			_consume_events()
		if battle.is_over() and not _done:
			_done = true
			finished.emit()
	queue_redraw()


func _consume_events() -> void:
	while _seen < battle.events.size():
		var ev: Dictionary = battle.events[_seen]
		_seen += 1
		var text: String = Report.format_event(ev, battle, names)
		if text != "":
			logged.emit(text)
		var life: float = FLASH_SECONDS / maxf(speed, 1.0)
		match ev["type"]:
			"hit":
				_effects.append({"a": ev["attacker"], "b": ev["subject"], "until": _clock + life, "color": Color(1, 0.35, 0.3), "w": 2.0})
				_flash[ev["subject"]] = _clock + life
			"heal":
				_effects.append({"a": ev["healer"], "b": ev["subject"], "until": _clock + life * 2, "color": Color(0.4, 1, 0.5), "w": 3.0})
			"guarded":
				_effects.append({"a": ev["subject"], "b": ev["protected"], "until": _clock + life * 2, "color": Color(0.4, 0.7, 1), "w": 4.0})
			"pact":
				_slow = SLOW_SECONDS
				_caption = "%s：「%s」" % [names.get(ev["subject"], ev["subject"]), ev["line"]]
				_caption_until = _clock + SLOW_SECONDS + 0.6
				_effects.append({"a": ev["subject"], "b": ev["target"], "until": _clock + SLOW_SECONDS, "color": Color(1, 0.82, 0.2), "w": 6.0, "pact": true})
				pact_fired.emit(_caption)


func _pos(uid: String) -> Vector2:
	if ALLY_POS.has(uid):
		return ALLY_POS[uid]
	var enemies: Array = battle.enemies()
	for i in enemies.size():
		if enemies[i].id == uid:
			if battle.battle_id == "slope":
				if i < 4:
					return Vector2(590 + i * 72, 110 + i * 30)
				return Vector2(620 + (i - 4) * 110, 330)
			if battle.battle_id == "ferry":
				return Vector2(560 + (i % 3) * 105, 110 + (i / 3) * 200)
			return Vector2(620 + (i % 2) * 90, 110 + i * 85)
	return Vector2.ZERO


func _draw() -> void:
	if battle == null:
		return
	var w := size.x
	var h := size.y
	draw_rect(Rect2(0, 0, w, h), Color(0.09, 0.1, 0.12))
	if battle.battle_id == "slope":
		draw_colored_polygon(PackedVector2Array([Vector2(560, h), Vector2(w, 60), Vector2(w, h)]), Color(0.22, 0.2, 0.16))
		draw_string(font, Vector2(w - 170, 40), "坡顶", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(0.6, 0.6, 0.55))
	else:
		draw_rect(Rect2(520, 0, 340, h), Color(0.2, 0.15, 0.1))
		draw_string(font, Vector2(540, 30), "泥沟", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(0.6, 0.55, 0.45))
	for e in _effects:
		if e["until"] < _clock:
			continue
		var pa := _pos(e["a"]) + UNIT_SIZE / 2
		var pb := _pos(e["b"]) + UNIT_SIZE / 2
		draw_line(pa, pb, e["color"], e["w"])
	_effects = _effects.filter(func(e): return e["until"] >= _clock)
	var pact_units := {}
	for e in _effects:
		if e.get("pact", false):
			pact_units[e["a"]] = true
			pact_units[e["b"]] = true
	for u in battle.units:
		if u.present:  # 援兵到场前不画
			_draw_unit(u, pact_units.has(u.id))
	draw_string(font, Vector2(12, 24), "%s　%.1f 秒%s" % [battle.battle_name, battle.time, "　（放慢）" if _slow > 0 else ""],
		HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(0.85, 0.85, 0.85))
	if _caption != "" and _caption_until > _clock:
		var cap_rect := Rect2(40, h - 70, w - 80, 50)
		draw_rect(cap_rect, Color(0, 0, 0, 0.75))
		draw_rect(cap_rect, Color(1, 0.82, 0.2), false, 2.0)
		draw_string(font, Vector2(60, h - 37), "【约定】" + _caption, HORIZONTAL_ALIGNMENT_LEFT, w - 120, 22, Color(1, 0.88, 0.45))


func _draw_unit(u, highlight: bool) -> void:
	var p := _pos(u.id)
	var base: Color = COLORS.get(u.id, Color(0.7, 0.25, 0.25))
	if u.down:
		base = Color(0.3, 0.3, 0.3)
	var alpha := 0.35 if u.hidden else 1.0
	if _flash.get(u.id, 0.0) > _clock:
		base = base.lerp(Color.WHITE, 0.6)
	var rect := Rect2(p, UNIT_SIZE)
	draw_rect(rect, Color(base, alpha))
	if highlight:
		draw_rect(rect.grow(4), Color(1, 0.82, 0.2), false, 3.0)
	if u.guard_until > battle.time:
		draw_rect(rect.grow(2), Color(0.4, 0.7, 1), false, 2.0)
	# 名字与生命条
	draw_string(font, p + Vector2(0, -22), u.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(0.95, 0.95, 0.95, alpha))
	var bar := Rect2(p + Vector2(0, -14), Vector2(UNIT_SIZE.x, 7))
	draw_rect(bar, Color(0.2, 0.2, 0.2))
	var r: float = u.ratio()
	var bar_color := Color(0.35, 0.8, 0.35) if r >= Rules.HURT_RATIO else (Color(0.95, 0.75, 0.2) if r >= Rules.NEAR_DEATH_RATIO else Color(0.95, 0.25, 0.2))
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * r, bar.size.y)), bar_color)
	var tag := ""
	var tag_color := Color.WHITE
	if u.down:
		tag = "倒下"
		tag_color = Color(0.7, 0.7, 0.7)
	elif u.hidden:
		tag = "藏着"
		tag_color = Color(0.6, 0.8, 0.6)
	elif r < Rules.NEAR_DEATH_RATIO:
		tag = "濒死"
		tag_color = Color(1, 0.3, 0.25)
	elif r < Rules.HURT_RATIO:
		tag = "挂彩"
		tag_color = Color(1, 0.8, 0.3)
	if tag != "":
		draw_string(font, p + Vector2(0, UNIT_SIZE.y + 20), tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, tag_color)
