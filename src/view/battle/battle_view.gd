class_name BattleView
extends Control
## setup 后自动播放。seek 使用规则拍，seek_seconds 使用演出秒，seek_event 精确到日志行。

signal finished
signal continue_requested
signal event_started(event: Dictionary)
signal event_hit(event: Dictionary)
## 仅用于对位的子集。声音接 event_hit 或本信号其一，不要重复播放。
signal impact_frame(event_index: int, kind: String)
signal rain_duck_changed(quiet: bool)
signal pause_requested
## 玩家点了停顿提示上的 Skip：外壳把整套提示关掉。
signal guide_skipped

const Cut := preload("res://src/view/common/cut_theme.gd")
const Item := preload("res://src/view/common/item_view.gd")
const Card := preload("res://src/view/common/item_card.gd")
const Replay := preload("res://src/view/battle/battle_replay.gd")
const Frame := preload("res://src/view/battle/battle_frame.gd")
const Board := preload("res://src/view/battle/battle_board.gd")
const Dippers := preload("res://src/view/battle/battle_dippers.gd")
const FX := preload("res://src/view/battle/battle_effects.gd")
const HUD := preload("res://src/view/battle/battle_hud.gd")
const Blocks := preload("res://src/view/battle/block_print.gd")
const Coach := preload("res://src/view/battle/battle_coach.gd")
const SPEEDS := [0.5, 1.0, 2.0, 4.0]
const IMPACTS := ["落", "沾", "声", "抢", "断", "离"]

var replay := Replay.new()
var frame := Frame.new()
var playing: bool = false
var speed: float = 1.0
## 播放节奏：所有倍速都乘它。检查里设成 1 按原速核对。
var pace := 1.25
var effective_speed: float:
	get:
		if playing and _auto_fast and replay.score.in_gap(clock):
			return maxf(3.0,speed)
		return speed
var _auto_fast := true
var _overlay_open := false
## 开场小课把战斗画面嵌在自己那一页里播：这时鼠标和按键都归那一页，战斗画面自己不接。
var locked := false
## 第一场战斗里停一下说的几句（23-tutorial）：coach 是还没到的几拍，guide_hold 是正停着的那一拍，点一下继续。
var coach: Array = []
var guide_hold: Dictionary = {}
var _coach_go := "Click to go on"
var _coach_hide := "Hide tips"
var _remaining := -1.0
## 15 第五节：战后页拿掉，收场的结果画在战斗画面上（外壳在 result 那一步调 show_outcome）。
var outcome: Dictionary = {}
var _outcome_since := 0
const OUTCOME_GUARD_MS := 600
var _continued := false
var clock: float = 0.0
var ready_to_play: bool = false
var _stage := Control.new()
var _ink := Control.new()
var _rack := Control.new()    # 横杆和挂钩：不动，挂点变了才重画（性能 12-28）
var _front := Control.new()   # 水滴、钉子、倍数牌、水桶：叠在横杆上面，每帧画
var _rack_key: Array = []
var _overlay := Control.new()
var _tip := Card.new()
var _items: Dictionary = {}
var _dragging := false
var _announced := false
var _hover_button: int = -1
var _audible: int = -1
var _struck: int = -1
var _quiet: bool = false

func _init() -> void:
	mouse_filter = MOUSE_FILTER_STOP
	add_child(_stage)
	_stage.size = Cut.BASE
	_stage.add_child(_ink)
	_stage.add_child(_rack)
	_stage.add_child(_front)
	for layer: Control in [_stage,_ink,_rack,_front,_overlay]:
		layer.mouse_filter = MOUSE_FILTER_IGNORE
	for layer: Control in [_ink,_rack,_front]:
		layer.size = Cut.BASE
		# 21 号文档：块的图缩到 30 像素也不起锯齿
		layer.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_overlay.size = Cut.BASE
	_overlay.z_index = 2
	_tip.z_index = 3
	_ink.draw.connect(_background)
	_rack.draw.connect(_rack_layer)
	_front.draw.connect(_middle)
	_overlay.draw.connect(_foreground)
	_stage.add_child(_overlay)
	_stage.add_child(_tip)
	_tip.visible = false
	_tip.size = Vector2(1280,554)
	resized.connect(_place)
	mouse_exited.connect(_exit_hover)
	visibility_changed.connect(_duck)
	set_process(false)

