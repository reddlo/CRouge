extends "res://src/view/screens/title.gd"

const FX = preload("res://src/view/battle/battle_effects.gd")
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
	var local := sec*1.25 if merge else sec*1.35
	var level := mini(3,floori((local+.00001)*2)) if merge else (4 if local < 1.0 else 5)
	var moving := level < 3 or level == 4
	if last != level:
		for card in cards:
			card.hide_tier = not merge
		pair[0].setup(cards[level],"large")
		pair[1].setup(cards[mini(3,level)],"large")
		pair[1].visible = moving
		if last >= 0:
			cue = shot.take
		last = level
	var f := fmod(local,0.5)*2 if merge else local
	var u := smoothstep(.4,1.0,f)
	var anchor := Vector2(1220,551)
	for j in 2:
		var item := pair[j]
		var p := anchor if not j else Vector2(678,551).lerp(anchor,u)-Vector2(0,75*sin(u*PI))
		item.position = p-item.pivot_offset
		item.scale = Vector2.ONE*(2.38 if merge or not j else lerpf(1.85,.53,u))

func _draw():
	if not shot:
		return
	paper()
	match shot.take:
		"title":
			end_title()
		"card":
			var bg := Color(shot.color)
			paper(bg)
			var dark := bg in [PLUM,GREEN]
			var pt := 390 if shot.text.length()<8 else 276
			var box := Rect2(76,180,1768,684)
			var lift := 1.0-smoothstep(.0,.11,sec)
			draw_set_transform(Vector2(960,540+36*lift),-.056,Vector2(1-.06*lift,1-.17*lift))
			Cut.text(self,shot.text,Rect2(box.position-Vector2(960,540),box.size),pt,PAPER if dark else INK,true)
		"portrait":
			sky(.5)
			world.new_water(self,margin,89)
			UI.draw(self,"night-stage",Rect2(0,846,1080,96))
			_tight(portrait(shot.who,"idle",true),Rect2(87,87,815,784))
			Cut.text(self,"This side",Rect2(974,295,854,175),163,INK,true)
			Cut.text(self,"never moves.",Rect2(960,473,903,189),159,PLUM,true)
		"neighbor":
			sky(.5)
			world.new_water(self,margin,102)
			var p := Vector2(393,881)
			UI.draw(self,"night-stage",Rect2(36,868,726,77))
			var swap := sec > 1.54
			var mood_now: String = shot.pose if swap else "idle"
			var bump := 14.0*sin(PI*clampf((sec-1.47)*4,0,1))
			draw_set_transform(p-Vector2(0,bump),.024*sin(3*sec))
			_tight(portrait(shot.who,mood_now,true),Rect2(-318,-753,636,753))
			draw_set_transform(Vector2.ZERO)
			UI.draw(self,"shop-dialog",Rect2(796,221,1082,574))
			var lines: Array = shot.say
			for i in lines.size():
				var y := 500+(i-(lines.size()-1)*.5)*118
				Cut.text(self,lines[i],Rect2(871,y-61,960,122),107,PLUM if i==lines.size()-1 else INK,true)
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


func end_title():
	var impact := sec-.5
	var settle := maxf(0,impact)
	var fall := pow(clampf(sec*2,0,1),2)
	var bounce := sin(12*settle)*exp(-3.3*settle)
	var angle := -.14*(1-fall)+.055*bounce
	var water := 70+22*sin(8*settle)*exp(-1.4*settle)
	var pivot := Vector2(950,606)
	world.new_water(self,margin,water)
	draw_texture_rect(world.layer(2),Rect2(0,101,1920,1080),false)
	draw_set_transform(pivot+Vector2(0,101),angle)
	draw_texture_rect(Art.scene(V3+"title-plank.png"),Rect2(-pivot,Vector2(1920,1080)),false)
	draw_set_transform(Vector2.ZERO)
	var level := world.waterline()+water
	draw_rect(Rect2(0,level,1920,1080-level),Color(WATER,.72))
	draw_rect(Rect2(0,level-3,1920,6),Color("#e3faff"))
	var rise := -450*(1-fall)-48*bounce
	draw_texture_rect_region(Art.scene(V3+"title-logo.png"),Rect2(552,42+rise,816,293),Rect2(141,126,1453,522))
	if sec > 2.5 and sec < 4.21:
		var u := pow(clampf((sec-2.5)/1.4,0,1),1.6)
		var p := Vector2(109+u*1600,409+u*451)
		if sec>3.90:
			var t := sec-3.90
			p += Vector2(935*t,342*t+2050*t*t)
		draw_circle(p,47,PAPER)
		BlockPrint.stamp(self,"圆",p,Vector2(79,79),6,p.x/38,false,false,0)
	if sec >= 3.9:
		draw_rect(Rect2(0,level,1920,1080-level),Color(WATER,.78*clampf((sec-3.9)*12,0,1)))
	if sec > 4.0 and sec < 4.43:
		FX._splash(self,Vector2(1792,level), (sec-4.0)/.43)
