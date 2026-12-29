class_name PriceTag
extends Control

const Cut := preload("res://src/view/common/cut_theme.gd")
@export var price: int = 0:
	set(value):
		price = value
		queue_redraw()
@export var sold: bool = false:
	set(value):
		sold = value
		queue_redraw()

func _init() -> void:
	custom_minimum_size = Vector2(112, 50)
	mouse_filter = MOUSE_FILTER_IGNORE

func setup(amount: int, taken: bool = false) -> void:
	price = amount
	sold = taken

func _draw() -> void:
	var w := size.x
	var h := size.y
	Cut.poly(self, [0,h*0.46, 17,3, w,0, w-3,h-2, 19,h], Cut.FOE if sold else Cut.INK)
	Cut.poly(self, [9,h*0.5, 15,h*0.38, 21,h*0.5, 15,h*0.61], Cut.PAPER)
	Cut.text(self, "Sold" if sold else Cut.coin_text(price), Rect2(22,0,w-27,h), Cut.px(29), Cut.PAPER, true)