func _ready() -> void:
	if size == Vector2.ZERO:
		set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_place()

func _place() -> void:
	_stage.position = ((size-Cut.BASE)*0.5).round()
	_ink.queue_redraw()
	_rack.queue_redraw()
	_front.queue_redraw()
	_overlay.queue_redraw()

func setup(me: Dictionary, foe: Dictionary, logbook: Array, cards: Variant, opts: Dictionary = {}) -> bool:
	ready_to_play = false
	coach = []
	guide_hold = {}
	outcome = {}
	if replay != null and replay.options is Dictionary:
		replay.options.erase("_outcome")
	_remaining = -1.0
	_continued = false
	_overlay_open = false
	_auto_fast = bool(opts.get("auto_fast",true))
	pause()
	_tip.hide()
	_hover_button = -1
	_dragging = false
	frame.hover = ""
	frame.alt = false
	var c0 := FrameCost.begin()
	for old: Control in _items.values():
		old.free()
	_items.clear()
	FrameCost.add("战斗清旧", c0)
	var c1 := FrameCost.begin()
	var ready: Variant = opts.get("_replay")
	if ready is Replay:
		replay = ready   # 外壳在后台线程按同一份参数排好的谱（stage.prepare），这里不再重排
	else:
		var o: Dictionary = opts.duplicate()
		o.erase("_replay")
		if not replay.setup(me,foe,logbook,cards,o):
			return false
	FrameCost.add("战斗算谱", c1)
	var c2 := FrameCost.begin()
	frame.measure_rack(replay)
	for ref: String in replay.cards:
		var card: Dictionary = replay.cards[ref]
		var view := Item.new()
		var rect := frame.item_rect(card)
		view.position = rect.position
		view.size = rect.size
		view.setup(card,"battle")
		view.mouse_filter = MOUSE_FILTER_IGNORE
		_stage.add_child(view)
		_items[ref] = view
	_stage.move_child(_overlay,-1)
	_stage.move_child(_tip,-1)
	FrameCost.add("战斗摆物品", c2)
	var c3 := FrameCost.begin()
	frame.setup(replay,_items)
	FrameCost.add("战斗摆台", c3)
	ready_to_play = true
	_announced = false
	clock = 0.0
	_audible = -1
	_struck = -1
	_redraw()
	set_speed(float(opts.get("speed",1.0)))
	if bool(opts.get("autoplay",true)):
		play()
	return true

## 外壳交来这一场要停下来说的话（没有就清掉）。setup 之后调。
func set_coach(spec: Dictionary) -> void:
	guide_hold = {}
	coach = Coach.plan(replay,spec) if ready_to_play and not spec.is_empty() else []
	_coach_go = str(spec.get("texts",{}).get("go",_coach_go)) if spec.get("texts") is Dictionary else _coach_go
	_coach_hide = str(spec.get("texts",{}).get("hide",_coach_hide)) if spec.get("texts") is Dictionary else _coach_hide
	_overlay.queue_redraw()

## 停顿提示上点了一下：点在 Skip 上整套关掉，点别处接着放。
func _coach_click(p: Vector2) -> void:
	var box: Rect2 = Coach.place(frame,_items,guide_hold).box
	var skipped := Coach.skip_rect(box).has_point(p)
	guide_hold = {}
	if skipped:
		coach.clear()
		guide_skipped.emit()
	play()

func play() -> void:
	if ready_to_play:
		if clock >= replay.score.duration:
			seek_seconds(0)
		playing = true
		set_process(true)
		_tip.hide()
		_duck()
		_redraw()

func set_auto_fast(enabled: bool) -> void:
	_auto_fast = enabled
	replay.options.auto_fast = enabled
	_overlay.queue_redraw()

func set_overlay_open(open: bool) -> void:
	_overlay_open = open
	set_process(not open and (playing or _remaining>=0))

func pause() -> void:
	playing = false
	set_process(not _overlay_open and _remaining>=0)
	_duck()
	_redraw()

func set_speed(value: float) -> void:
	speed = value if value in SPEEDS else 1.0
	_overlay.queue_redraw()

func seek(tick: float) -> void:
	if ready_to_play:
		seek_seconds(replay.score.time_for_tick(tick))

func seek_event(i: int) -> void:
	if ready_to_play and i >= 0 and i < replay.score.events.size():
		seek_seconds(replay.score.hits[i] + 0.00001)

