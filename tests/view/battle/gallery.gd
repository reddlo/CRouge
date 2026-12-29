extends Control
## 只用公共控件拼成的验收页。没有业务输入、计分和真实物品改动。

const Cut := preload("res://src/view/common/cut_theme.gd")
const PanelInk := preload("res://src/view/common/cut_panel.gd")
const ButtonInk := preload("res://src/view/common/cut_button.gd")
const Price := preload("res://src/view/common/price_tag.gd")
const Item := preload("res://src/view/common/item_view.gd")
const Card := preload("res://src/view/common/item_card.gd")
const Guide := preload("res://src/view/common/placement_guide.gd")
const Blocks := preload("res://src/view/battle/block_print.gd")
const Fixtures := preload("res://tests/view/battle/fixtures.gd")
## 16 件新图（assets/art/fx/pilot 旧样张 12-27 删了，改用正式物品）
const PILOTS := ["gundan","lengbandeng","shiban","luojingshi","yaxiangdi","tuoyouping","ruanshizi","qiangtoucao",
	"bantongshui","tiegongji","menkan","loushao","jiedou","menhu","chenweng","gundan"]
const SAMPLE := {"id":"lengbandeng","name":"Bench","cells":2,"cell":3,"tier":1,"tags":["方","滑"],"secs":8,
	"terms":["方","糊","劈"],"lines":[{"on":"Every 8s","do":"Drop an 82 block (+10 per coin).","to":"Inner x1"},
		{"on":"Every 2s if they're heavier","do":"Next piece +13","to":"self"},
		{"on":"When slowed","do":"Cut 8","to":"their heaviest pile","limit":"once per fight"}],
	"star":{"tier":3,"text":"Every 2s when even: next piece +13.","on":false},"flavor":"Come sit with me.",
	"belly":{"kind":"套","name":"Wooden Egg","id":"gundan","tier":1,"text":"Drop a 7 ball too."},"dents":[{"name":"Wall","text":"Balls stop here."}],
	"patched":{"mouth":{"name":"Bucket trigger","text":"Every 8s"},"lining":null,"bottom":{"name":"Stone effect","text":"Drop an 82 block."}}}
var card := Card.new()
var prints: bool = false
var _labels: Array[Dictionary] = []
var _dents: Array = []
var _flaws: Array = []

## 架子一格宽 120，除去两侧各 7，背囊一格 104。卡片给的是展示数据，未写入玩家状态。
func marks(catalog: Dictionary) -> void:
	size = Cut.BASE
	position = ((get_viewport_rect().size-size)*0.5).round()
	theme = Cut.make()
	_dents = Fixtures.read("res://data/systems/dents.json")
	_flaws = Fixtures.read("res://data/systems/flaws.json")
	add_child(card)
	card.hide()
	for i: int in _dents.size():
		var p := Vector2(116+(i%12)*153,51+floori(i/12.0)*249)
		_piece(catalog.gundan,p,Vector2(106,166),[_dents[i]],null)
		_labels.append({"text":_dents[i].name,"pos":p+Vector2(0,172)})
	for i: int in _flaws.size():
		var p := Vector2(112+(i%7)*280,552+floori(i/7.0)*241)
		_piece(catalog.menhulu,p,Vector2(106,166),[],_flaws[i])
		_labels.append({"text":_flaws[i].name,"pos":p+Vector2(0,170)})

func _piece(source: Dictionary, pos: Vector2, dim: Vector2, dents: Array, flaw: Variant,
		mode: String = "shelf") -> Item:
	var data := source.duplicate()
	data["dents"] = dents
	data["flaw"] = flaw
	var item := Item.new()
	item.size = dim
	item.position = pos
	item.setup(data,mode)
	add_child(item)
	return item

