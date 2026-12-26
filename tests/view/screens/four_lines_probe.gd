extends "res://src/view/screens/screen.gd"
## four_lines.gd 用：只画一张「现在」那栏，让检查读 audit。
const Changes := preload("res://src/view/screens/live_cards.gd")
const X := 113.0
const Y := 182.0
const BODY := Rect2(X+58,Y+151,657,265)
var _changes := Changes.new()
var _card: Dictionary = {}

func show_pair(card: Dictionary) -> void:
	_card = card
	view = {"phase":"probe"}
	size = Vector2(1920,1080)
	queue_redraw()

func paint() -> void:
	_changes.note(self,_card,{},X,Y,false)
