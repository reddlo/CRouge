extends "res://src/view/battle/battle_view.gd"
# Leave the effects, weights and leverage labels in the replay. No transport or tooltips.
func _foreground() -> void:
	Cut.track(_overlay)
	if ready_to_play:
		FX.draw(_overlay,frame)
		Board.draw_levers(_overlay,frame)
		Board.focus_pair(_overlay,frame)
		Blocks.weights(_overlay,frame,taken())
