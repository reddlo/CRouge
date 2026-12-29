extends "res://src/view/screens/workbench.gd"
var chosen: int

func reset_page() -> void:
	var kept: int = chosen
	super.reset_page()
	chosen = kept if refreshed and kept >= 0 and kept < body.options.size() else 0   # 同一页刷新不改选中（第五轮 1）

func hover(z: Dictionary) -> void:
	if z.get("id","").begins_with("wild"):
		chosen = int(z.id.trim_prefix("wild"))

func paint() -> void:
	header()
	side_panel()
	var title: String = "Roadside fight"
	if body.options.size() == 1:
		title = "Roadside fight  ·  "+str(body.options[0].name)
	words(Rect2(24,96,1240,70),title,42,INK,true)
	if body.options.size() == 1:
		single(body.options[0])
		primary_button("fight","Fight",{"do":"fight"})
		option("fight")
	else:
		for i: int in body.options.size():
			contest(i,body.options[i])
	second_button(0,"leave","Leave",{"do":"leave"})
	paint_shelf()

## 16：左边是对方和它的架子；右边说明栏写赢了能得到什么，下面是按钮。
func single(op: Dictionary) -> void:
	if op.has("who"):
		standing(op.who,1140,420,120,mood(op))
	# 野物站在横杆下方左侧，约 180 高，名字和那句话跟着它（统筹 12-27）；没画好的照旧
	var drawn: bool = wild_standing(str(op.get("name","")),Vector2(150,540),180)
	if drawn:
		words(Rect2(250,170,1000,60),op.line,29,INK,false,0,1)   # 名字已在标题栏里
	else:
		words(Rect2(24,168,1000,96),op.line,29,INK,false,0,2)
	var weight: String = weight_of(op)
	if weight != "":
		words(Rect2(1000,104,260,50),"Difficulty: "+weight,30,PLUM if weight == "Hard" else INK,true,2)
	row(op.shelf,Rect2(270 if drawn else 40,270,990 if drawn else 1200,280))
	# 赢了能得到什么：写在场景区下面，右边说明栏留给读条
	words(Rect2(24,566,420,56),"Win: "+Cut.coin_text(int(op.money)),32,INK,true)
	loot(op.loot,Rect2(450,560,800,110),"loot")

## 几个路边战斗并排（左边三分之二里一张卡一个），点下面那条就去打。
func contest(i: int, op: Dictionary) -> void:
	var x: float = 20+i*420
	var id: String = "wild%d" % i
	var live: bool = chosen == i
	var rect := Rect2(x,176,400,590)
	UI.draw(self,"book-selection" if live else "info-frame",rect)   # 统筹 12-28：选中用选中底，别的用钉扣说明卡
	words(Rect2(x+12,180,376,56),op.name,34,INK,true,1)
	var weight: String = weight_of(op)
	if weight != "":
		words(Rect2(x+12,148,376,32),"Difficulty: "+weight,24,PLUM if weight == "Hard" else INK,true,2)
	if wild_standing(str(op.get("name","")),Vector2(x+330,320),110):
		words(Rect2(x+12,236,270,80),op.line,24,INK,false,0,2)
	else:
		words(Rect2(x+12,236,376,80),op.line,24,INK,false,0,2)
	row(op.shelf,Rect2(x+10,320,380,200),"villain%d_" % i)
	words(Rect2(x+12,524,376,40),"Win: "+Cut.coin_text(int(op.money)),26,INK,true)
	loot(op.loot,Rect2(x+12,566,376,90),"loot%d_" % i)
	var go := Rect2(x+12,670,376,84)
	UI.draw(self,"btn-action-"+UI.state(true,str(pressed.get("id","")) == id,focus_id == id),go)
	words(go.grow_individual(0,0,0,-KEY_LIP),"%d   Fight" % (i+1),30,PAPER,true,1)
	option(id)
	target(id,go,{"do":"pick","i":int(op.i)})

func loot(cards: Array, rect: Rect2, prefix: String) -> void:
	var pitch: float = rect.size.x/maxi(1,cards.size())
	for i: int in cards.size():
		var c: Dictionary = cards[i]
		var r := Rect2(rect.position+Vector2(i*pitch,0),Vector2(pitch,rect.size.y))
		var art: Rect2 = r
		if rect.size.y < 140:
			art.size.x = 178
			words(Rect2(r.position+Vector2(185,2),Vector2(pitch-188,r.size.y)),c.name,32,INK,true)
		else:
			art.size.y -= 53
			words(Rect2(r.position.x,r.end.y-51,pitch,47),c.name,31,INK,true,1)
		UI.draw(self,"book-filter",art)   # 奖励物品垫一块小底
		item(c,art.grow(-6))
		target(prefix+str(i),r,{},"",c)   # 战利品是拿到手的，照「我方」写，不换
