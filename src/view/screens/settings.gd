extends "res://src/view/screens/screen.gd"
## 外壳应用设置、读写存档。这里只保存拖动预览和持续按住的时长。
const VOLUMES := {"master":"总音量","music":"音乐","sfx":"音效","ambient":"环境"}
const SWITCHES := {
	"large":["字号",["通常","大"],false],
	"motion":["动效",["关","少","全"],2],
	"window":["画面",["窗口","无边框","全屏"],0],
	"vsync":["垂直同步",["关","开"],true],
	"patterns":["块的图案",["关","开"],false],
	"dialogue":["对白速度",["慢","通常","快"],1],
	"auto_fast":["自动快进空档",["关","开"],true]
}
var adjusting: String = ""
var preview_value: int
var clearing: bool
var held_time: float
var hold_key: Key

func reset_page() -> void:
	adjusting = ""
	clearing = false
	held_time = 0
	hold_key = KEY_NONE

func back() -> void:
	if clearing or adjusting != "":
		reset_page()
		queue_redraw()
	else:
		send({"do":"back"})

func paint() -> void:
	slab(Rect2(-margin.x-4,-margin.y,margin.x+845,size.y+52),PLUM,-36)
	words(Rect2(74,53,664,134),"设置",92,PAPER,true)
	beam(Rect2(55,224,711,39),-17)
	var i: int = 0
	for k: String in VOLUMES:
		volume(k,291+138*i)
		i += 1
	i = 0
	for k: String in SWITCHES:
		choice(k,60+i*115)
		i += 1
	button("tutorial",Rect2(922,876,372,118),"重看引导",{"do":"tutorial"})
	button("back",Rect2(1366,875,461,119),"回去",{},true)
	var r := Rect2(67,865,686,135)
	slab(r)
	if held_time > 0:
		slab(Rect2(r.position,Vector2(maxf(10,686*held_time/3.0),135)),GREEN)
	words(r,"按住三秒，清掉存档" if not clearing else "松手取消  %.1f 秒" % (3-held_time),32,PAPER,true,1)
	target("clear",r)

func value(k: String) -> int:
	return int(body.get(k,80)) if k != adjusting else preview_value

func volume(k: String, y: float) -> void:
	var v: int = value(k)
	words(Rect2(72,y,288,55),VOLUMES[k],32,PAPER,true)
	words(Rect2(572,y,178,55),"%d %%" % v,28,PAPER,true,2)
	var r := Rect2(84,y+62,650,57)
	beam(Rect2(84,y+82,650,15))
	var x: float = 84+6.5*v
	for mark: int in 11:
		draw_line(Vector2(84+65*mark,y+89),Vector2(84+65*mark,y+107),INK,6)
	slab(Rect2(x-17,y+64,36,53),PAPER,-6)
	target(k,r)

func choice(k: String, y: float) -> void:
	var values: Array = SWITCHES[k][1]
	var current: int = int(body.get(k,SWITCHES[k][2]))
	var pitch: float = 674.0/values.size()
	words(Rect2(902,y,246,87),SWITCHES[k][0],30,INK,true)
	for i: int in values.size():
		var r := Rect2(1157+i*pitch,y,pitch-15,86)
		slab(r,GREEN if i == current else INK,-3)
		words(r,values[i],30,PAPER,true,1)
		var v: Variant = bool(i) if SWITCHES[k][2] is bool else i
		target("%s%d" % [k,i],r,{"do":"setting","key":k,"value":v})

func point_at(pos: Vector2) -> void:
	super.point_at(pos)
	if adjusting != "":
		preview_value = clampi(roundi((pos.x-84)/6.5),0,100)
		queue_redraw()
	if clearing and hold_key == KEY_NONE and focus_id != "clear":
		reset_page()
		queue_redraw()

func click(down: bool) -> void:
	if down and focus_id in VOLUMES:
		adjusting = focus_id
		point_at(pointer)
	elif down and focus_id == "clear":
		start_clear(KEY_NONE)
	elif not down and adjusting != "":
		var k: String = adjusting
		adjusting = ""
		send({"do":"setting","key":k,"value":preview_value})
	elif not down and clearing:
		reset_page()
		queue_redraw()
	else:
		super.click(down)

func _input(event: InputEvent) -> void:
	if event is InputEventKey and not event.pressed and event.keycode == hold_key:
		reset_page()
		queue_redraw()
	super._input(event)

func key(code: Key) -> bool:
	if code == KEY_SPACE and focus_id == "clear":
		start_clear(code)
		return true
	if focus_id in VOLUMES and code in [KEY_LEFT,KEY_RIGHT]:
		var v: int = value(focus_id) + (5 if code == KEY_RIGHT else -5)
		send({"do":"setting","key":focus_id,"value":clampi(v,0,100)})
		return true
	if clearing:
		reset_page()
		queue_redraw()
		return true
	return super.key(code)

func start_clear(code: Key) -> void:
	clearing = true
	hold_key = code
	held_time = 0
	set_process(true)

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		reset_page()

func _process(delta: float) -> void:
	super._process(delta)
	if clearing:
		held_time += delta
		if held_time >= 3:
			reset_page()
			send({"do":"clear_save"})
		else:
			set_process(true)
