extends "res://src/view/battle/battle_view.gd"
# Leave the effects, weights and leverage labels in the replay. No transport or tooltips.
func _foreground() -> void:
	Cut.track(_overlay)
	if ready_to_play:
		FX.draw(_overlay,frame)
		Board.draw_levers(_overlay,frame)
		Board.focus_pair(_overlay,frame)
		Blocks.weights(_overlay,frame,taken())


class CleanReplay extends BattleReplay:
	func goal(_side: int) -> String:
		return ""

var show_buckets := true

func _middle() -> void:
	Cut.track(_front)
	if ready_to_play:
		Board.draw_front(_front,frame)
		if show_buckets:
			Dippers.draw(_front,frame)
