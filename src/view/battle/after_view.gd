class_name AfterView
extends Control
## 点层定位到落定帧，点转折或曲线从该动作开始重放。外壳可用 opts.external_seek 接管。

signal seek_requested(tick: int, event_index: int)
signal retry_requested
signal leave_requested
signal pause_requested
signal preview_opened(view_node: Control)
signal preview_closed

const Cut := preload("res://src/view/common/cut_theme.gd")
const Replay := preload("res://src/view/battle/battle_view.gd")
const Analysis := preload("res://src/view/battle/after_analysis.gd")
const Section := preload("res://src/view/battle/after_cut.gd")
const Chart := preload("res://src/view/battle/after_curve.gd")
const RETRY := Rect2(1001,969,563,83)
const LEAVE := Rect2(1589,967,265,87)
const TABS := [Rect2(1292,201,261,60), Rect2(1565,201,260,60)]

var analysis := Analysis.new()
var section := Section.new()
var curve := Chart.new()
var preview: Replay
var side: int = 0
var _row: String = ""
var _hover: int = -1
var _ready_data: bool = false
var _external: bool = false
var _origin := Vector2.ZERO
var _overlay_open := false

func _init() -> void:
	mouse_filter = MOUSE_FILTER_STOP
	resized.connect(_place)

func _ready() -> void:
	if size == Vector2.ZERO:
		set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_place()

func _place() -> void:
	_origin = ((size-Cut.BASE)*0.5).round()
	queue_redraw()

func setup(me: Dictionary, foe: Dictionary, logbook: Array, cards: Variant, result: Dictionary,
		opts: Dictionary = {}) -> bool:
	_overlay_open = false
	_close_preview()
	if is_instance_valid(preview):
		preview.free()
		preview = null
	_ready_data = analysis.setup(me,foe,logbook,cards,result,opts)
	if not _ready_data:
		return false
	side = 0
	_external = bool(opts.get("external_seek",false))
	section.prepare(analysis)
	curve.analysis = analysis
	curve.selected = {}
	_hover = -1
	_row = ""
	queue_redraw()
	return true

func set_overlay_open(open: bool) -> void:
	_overlay_open = open
	if is_instance_valid(preview):
		preview.set_overlay_open(open)

func jump_to(i: int, replay_action: bool = false) -> void:
	if i < 0 or i >= analysis.game.score.events.size():
		return
	var game := analysis.game
	seek_requested.emit(int(game.score.events[i].t),i)
	if _external:
		return
	if not is_instance_valid(preview):
		preview = Replay.new()
		add_child(preview)
		preview.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		preview.continue_requested.connect(_close_preview)
		preview.pause_requested.connect(_back)
		var opts := game.options.duplicate()
		opts.autoplay = false
		opts.review = true
		preview.setup(game.sides[0],game.sides[1],game.score.events,game.cards,opts)
	preview.visible = true
	preview.pause()
	if replay_action:
		preview.seek_seconds(game.score.starts[i])
		preview.play()
	else:
		preview.seek_event(i)
	# 声音按已碰板的游标复位，定位及播放状态要先就绪。
	preview_opened.emit(preview)

func _back() -> void:
	if is_instance_valid(preview) and preview.visible:
		_close_preview()
	else:
		pause_requested.emit()

func _close_preview() -> void:
	if is_instance_valid(preview) and preview.visible:
		preview.pause()
		preview.hide()
		preview_closed.emit()

func _draw() -> void:
	if not _ready_data:
		return
	draw_rect(Rect2(Vector2.ZERO,size),Cut.PAPER.lerp(Cut.INK,0.082))
	draw_set_transform(_origin)
	_top()
	section.draw(self,_origin)
	curve.draw(self)
	_table()
	_buttons()
	draw_set_transform(Vector2.ZERO)

func _top() -> void:
	var winner := int(analysis.game.state.winner)
	var color := Cut.team(winner) if winner >= 0 else Cut.INK
	Cut.poly(self,[0,0,627,0,590,47,622,84,552,150,0,162],color)
	var title := "水归"+Cut.who(winner) if winner >= 0 else "两头平"
	Cut.text(self,title,Rect2(51,3,325,139),Cut.px(69),Cut.PAPER,true,HORIZONTAL_ALIGNMENT_LEFT)
	var seconds := "%.1f 秒" % (analysis.game.score.last_tick*0.1)
	Cut.text(self,seconds,Rect2(386,40,179,69),Cut.px(30),Cut.PAPER,true)
	var h := 150.0 / maxi(3,analysis.words.size())
	for i: int in analysis.words.size():
		Cut.text(self,analysis.words[i],Rect2(661,9+i*h,1172,h),Cut.px(28),
			Cut.INK,false,HORIZONTAL_ALIGNMENT_LEFT)
	Cut.cut(self,Vector2(653,169),Vector2(1876,161),8,Cut.INK)

