extends "res://src/view/screens/screen.gd"
const Parts := preload("res://src/view/screens/page_parts.gd")
## 外壳应用设置、读写存档。这里只保存拖动预览和持续按住的时长。
const VOLUMES := {"master":"Volume","music":"Music","sfx":"Effects","ambient":"Ambient"}
const SWITCHES := {
	"large":["Text size",["Normal","Large"],false],
	"motion":["Motion",["Off","Low","Full"],2],
	"window":["Display",["Window","Borderless","Full screen"],0],
	"vsync":["VSync",["Off","On"],true],
	"patterns":["Show patterns",["Off","On"],false],
	"dialogue":["Text speed",["Slow","Normal","Fast"],1],
	"auto_fast":["Skip waiting",["Off","On"],true],
	"tips":["Tips",["Off","On"],true]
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

## 每一项是做什么的：鼠标停在哪一项，右边说明栏就写哪一项。
const NOTES := {
	"master":"Drag or use the arrow keys to adjust all sound by 5.",
	"music":"Change the music volume.","sfx":"Change how loud drops, triggers and clicks sound.",
	"ambient":"Change how loud the wind and water sound.",
	"large":"Use large text for small screens.",
	"motion":"Reduce shaking and page turns. Off is easiest on the eyes.",
	"window":"Play in a window, without borders or in full screen.",
	"vsync":"Turn this on if the picture looks torn when things move.",
	"patterns":"Use patterns to tell blocks, balls and mud apart.",
	"dialogue":"How fast words appear when neighbors talk.",
	"auto_fast":"Skip the quiet parts of a fight, when nothing happens.",
	"tips":"Show step-by-step tips during your first run.",
	"tutorial":"Play the opening lesson with Mat again.",
	"clear":"Hold for 3 seconds to erase your run and unlocks. This is permanent."}

## 16：信息栏写「设置」；左边场景区是声音和各个开关；右边说明栏写鼠标停着的那一项是做什么的，
## 下面次按钮「重看引导」、主按钮「回去」。设置和这一局无关，不画我的区，左右都铺到底；
## 「按住三秒清掉存档」放在说明栏最下面，离主按钮远一点，免得误按。
func paint() -> void:
	Parts.page_bar(self,"Settings","Updates right away")
	Parts.side_column(self)
	words(Rect2(40,104,560,60),"Sound",40,INK,true)
	draw_line(Vector2(40,168),Vector2(600,168),INK,3)
	var i: int = 0
	for k: String in VOLUMES:
		volume(k,186+150*i)
		i += 1
	words(Rect2(660,104,580,60),"Display & controls",40,INK,true)
	draw_line(Vector2(660,168),Vector2(1250,168),INK,3)
	i = 0
	for k: String in SWITCHES:
		choice(k,186+i*104)
		i += 1
	var key: String = focus_id.rstrip("0123456789")
	var card: Rect2 = info_card(L.SECOND[0].position.y-15)
	Parts.paragraph(self,Rect2(card.position.x,card.position.y,card.size.x-90,380),   # 右上让开纸夹
		str(NOTES.get(key,"Hover over a setting for details.")),30,INK,8)
	button("tutorial",L.SECOND[0],"Replay the lesson",{"do":"tutorial"},false,"",30)
	primary_button("back","Back",{})
	var r := Rect2(1300,930,600,110)
	Parts.paragraph(self,Rect2(1300,850,600,70),"You can't undo this.",26,PLUM,2)
	slab(r,PLUM)
	if held_time > 0:
		slab(Rect2(r.position,Vector2(maxf(10,r.size.x*held_time/3.0),r.size.y)),INK)
	words(r,"Hold 3s to erase save" if not clearing else "Release to cancel  %.1fs" % (3-held_time),30,PAPER,true,1)
	target("clear",r)

func value(k: String) -> int:
	return int(body.get(k,80)) if k != adjusting else preview_value

const SLIDER_X := 50.0
const SLIDER_W := 540.0

func volume(k: String, y: float) -> void:
	var v: int = value(k)
	words(Rect2(SLIDER_X-8,y,300,52),VOLUMES[k],30,INK,true)
	words(Rect2(SLIDER_X+SLIDER_W-160,y,160,52),"%d %%" % v,28,INK,true,2)
	var r := Rect2(SLIDER_X,y+58,SLIDER_W,57)
	beam(Rect2(SLIDER_X,y+78,SLIDER_W,15))
	for mark: int in 11:
		var mx: float = SLIDER_X+SLIDER_W*mark/10.0
		draw_line(Vector2(mx,y+85),Vector2(mx,y+103),INK,6)
	var x: float = SLIDER_X+SLIDER_W*v/100.0
	slab(Rect2(x-17,y+60,36,53),GREEN if adjusting == k or focus_id == k else INK,-6)
	target(k,r)

func choice(k: String, y: float) -> void:
	var values: Array = SWITCHES[k][1]
	var current: int = int(body.get(k,SWITCHES[k][2]))
	var x0: float = 783.0 if k == "window" else 870.0
	var pitch: float = (1260.0-x0)/values.size()
	words(Rect2(660,y,x0-668,86),SWITCHES[k][0],28,INK,true,0,2)
	for i: int in values.size():
		var r := Rect2(x0+i*pitch,y,pitch-10,86)
		slab(r,GREEN if i == current else INK,-3)
		words(r.grow(-4),values[i],28,PAPER,true,1,2)
		var v: Variant = bool(i) if SWITCHES[k][2] is bool else i
		target("%s%d" % [k,i],r,{"do":"setting","key":k,"value":v})

func point_at(pos: Vector2) -> void:
	super.point_at(pos)
	if adjusting != "":
		preview_value = clampi(roundi((pos.x-SLIDER_X)*100.0/SLIDER_W),0,100)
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
