extends SceneTree
## 满板时字不互相压：day1 到 day8 的样本加第八晚满板（板材、钉、气、压牌），每秒取一帧，
## 板上画出的所有字框两两不相交（横幅、提示、分量签、板材名、压牌、钉数、斗上的字、顶栏底栏）。
const View := preload("res://src/view/battle/battle_view.gd")
const Cut := preload("res://src/view/common/cut_theme.gd")
const F := preload("res://tests/view/battle/fixtures.gd")
const Linked := preload("res://tests/view/battle/integration.gd")
const CASES := ["day1-0","day1-1","day2-0","day2-1","day3-0","day3-1","day5-0","day5-1","day8-0","day8-1","full"]
var bad := PackedStringArray()
var frames := 0
var boxes := 0
var labels := 0

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var cards := F.items()
	var view := View.new()
	root.add_child(view)
	for name: String in CASES:
		var b: Dictionary = Linked.full_night(cards) if name == "full" else F.battle(name)
		b.opts.autoplay = false
		assert(view.setup(b.me,b.foe,b.log,b.get("cards",cards),b.opts))
		view.pause()
		var length := float(view.replay.score.duration)
		for alt: bool in [false,true]:
			view.frame.alt = alt
			var t := 0.0
			while t <= length:
				view.seek_seconds(t)
				view._redraw()
				await process_frame
				_frame(view,name,t,alt)
				t += 1.0
		view.frame.alt = false
	view.free()
	for line: String in bad.slice(0,30):
		printerr(line)
	if bad.is_empty() and frames > 300 and labels > 0:
		print("OVERLAP_PASS %d 帧，%d 个字框，其中分量签 %d 个，两两不相交" % [frames,boxes,labels])
	else:
		print("OVERLAP_FAIL %d 处，%d 帧" % [bad.size(),frames])
	quit(0 if bad.is_empty() else 1)

func _frame(view: View, name: String, t: float, alt: bool) -> void:
	frames += 1
	var entries: Array = []
	for canvas: CanvasItem in [view._ink,view._rack,view._front,view._overlay]:
		entries.append_array(Cut.tracked(canvas))
	boxes += entries.size()
	for e: Dictionary in entries:
		if str(e.text).is_valid_int() or str(e.text).begins_with("Heaviest") or str(e.text).begins_with("Bubble "):
			labels += 1
	for i: int in entries.size():
		for j: int in i:
			var a: Rect2 = entries[i].rect
			var b: Rect2 = entries[j].rect
			if a.grow(-1).intersects(b.grow(-1)) and _cross(entries[i].poly,entries[j].poly):
				bad.append("%s %.0f 秒%s：「%s」%s 压着「%s」%s" % [name,t," Alt" if alt else "",entries[i].text,a,entries[j].text,b])

## 两个转过的字框真的相交（各收 1 像素，贴边不算）。
func _cross(a: PackedVector2Array, b: PackedVector2Array) -> bool:
	return not Geometry2D.intersect_polygons(Geometry2D.offset_polygon(a,-1)[0],Geometry2D.offset_polygon(b,-1)[0]).is_empty()