func _table() -> void:
	Cut.slab(self,Rect2(1255,184,608,748),Cut.INK,1)
	for i: int in 2:
		var fill := Cut.team(i) if i == side else Cut.PAPER
		Cut.slab(self,TABS[i],fill,i)
		Cut.text(self,"我的架子" if not i else "对面的架子",TABS[i],
			Cut.px(29),Cut.PAPER if side == i else Cut.INK,true)
	_cells(Rect2(1290,275,535,48), ["物品","动过","落下","闲置"],Cut.PAPER)
	Cut.cut(self, Vector2(1286,326),Vector2(1835,322),6,Cut.PAPER)
	var refs := analysis.for_side(side)
	var wood := false
	for i: int in refs.size():
		var ref := refs[i]
		var row: Dictionary = analysis.stats[ref]
		var rect := row_rect(i)
		if ref in analysis.game.planks and not wood:
			wood = true
			var band := Rect2(1284,rect.position.y-44,548,41)
			Cut.slab(self,band,Cut.team(side),1)
			_cells(band,["板材","动过","落下","段位"],Cut.PAPER)
		var active := _row == ref or section.source == ref
		if active:
			Cut.slab(self,rect,Cut.PAPER,i)
		var shade := Cut.INK if active else Cut.PAPER
		var last := "%.1f 秒" % (row.idle*0.1)
		if wood:
			last = ["","近段","中段","梢段"][analysis.game.planks[ref].seg]
		if int(row.get("goo",0)) > 0:
			# 落下那格写自己落的，下面一行跨格写「另有糊掉下来 6」
			var top := Rect2(rect.position,Vector2(rect.size.x,rect.size.y*0.55))
			_cells(top,[row.name,str(row.rings),str(row.n),last],shade)
			Cut.text(self,"另有糊掉下来 %d" % int(row.goo),Rect2(1491,rect.position.y+rect.size.y*0.5,337,rect.size.y*0.5),
				Cut.px(24),shade,false,HORIZONTAL_ALIGNMENT_RIGHT)
		else:
			_cells(rect,[row.name,str(row.rings),str(row.n),last],shade)
	if not refs:
		Cut.text(self,"空架子",Rect2(1310,411,483,60),Cut.px(35),Cut.PAPER,true)

func row_rect(i: int) -> Rect2:
	var refs := analysis.for_side(side)
	var wood: bool = not refs.is_empty() and refs.back() in analysis.game.planks
	var gap := 49 if wood else 0
	var pitch := minf(58,(576.0-gap)/maxi(1,refs.size()))
	var start := 336.0+(gap if i<refs.size() and refs[i] in analysis.game.planks else 0)
	return Rect2(1280,start+i*pitch,554,pitch-1)

func _cells(row: Rect2, labels: Array, ink: Color) -> void:
	var x := [1290,1491,1567,1681]
	var w := [197,76,114,147]
	for i: int in labels.size():
		Cut.text(self,labels[i],Rect2(x[i],row.position.y,w[i],row.size.y),Cut.px(25),ink,
			i == 0,HORIZONTAL_ALIGNMENT_LEFT if i == 0 else HORIZONTAL_ALIGNMENT_CENTER)

func _buttons() -> void:
	var retry := "改一处再压一次（不算数）" if analysis.can_retry else analysis.retry_reason
	Cut.slab(self,RETRY,Cut.INK if analysis.can_retry else Cut.INK.lerp(Cut.PAPER,0.48),2)
	Cut.text(self,retry,RETRY.grow(-7),Cut.px(33),Cut.PAPER,true)
	Cut.slab(self,LEAVE,Cut.ORANGE,1)
	Cut.text(self,"走",LEAVE,Cut.px(44),Cut.INK,true)
	var hint := analysis.loss_hint if analysis.loss_hint else "闲置从最后一次动算到收场"
	Cut.text(self,hint,Rect2(69,975,897,71),Cut.px(28),
		Cut.INK,false,HORIZONTAL_ALIGNMENT_LEFT)
	if _hover in [2,3]:
		var box := RETRY if _hover == 2 else LEAVE
		Cut.cut(self,Vector2(box.position.x+20,box.end.y-12),box.end-Vector2(16,9),6,
			Cut.PAPER if _hover == 2 else Cut.INK)

func _gui_input(event: InputEvent) -> void:
	if _overlay_open or not _ready_data or (is_instance_valid(preview) and preview.visible):
		return
	if event is InputEventMouseMotion:
		_hover_at(event.position-_origin)
	elif event is InputEventMouseButton and event.pressed:
		match event.button_index:
			MOUSE_BUTTON_WHEEL_UP: section.cycle(1)
			MOUSE_BUTTON_WHEEL_DOWN: section.cycle(-1)
			MOUSE_BUTTON_LEFT: _press(event.position-_origin)
			MOUSE_BUTTON_RIGHT: _back()
			_: return
		queue_redraw()
		accept_event()

func _hover_at(p: Vector2) -> void:
	_hover = -1
	_row = ""
	section.select_at(p)
	curve.select_at(p)
	for i: int in 2:
		if TABS[i].has_point(p):
			_hover = i
	if RETRY.has_point(p) and analysis.can_retry:
		_hover = 2
	if LEAVE.has_point(p):
		_hover = 3
	var refs := analysis.for_side(side)
	for i: int in refs.size():
		if row_rect(i).has_point(p):
			_row = refs[i]
			section.source = _row
	var jump: bool = section.hover >= 0 or not curve.selected.is_empty() or (_row and analysis.stats[_row].first >= 0)
	mouse_default_cursor_shape = CURSOR_POINTING_HAND if _hover >= 0 or jump else CURSOR_ARROW
	queue_redraw()

func _press(p: Vector2) -> void:
	if section.hover < 0 or not section.rows[section.slices[section.hover].pile].box.has_point(p):
		_hover_at(p)
	if section.hover >= 0:
		jump_to(section.selection())
	elif curve.selected:
		jump_to(int(curve.selected.i),true)
	elif _row:
		jump_to(int(analysis.stats[_row].first),true)
	elif _hover in [0,1]:
		side = _hover
	elif _hover == 2 and analysis.can_retry:
		retry_requested.emit()
	elif _hover == 3:
		leave_requested.emit()

func _unhandled_key_input(event: InputEvent) -> void:
	if _overlay_open or not is_visible_in_tree() or not _ready_data or (is_instance_valid(preview) and preview.visible):
		return
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_ESCAPE: _back()
			KEY_ENTER,KEY_KP_ENTER: leave_requested.emit()
			KEY_TAB:
				side = 1-side
				queue_redraw()
			_: return
		get_viewport().set_input_as_handled()