func seek_seconds(time: float) -> void:
	var _c := FrameCost.begin()
	_seek_seconds_raw(time)
	FrameCost.add("战斗跳转", _c)

func _seek_seconds_raw(time: float) -> void:
	if not ready_to_play:
		return
	if not is_equal_approx(clock,time):
		_remaining = -1.0
		_continued = false
		set_process(playing and not _overlay_open)
	_sample(time)
	if clock >= replay.score.duration:
		pause()
	# 拖动时不连发跳过的音效。回到开头，第一帧仍把开场交给声音层。
	_audible = frame.index if clock > 0 else -1
	_struck = replay.cursor if clock > 0 else -1

func _sample(time: float) -> void:
	clock = clampf(time,0,replay.score.duration)
	frame.sample(clock)
	if clock < replay.score.duration:
		_announced = false
	_tip.hide()
	_duck()
	_redraw()

func _duck() -> void:
	var quiet: bool = playing and ready_to_play and is_visible_in_tree() and replay.state.wet >= 0 \
			and frame.tick >= replay.count_from and replay.state.winner < -1
	if quiet != _quiet:
		_quiet = quiet
		rain_duck_changed.emit(quiet)

func step(direction: int = 1) -> void:
	if ready_to_play:
		pause()
		var t := replay.score.next_step(clock,direction)
		var i := replay.score.event_at(t)
		var forward := direction > 0 and i >= 0 and t < replay.score.duration
		if i >= 0 and t < replay.score.duration and (direction > 0 or t > 0):
			t = maxf(replay.score.hits[i], lerpf(t,replay.score.ends[i],0.48))
		seek_seconds(t)
		if forward:
			_hit(i)

func _hit(index: int) -> void:
	var event: Dictionary = replay.score.events[index]
	event_hit.emit(event)
	if event.k in IMPACTS:
		impact_frame.emit(index,event.k)

func _process(delta: float) -> void:
	var _c := FrameCost.begin()
	_process_battle(delta)
	FrameCost.add("战斗逐帧", _c)

func _process_battle(delta: float) -> void:
	if _overlay_open or not is_visible_in_tree():
		return
	if _remaining>=0:
		_remaining -= delta
		if _remaining<=0.000001:
			_continue_once()
			return
	if not playing:
		return
	# 每桶最短时间以后一晚变长（第 3 天起 1 倍速真看中位 42 到 48 秒）：「1 倍」实际按 1.25 倍走，按钮照写 1 倍
	var step := delta * pace
	var time := replay.score.advance(clock,step,speed) if _auto_fast else clock+step*speed
	if not coach.is_empty() and time >= float(coach[0].t):
		# 到了要说一句的地方：正好停在那一刻，等玩家点一下
		time = float(coach[0].t)
		guide_hold = coach.pop_front()
	_sample(time)
	while _audible < frame.index:
		_audible += 1
		event_started.emit(replay.score.events[_audible])
	while _struck < replay.cursor:
		_struck += 1
		_hit(_struck)
	# 从胜负字第一次出现开始按实秒计时，包含收场动效。手动停帧和战后重放不抢走画面。
	if replay.state.winner>=-1 and _remaining<0 and outcome.is_empty() and not replay.options.get("review",false):
		_remaining = 2.0
	if not guide_hold.is_empty():
		pause()
		return
	if clock >= replay.score.duration:
		pause()
		if not _announced:
			_announced = true
			finished.emit()

func _continue_once() -> void:
	if _continued and not replay.options.get("review",false):
		return
	_continued = true
	_remaining = -1.0
	pause()
	continue_requested.emit()

func _redraw() -> void:
	_ink.queue_redraw()
	_front.queue_redraw()
	if ready_to_play:
		var key := Board.rack_key(frame)
		if key != _rack_key:
			_rack_key = key
			_rack.queue_redraw()
	_overlay.queue_redraw()

func _background() -> void:
	Cut.track(_ink)
	if ready_to_play:
		var c := FrameCost.begin()
		Board.draw_back(_ink,frame,_stage.position.max(Vector2.ZERO))
		FrameCost.add("战斗底层", c)

func _rack_layer() -> void:
	Cut.track(_rack)
	if ready_to_play:
		var c := FrameCost.begin()
		Board.rack_still(_rack,frame)
		FrameCost.add("战斗横杆", c)

