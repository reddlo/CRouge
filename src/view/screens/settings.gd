extends "res://src/view/screens/screen.gd"
const Parts := preload("res://src/view/screens/page_parts.gd")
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

## 每一项是做什么的：鼠标停在哪一项，右边说明栏就写哪一项。
const NOTES := {
	"master":"总音量：所有声音一起调。拖动滑块，或者用左右键一次调 5。",
	"music":"音乐：背景音乐的音量。","sfx":"音效：放块、触发、按钮这些声音的音量。",
	"ambient":"环境：风声、水声这些背景声音的音量。",
	"large":"字号：所有字放大一档，小屏幕上更好读。",
	"motion":"动效：画面晃动、翻页这些动画多不多。选「关」最省眼。",
	"window":"画面：在窗口里玩、无边框窗口，还是全屏。",
	"vsync":"垂直同步：打开可以防止画面撕裂。",
	"patterns":"块的图案：方块、圆球、泥巴上加花纹，不靠颜色也分得清。",
	"dialogue":"对白速度：居民说话时，字一个一个出来的快慢。",
	"auto_fast":"自动快进空档：战斗里一段时间没有物品触发时，自动加速跳过。",
	"tutorial":"重看引导：下一局开头再教一遍怎么玩。",
	"clear":"清掉存档：这一局的进度和所有解锁一起清掉，不能恢复。要按住三秒才会清。"}

## 16：信息栏写「设置」；左边场景区是声音和各个开关；右边说明栏写鼠标停着的那一项是做什么的，
## 下面次按钮「重看引导」、主按钮「回去」。设置和这一局无关，不画我的区，左右都铺到底；
## 「按住三秒清掉存档」放在说明栏最下面，离主按钮远一点，免得误按。
func paint() -> void:
	Parts.page_bar(self,"设置","改了马上生效")
	Parts.side_column(self)
	words(Rect2(40,104,560,60),"声音",40,INK,true)
	draw_line(Vector2(40,168),Vector2(600,168),INK,3)
	var i: int = 0
	for k: String in VOLUMES:
		volume(k,186+150*i)
		i += 1
	words(Rect2(660,104,580,60),"画面和操作",40,INK,true)
	draw_line(Vector2(660,168),Vector2(1250,168),INK,3)
	i = 0
	for k: String in SWITCHES:
		choice(k,186+i*118)
		i += 1
	var key: String = focus_id.rstrip("0123456789")
	var card: Rect2 = info_card(L.SECOND[0].position.y-15)
	Parts.paragraph(self,Rect2(card.position.x,card.position.y,card.size.x-90,380),   # 右上让开纸夹
		str(NOTES.get(key,"鼠标停在左边的一项上，这里写它是做什么的。")),30,INK,8)
	button("tutorial",L.SECOND[0],"重看引导",{"do":"tutorial"},false,"",30)
	primary_button("back","回去",{})
	var r := Rect2(1300,930,600,110)
	Parts.paragraph(self,Rect2(1300,850,600,70),"清掉存档后不能恢复。",26,PLUM,2)
	slab(r,PLUM)
	if held_time > 0:
		slab(Rect2(r.position,Vector2(maxf(10,r.size.x*held_time/3.0),r.size.y)),INK)
	words(r,"按住三秒，清掉存档" if not clearing else "松手就取消  %.1f 秒" % (3-held_time),30,PAPER,true,1)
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
	var x0: float = 900.0
	var pitch: float = 350.0/values.size()
	words(Rect2(660,y,236,86),SWITCHES[k][0],28,INK,true,0,2)
	for i: int in values.size():
		var r := Rect2(x0+i*pitch,y,pitch-10,86)
		slab(r,GREEN if i == current else INK,-3)
		words(r.grow(-4),values[i],28,PAPER,true,1)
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
