class_name CutPanel
extends Control

const Cut := preload("res://src/view/common/cut_theme.gd")
@export var fill: Color = Cut.PAPER:
	set(value):
		fill = value
		queue_redraw()
@export var rim: float = 9.0:
	set(value):
		rim = value
		queue_redraw()
@export var variant: int = 0

func _draw() -> void:
	var rect := Rect2(Vector2.ZERO, size)
	if rim > 0.0:
		Cut.slab(self, rect, Cut.INK, variant)
	if minf(size.x, size.y) > 2.0 * rim:
		Cut.slab(self, rect.grow(-rim), fill, variant + 2)
