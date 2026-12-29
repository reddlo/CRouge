extends "res://src/view/battle/battle_view.gd"
# Select layers of the actual replay. The score, board and effects still sample
# the exact same time. No hand-authored physics or additional combat events.
class CleanReplay extends BattleReplay:
	func goal(_side: int) -> String:
		return ""

var show_buckets := true
var leverage := false
var crop_at := ""

func _middle() -> void:
	Cut.track(_front)
	if not ready_to_play:
		return
	Board._rain_all(_front,frame)
	for i in int(frame.state.nails):
		Blocks.nail(_front,frame.board(Vector2(-604+56*i,32)),1.0,frame.angle+(-.06 if i%2 else .05),true)
	if leverage:
		Board._leverage(_front,frame)
	if show_buckets:
		Dippers.draw(_front,frame)

func _foreground() -> void:
	Cut.track(_overlay)
	if not ready_to_play:
		return
	frame.notes.clear()
	if leverage and frame.has_path() and frame.action.k=="落":
		FX.Trace.draw(_overlay,frame)
	match frame.kind:
		"落": FX._fall(_overlay,frame)
		"移","减": FX._move(_overlay,frame)
		"钉","变":
			if frame.event.o != crop_at:
				FX._tool(_overlay,frame)
		"灌","溢","抽","白流": FX.Trace.liquid(_overlay,frame,frame.event)
		"挡":
			var at := frame.anchor(frame.event.o)
			Cut.slab(_overlay,Rect2(at+Vector2(26,-43),Vector2(23,97)),Cut.FOE)
		"崩":
			var p := frame.board(Vector2(-604+56*int(frame.event.n),32))
			p += Vector2(-88*frame.phase,-210*sin(frame.phase*2.25))*frame.power
			Blocks.nail(_overlay,p,1.1,-5*frame.phase*frame.power,false,frame.power>0)

	# Crop the pile layer at the right edge of the close-up, keeping the full
	# width of the board underneath. Use the game's paper for the overscan.
	if crop_at in frame.piles:
		var right: Rect2 = frame.piles[crop_at]
		Cut.place(_overlay,frame.center,frame.angle)
		_overlay.draw_rect(Rect2(right.position.x-1,-600,600,595),Cut.PAPER.lerp(Cut.INK,.107))
		Cut.place(_overlay,Vector2.ZERO)
