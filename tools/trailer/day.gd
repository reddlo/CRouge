extends Control
# No system input. Use the screen's drag state and the normal RunFlow action path.
const MapPage = preload("res://src/view/screens/map.gd")
const Shop = preload("res://src/view/screens/shop.gd")
class ShelfOnly extends MapPage:
	func paint() -> void:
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
		"shop": page = Shop.new()
		"shift": page = ShelfOnly.new()
		_: page = MapPage.new()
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
	var a := Vector2(310,904) if move else Vector2(884,211)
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
