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
const PILOTS := ["滚蛋","冷板凳","水涨船","落井石","压箱底","拖油瓶","软柿子","墙头草",
	"半桶水","铁公鸡","门挡","漏勺","关不严的龙头","烂摊子","大肚缸","滚蛋"]
const SAMPLE := {"id":"lengbandeng","name":"冷板凳","cells":2,"cell":3,"tier":1,"tags":["方","滑"],"secs":8,
	"lines":[{"on":"接满","do":"落方 82","to":"正下方","original":72},
		{"on":"每两秒，板歪向对面时","do":"下一块 +13","to":"自己"},
		{"on":"被糊住","do":"劈 8","to":"对面最重一堆","limit":"每场一次"}],
	"star":{"tier":3,"text":"板子平着时，每两秒也给下一块 +13","on":false},"flavor":"越没人理，越有话说。",
	"belly":{"kind":"套","name":"滚蛋","id":"gundan","tier":1},"dents":[{"name":"沿","text":"正下方那段的圆块滚不出去"}],
	"patched":{"mouth":"半桶水的口","bottom":"落井石的底"}}
var card := Card.new()
var prints: bool = false

func setup() -> void:
	size = Cut.BASE
	position = ((get_viewport_rect().size-size)*0.5).round()
	theme = Cut.make()
	for i: int in PILOTS.size():
		var view := Item.new()
		view.size = Vector2(203,177)
		view.position = Vector2(53+(i%8)*230,28+floori(i/8.0)*216)
		view.setup({"id":"proof","name":PILOTS[i],"tier":i%4},"shelf")
		view.set_water((i%8)/7.0)
		if i in [0,4,10]:
			view.set_mouth({0:"敞",4:"盖",10:"糊"}[i])
		add_child(view)
	card.position = Vector2(52,474)
	card.size = Vector2(1190,519)
	card.setup(SAMPLE,"响 3 次   水 3 杯 / 16 杯   加快 +10%")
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
	blank.setup({"id":"missing","name":"无图的黑坯","cells":2,"tier":3})
	blank.set_water(0.54)
	panel.add_child(blank)
	for i: int in 2:
		var tag := Price.new()
		tag.position = Vector2(332,69+i*84)
		tag.size = Vector2(157,64)
		tag.setup(6,i==1)
		panel.add_child(tag)
	for i: int in 3:
		var b := ButtonInk.new(["换一批","买下","拿走"][i],i==2)
		b.position = Vector2(42+i*166,328)
		b.size = Vector2(154,87)
		if i==1:
			b.lock("块不够")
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
		[{"from":Vector2(595,162),"to":Vector2(877,277),"text":"它的水会灌给这件"},
		{"from":Vector2(1455,157),"to":Vector2(1220,301),"text":"两成漏掉"}],[get_child(0)])

func _draw() -> void:
	draw_rect(Rect2(-position,get_viewport_rect().size),Cut.PAPER.lerp(Cut.INK,0.10))
	if not prints:
		return
	for i: int in 4:
		var shape: String = ["方","圆","软","气"][i]
		Cut.text(self,shape,Rect2(140,25+i*260,140,249),Cut.px(63),Cut.INK,true)
		for j: int in 3:
			var w := 105.0+j*52
			var h := w * (0.48 if i>1 else 1.0)
			var p := Vector2(470+j*450,150+i*260)
			Blocks.stamp(self,shape,p,Vector2(w,h),j)
			Blocks.stamp(self,shape,p+Vector2(190,0),Vector2(w,h)*0.58,j,0,false,true)