func _middle() -> void:
	Cut.track(_front)
	if ready_to_play:
		var c := FrameCost.begin()
		Board.draw_front(_front,frame)
		FrameCost.add("战斗面层", c)
		c = FrameCost.begin()
		Dippers.draw(_front,frame)
		FrameCost.add("战斗水桶", c)

func _foreground() -> void:
	Cut.track(_overlay)
	if ready_to_play:
		var c := FrameCost.begin()
		FX.draw(_overlay,frame)
		FrameCost.add("战斗特效", c)
		c = FrameCost.begin()
		Board.draw_levers(_overlay,frame)
		Board.focus_pair(_overlay,frame)
		FrameCost.add("战斗压牌", c)
		c = FrameCost.begin()
		Blocks.weights(_overlay,frame,taken())
		FrameCost.add("战斗分量签", c)
		c = FrameCost.begin()
		Board.plank_tip(_overlay,frame,playing)   # 木板详情盖在所有签和块的上面
		HUD.draw(_overlay,frame,playing,speed,_hover_button,maxf(0,_stage.position.y),effective_speed>speed,_remaining>=0)
		FrameCost.add("战斗条栏", c)
		if outcome_shown():
			HUD.draw_outcome(_overlay,frame,outcome)
		elif not guide_hold.is_empty():
			Coach.draw(_overlay,frame,_items,guide_hold,_coach_go,_coach_hide)

## 板上已经画出的字和横幅占的框。分量签据此让位，检查据此查两两不相交。
func taken() -> Array[Rect2]:
	var out: Array[Rect2] = []
	for canvas: CanvasItem in [_ink,_rack,_front,_overlay]:
		for entry: Dictionary in Cut.tracked(canvas):
			out.append(entry.rect)
	out.append_array(frame.notes)
	return out

## 拖着进度条时窗口失去焦点：松手收不到，回来以后鼠标一动进度就跟着跑。
func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		_dragging = false


func _ask_pause() -> void:
	# 外壳记录的是盖住前的播放状态，先停演出时钟，再由外壳调 pause()。
	if replay.options.get("review",false) or not pause_requested.has_connections():
		pause()
	else:
		set_overlay_open(true)
	pause_requested.emit()

func _gui_input(event: InputEvent) -> void:
	if _overlay_open or not ready_to_play or locked:
		return
	if event is InputEventMouseMotion:
		_pointer(event.position - _stage.position)
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
			if _tip.visible:
				_tip.hide()
			else:
				_ask_pause()
			accept_event()
		elif event.button_index == MOUSE_BUTTON_LEFT:
			_dragging = false
			if event.pressed:
				if not guide_hold.is_empty():
					_coach_click(event.position-_stage.position)
				else:
					_click(event.position-_stage.position)
				accept_event()

## 外壳交来 result 那一步的 body：winner、gain{money,items}、high（已输几次）、high_max（可选）。
func show_outcome(body: Dictionary) -> void:
	outcome = body.duplicate(true)
	replay.options["_outcome"] = true
	_continued = false
	_remaining = -1.0
	pause()
	# 试玩五 0468：赢和输都停在收场，等玩家点「继续」才走（不再两秒自己走）。
	# 刚亮出来的 0.6 秒里不接继续，免得「看结果」那一下连点把结果跳过去。
	_outcome_since = Time.get_ticks_msec()
	_redraw()

func _outcome_ready() -> bool:
	return outcome_shown() and Time.get_ticks_msec()-_outcome_since >= OUTCOME_GUARD_MS

func outcome_shown() -> bool:
	return not outcome.is_empty() and ready_to_play and clock >= replay.score.duration-0.0001

func _click(p: Vector2) -> void:
	if outcome_shown():
		if HUD.OUTCOME_GO.has_point(p):
			if _outcome_ready():
				_continue_once()
		elif HUD.OUTCOME_AGAIN.has_point(p):
			_remaining = -1.0
			seek_seconds(0)
			play()
		return
	if _remaining>=0:
		_continue_once()
		return
	if _tip.visible and _tip.get_rect().has_point(p):
		return
	if replay.options.get("review",false) and HUD.BACK.has_point(p):
		continue_requested.emit()
		return
	if HUD.SCRUB.grow(9).has_point(p):
		pause()
		_dragging = true
		_pointer(p)
		return
	var i := HUD.button_at(p)
	match i:
		0:
			if clock >= replay.score.duration:
				_continue_once()
			elif playing:
				pause()
			else:
				play()
		1:
			if clock >= replay.score.duration: play()
			else: step()
		2,3,4,5: set_speed(SPEEDS[i-2])
		_:
			if frame.locate(p):
				pause()
				_pointer(p)
			else:
				_tip.hide()

