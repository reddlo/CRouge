extends Control
# No system input. Use the screen's drag state and the normal RunFlow action path.
const MapPage = preload("res://src/view/screens/map.gd")
const Shop = preload("res://src/view/screens/shop.gd")
class Fork extends MapPage:
	func paint() -> void:
		paper()
		for i in 2:
			path(i,body.options[i])

class ShelfOnly extends MapPage:
	func paint() -> void:
		paint_shelf()

class QuietShelf extends "res://src/view/screens/shelf.gd":
	func tools(_s: Screen, _card: Dictionary, _selling: bool) -> void:
		pass

	func first_beat(_s: Screen, _card: Dictionary, _rect: Rect2) -> void:
		pass

class StoreShelf extends QuietShelf:
	func segments(_s: Screen, _carry: Dictionary, _split: Array[float], _labels: PackedStringArray) -> void:
		pass

class CloseShop extends Shop:
	# Keep the shelf and live buy targets. Move the shop bays closer to the rack.
	func paint() -> void:
		var pitch: float = 1250.0/body.goods.size()
		for i in body.goods.size():
			var center: float = 16+i*pitch+(pitch-14)*.5
			var g: Dictionary = body.goods[i]
			var r := Rect2(center-116,417,232,300)
			UI.draw(self,"shop-bay",Rect2(center-(pitch+13)*.5,408,pitch+13,BAY_H))
			if g.sold:
				UI.at(self,"shop-sold",Vector2(center,465))
			else:
				g.card.hide_tier = true
				if not dragged or held.get("id","") != "good%d" % i:
					item(g.card,Rect2(center-104,433,208,178),false,-1,true)
					price_tag(i,g,Vector2(center,699))
				target("good%d" % i,r,{"do":"buy","i":i},buy_reason(g,i),g.card,true)
		paint_shelf()

var state: Dictionary
var page
var shot: Dictionary
var cue := ""
var stage := 0

func start(s: Dictionary, _book):
	shot = s
	state = RunFlow.new_run(int(s.seed),"plain",0,{"runs":5})
	if s.take=="shift":
		state.day = 4
		state.shelf[0].tier = 2
		state.shelf[0].cell = 4
		var chicken := RunShelf.new_item(state,"tiegongji",3)
		chicken.cell = 1
		state.shelf.append(chicken)
	elif s.take=="shop":
		state = RunFlow.act(state,{"do":"go","i":1}).state
	match s.take:
		"shop": page = CloseShop.new()
		"shift": page = ShelfOnly.new()
		_: page = Fork.new()
	page.rack = QuietShelf.new() if s.take=="shift" else StoreShelf.new()
	page.size = Vector2(1920,1080)
	add_child(page)
	page.acted.connect(act)
	refresh()
	if s.take=="map":
		page.chosen = 1

func refresh():
	var v := RunFlow.view(state)
	for card in v.shelf.items:
		card.hide_tier = true
	page.show_view(v)
	page.turn = 0

func act(action: Dictionary):
	var result := RunFlow.act(state,action)
	if not result.ok:
		push_error(str(result.error))
		return
	state = result.state
	print("SHOP ",action," ",state.shelf.map(func(item): return [item.id,item.cell]))
	refresh()

func pose(t: float):
	if shot.take == "map" or stage == 2 or t < .10:
		return
	var move: bool = shot.take=="shift"
	var a := Vector2(310,904) if move else Vector2(884,528)
	var b := Vector2(1050,907) if move else Vector2(805,905)
	var u := smoothstep(.12,.82 if move else 1.03,t)
	if stage == 0:
		page.point_at(a)
		page.click(true)
		cue = "lift"
		stage = 1
	page.point_at(a.lerp(b,u)-Vector2(0,100 if move else 0)*sin(u*PI))
	if u>=1:
		page.click(false)
		page.point_at(Vector2(-1,-1))
		stage = 2
		cue = "place" if move else "buy"