func crowded(catalog: Dictionary) -> void:
	for child: Control in get_children():
		child.hide()
	_labels.clear()
	var ids := ["gundan","menhulu","poluo","fushuipiao","gupai","shaoganhu","luojingshi","yulou","maoqiu"]
	for i: int in ids.size():
		var data: Dictionary = catalog[ids[i]].duplicate()
		data.tier = i%4
		var flaw: Variant = _flaws[i] if i%3 != 1 else null
		var ds := _dents.slice(i,i+1+i%3)
		var x := 160+i*120
		_piece(data,Vector2(x,53),Vector2(106,166),ds,flaw)
		var item := _piece(data,Vector2(x,280),Vector2(100,248),ds,flaw,"battle")
		item.set_water(0.56)
		item.set_mouth(["盖","敞","糊"][i%3])
		if i==5:
			item.set_pose(1.0,0.15)
	for i: int in 5:
		var data: Dictionary = catalog[ids[8-i]].duplicate()
		data.tier = (i+2)%4
		var ds := _dents.slice(18+i,21+i)
		_piece(data,Vector2(1288+i*104,53),Vector2(90,158),ds,_flaws[i+9])
		_piece(data,Vector2(1288+i*104,325),Vector2(90,79),ds,_flaws[i+9])
	var marked := SAMPLE.duplicate(true)
	marked.dents = [_dents[0],_dents[2],_dents[7]]
	marked.flaw = _flaws[0].duplicate()
	marked.flaw["off"] = "After: triggers at 60% power every time."
	card.setup(marked)
	card.size = Vector2(1398,442)
	card.position = Vector2(260,590)
	card.show()
	queue_redraw()

func setup() -> void:
	size = Cut.BASE
	position = ((get_viewport_rect().size-size)*0.5).round()
	theme = Cut.make()
	for i: int in PILOTS.size():
		var view := Item.new()
		view.size = Vector2(203,177)
		view.position = Vector2(53+(i%8)*230,28+floori(i/8.0)*216)
		view.setup({"id":PILOTS[i],"name":PILOTS[i],"tier":i%4},"shelf")
		view.set_water((i%8)/7.0)
		if i in [0,4,10]:
			view.set_mouth({0:"敞",4:"盖",10:"糊"}[i])
		add_child(view)
	card.position = Vector2(52,474)
	card.size = Vector2(1190,519)
	card.setup(SAMPLE,"3 triggers   Water 3 / 16   Speed +10%")
	card.figure.set_water(0.19)
	add_child(card)
	_buttons()

func _buttons() -> void:
	var panel := PanelInk.new()
	panel.size = Vector2(570,519)
	panel.position = Vector2(1280,474)
	add_child(panel)
	var blank := Item.new()
	blank.size = Vector2(221,167)
	blank.position = Vector2(50,56)
	blank.setup({"id":"missing","name":"Missing art","cells":2,"tier":3})
	blank.set_water(0.54)
	panel.add_child(blank)
	for i: int in 2:
		var tag := Price.new()
		tag.position = Vector2(332,69+i*84)
		tag.size = Vector2(157,64)
		tag.setup(6,i==1)
		panel.add_child(tag)
	for i: int in 3:
		var b := ButtonInk.new(["Reroll","Buy","Take"][i],i==2)
		b.position = Vector2(42+i*166,328)
		b.size = Vector2(154,87)
		if i==1:
			b.lock("Not enough coins.")
		panel.add_child(b)

func blocks() -> void:
	for child: Control in get_children():
		child.hide()
	prints = true
	queue_redraw()

func guide() -> void:
	var overlay := Guide.new()
	add_child(overlay)
	overlay.size = size
	overlay.setup([Rect2(510,29,210,179),Rect2(1437,29,207,178)],
		[{"from":Vector2(595,162),"to":Vector2(877,277),"text":"This one skips ahead."},
		{"from":Vector2(1455,157),"to":Vector2(1220,301),"text":"20% lost"}],[get_child(0)])

func _draw() -> void:
	draw_rect(Rect2(-position,get_viewport_rect().size),Cut.PAPER.lerp(Cut.INK,0.10))
	for label: Dictionary in _labels:
		Cut.text(self,label.text,Rect2(label.pos-Vector2(71,0),Vector2(248,51)),Cut.px(),Cut.INK)
	if not prints:
		return
	for i: int in 4:
		var shape: String = ["方","圆","软","气"][i]
		Cut.text(self,BattleHUD.shape(shape).capitalize(),Rect2(40,25+i*260,312,249),Cut.px(63),Cut.INK,true)
		for j: int in 3:
			var w := 105.0+j*52
			var h := w * (0.48 if i>1 else 1.0)
			var p := Vector2(470+j*450,150+i*260)
			Blocks.stamp(self,shape,p,Vector2(w,h),j)
			Blocks.stamp(self,shape,p+Vector2(190,0),Vector2(w,h)*0.58,j,0,false,true)