func _exit_hover() -> void:
	if ready_to_play:
		frame.hover = ""
		_hover_button = -1
		_tip.hide()
		_redraw()

func _pointer(p: Vector2) -> void:
	if _dragging:
		var ratio := clampf((p.x-HUD.SCRUB.position.x)/HUD.SCRUB.size.x,0,1)
		seek_seconds(replay.score.duration*ratio)
		return
	_hover_button = HUD.button_at(p)
	frame.hover = frame.locate(p)
	if not playing and _items.has(frame.hover):
		_show_item(frame.hover)
	elif not _tip.get_rect().grow(12).has_point(p) and (p.y < 376 or p.y > 461):
		_tip.hide()
	mouse_default_cursor_shape = CURSOR_POINTING_HAND if _hover_button >= 0 or frame.hover else CURSOR_ARROW
	_redraw()

func _show_item(ref: String) -> void:
	var item: Control = _items[ref]
	var w: Dictionary = replay.state.water.get(ref,{})
	# 主人 12-27：「已触发 3 次，还差 4 秒」；被封住、减速时写出来。
	var live := "Triggers: %d" % int(replay.state.rings.get(ref,0))
	if w:
		var per_tick := float(int(w.rate) * int(item.card.cells))
		if per_tick > 0:
			var left := maxf(0.0,(float(w.cap)-replay.water_at(ref,frame.tick))/per_tick)/10.0
			live += ", %ss left" % ("%.1f" % left).trim_suffix(".0")
	var extra := PackedStringArray()
	for key: String in replay.state.mouths.get(ref,{}):
		var left := maxf(0,replay.state.mouths[ref][key]-frame.tick)
		extra.append("%s, %.1fs left" % [{"盖":"Freeze","糊":"Slow","敞":"Speed up"}.get(key,key),left/10])
	for mod: String in replay.state.mods.get(ref,{}):
		var amount := int(replay.state.mods[ref][mod])
		if mod == "加快":
			if amount != 0:
				extra.append("Slowed" if amount < 0 else "Sped up")
		else:
			extra.append(HUD.change_text({"tag":mod,"how":mod},amount))
	if extra:
		live += "\n" + ", ".join(extra)
	_tip.position = Vector2(clampf(item.get_rect().get_center().x-_tip.size.x/2,315,1605-_tip.size.x),388)
	_tip.setup(replay.cards[ref],live)
	_tip.figure.set_water(item.water)
	_tip.figure.set_mouth(item.mouth)
	_tip.figure.set_contents(item.stored,item.marks)
	_tip.show()

func _unhandled_key_input(event: InputEvent) -> void:
	if _overlay_open or locked or not ready_to_play or not is_visible_in_tree() or not event is InputEventKey:
		return
	if event.keycode == KEY_ALT:
		frame.alt = event.pressed
		_redraw()
		return
	if not event.pressed or event.echo:
		return
	if not guide_hold.is_empty() and event.keycode in [KEY_SPACE,KEY_ENTER,KEY_KP_ENTER]:
		guide_hold = {}
		play()
		get_viewport().set_input_as_handled()
		return
	match event.keycode:
		KEY_SPACE:
			if _remaining>=0: _continue_once()
			elif outcome_shown():
				if _outcome_ready(): _continue_once()
			elif playing: pause()
			else: play()
		KEY_S: step(-1 if event.shift_pressed else 1)
		KEY_F: set_speed(SPEEDS[(SPEEDS.find(speed)+1) % SPEEDS.size()])
		KEY_ESCAPE:
			if _tip.visible: _tip.hide()
			else:
				_ask_pause()
		KEY_ENTER, KEY_KP_ENTER:
			if outcome_shown():
				if _outcome_ready(): _continue_once()
			elif _remaining>=0 or clock >= replay.score.duration: _continue_once()
			elif not playing: play()
		_: return
	get_viewport().set_input_as_handled()
