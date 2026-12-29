extends "res://src/view/screens/title.gd"

const Ops = preload("res://src/systems/ops.gd")
var shot: Dictionary
var sec: float
var wall: Array[Texture2D] = []
var pair: Array[ItemView] = []
var cards: Array = []
var last := -1
var cue := ""

func start(s: Dictionary, book):
	shot = s
	world.still("title")
	set_process(false)
	if s.take == "wall":
		var ids: Array = []
		for id in book.items:
			if FileAccess.file_exists("res://assets/art/items/"+id+"/0.png"):
				ids.append(id)
		ids.sort()
		for j in 96:
			wall.append(Art.texture("res://assets/art/items/"+ids[j*29%ids.size()]+"/0.png"))
	if s.take in ["merge","nest"]:
		var small := {"id":"gundan","tier":0,"uid":1,"cells":1}
		cards.append(small)
		for level in 3:
			var copy: Dictionary = cards[-1].duplicate(true)
			copy.uid = level+5
			var op := Ops.merge(cards[-1],copy)
			assert(op.ok, str(op))
			cards.append(op.item)
		var host := {"id":"tiegongji","uid":2,"tier":2,"cells":2}
		var nested := Ops.nest(host,cards[3])
		assert(nested.ok,str(nested))
		cards.append(host)
		var filled: Dictionary = nested.item
		filled.belly = filled.inner.duplicate()
		filled.belly.kind = "套"
		cards.append(filled)
		for j in 2:
			var item := ItemView.new()
			add_child(item)
			item.size = Vector2(208,240)
			item.pivot_offset = item.size/2
			pair.append(item)

func pose(t: float):
	sec = t
	rock = 0.99+sec
	queue_redraw()
	if pair.is_empty():
		return
	var merge: bool = shot.take == "merge"
	var level := mini(3,floori((sec+.00001)*2)) if merge else (4 if sec < 1.0 else 5)
	var moving := level < 3 or level == 4
	if last != level:
		pair[0].setup(cards[level],"large")
		pair[1].setup(cards[mini(3,level)],"large")
		pair[1].visible = moving
		if last >= 0:
			cue = shot.take
		last = level
	var f := fmod(sec,0.5)*2 if merge else sec
	var u := smoothstep(.4,1.0,f)
	var anchor := Vector2(1220,551)
	for j in 2:
		var item := pair[j]
		var p := anchor if not j else Vector2(678,551).lerp(anchor,u)-Vector2(0,116*sin(u*PI))
		item.position = p-item.pivot_offset
		item.scale = Vector2.ONE*(2.55 if merge or not j else lerpf(1.85,.53,u))

func _draw():
	if not shot:
		return
	paper()
	match shot.take:
		"title":
			world.paint(self,margin,1.0)
			new_title()
		"neighbor":
			sky(.5)
			world.new_water(self,margin,102)
			var p := Vector2(451,881)
			UI.draw(self,"night-stage",Rect2(52,868,803,77))
			var swap := sec > 1.54
			var mood_now: String = shot.pose if swap else "idle"
			var bump := 14.0*sin(PI*clampf((sec-1.47)*4,0,1))
			draw_set_transform(p-Vector2(0,bump),.024*sin(3*sec))
			_tight(portrait(shot.who,mood_now,true),Rect2(-359,-765,718,765))
			draw_set_transform(Vector2.ZERO)
			UI.draw(self,"shop-dialog",Rect2(810,260,1056,516))
			var lines: Array = shot.say
			for i in lines.size():
				var y := 509+(i-(lines.size()-1)*.5)*108
				Cut.text(self,lines[i],Rect2(909,y-54,886,108),80,PLUM if i==lines.size()-1 else INK,true)
		"wall":
			for i in wall.size():
				var x := 114+(i%16)*226-sec*740
				var y := 96+floori(i/16.0)*182
				if x > -130 and x < 2050:
					stamp(wall[i],Rect2(x-103,y-86,206,172))
		"merge","nest":
			sky(.5)
			UI.draw(self,"book-shelf",Rect2(268,843,1384,74))
			world.new_water(self,margin,148)
