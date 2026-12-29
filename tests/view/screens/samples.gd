extends RefCounted

const FIXTURES := "res://tests/fixtures/views/"
const READING := {
	"read-parts":["parts-note","own1"],"read-foe":["terms-foe","foe0"],"read-loan":["loan","own1"],"read-map":["map","own1"],"read-tonight":["tonight","foe0"],"read-shop":["shop","own1"],
	"read-pick":["pick","pick1"],"read-lay":["lay","own1"],"read-seen":["seen","entry0"],"read-icons":["shop-icons","good1"],
	"read-eight":["rack-eight","foe0"],"read-wild":["wild","foe0"],"read-three":["wild-three","villain0_0"],
	"read-prize":["wild","loot0"],"read-tags":["shop-tags","good0"],"read-tags-foe":["shop-tags","good1"],"read-over":["seen-past","foe0"],"read-shelf":["event-shelf","own1"]
}
const SOURCE := {
	"map-third":"map","end-choose":"end","end-flat":"end-swallowed","end-below":"end-swallowed","end-stay":"end-swallowed",
	"guide-shop":"shop","guide-path":"map","guide-event":"event","guide":"map","service":"shop-dao",
	"swap":"shop-dao","install":"shop-dao","loose":"shop-dao","unflaw":"shop-dao","merge":"shop-long",
	"nest":"shop","take":"shop-long","held":"map","drop-swap":"map","bench":"map","last-night":"map","sell-drag":"shop","map-last":"map","spares-tag":"shop-dao","drop-note":"map","drawer":"shop","tonight":"map","blocked":"shop","organize":"map","event-shelf":"event",
	"examine":"rack-past","choices":"event","choices-long":"event-long","choices-marks":"event","choices-marks-two":"event","event-narration":"event-reply","handle-open":"handle","handle-all":"handle","handle-no-rank":"handle","fork":"map",
	"pick-later":"pick","end-later":"end","shop-lift":"shop","night-crowded":"night-long",
	"twin":"shop-long","neighbor":"map","end-moved":"end-swallowed","end-settle":"end-high",
	"end-grain":"end-swallowed","end-account":"end-swallowed","end-account-short":"end-swallowed","scrap":"shop-dao","spares":"map","dao":"shop-dao","spendable":"shop","shop-first":"shop","lining-only":"shop-dao",
	"dao-flaw":"shop-dao","dao-parts":"shop-dao","dao-lining":"shop-dao","dents":"shop-long","rejected":"pick","part-held":"shop-dao","lay":"plank","aim":"plank","lay-block":"plank","relocate":"plank","topple":"plank","topple-aim":"plank"
}
const REST := ["title","title-save","handle","handle-open","handle-all","handle-no-rank","event","event-long","event-reply","event-line","event-aside","event-narration","choices","choices-marks","choices-marks-two","choices-real1","choices-real2",
	"choices-long","pick","pick-later","plank","wild","wild-full","wild-three","end","end-high","end-choose",
	"end-later","end-swallowed","end-flat","end-below","end-stay","end-moved","end-settle","end-grain","end-account","end-account-short",
	"seen","seen-people","seen-more","seen-past","settings",
	"pause","pause-shop","pause-terms","terms-met","morning-2","morning-3","morning-4","morning-5","morning-7","drop-swap","bench","last-night","sell-drag","map-last","spares-tag","drop-note","drawer","seen-terms","words-long","words-far","words-new1","words-new2","words-new3","shop-sold","shop-mixed","shop-tags","seen-full","seen-marks","seen-parts","tip-shelf","tip-side","tip-seen","bench-loose","shop-icons","plank-icons","bench-icons","read-icons","map-third","guide","guide-path","guide-shop","guide-event","g05","g09","g12","g13","g14","g16","g18"]
## 契约四 2.3 末 top.news 的样子：回话、旁白、还债。
const NEWS := [{"who":"浅浅","text":"I kept those nails for you. We needed them this morning!"},
	{"who":"","text":"Flip puts the canteen back on your shelf. The strap has a new patch."},
	{"who":"倒倒","text":"Here are the six coins I owe you. Can I borrow them again?"}]
const FIRST := ["map","fork","fork-last","fork-roadside","handle-groups","shop","shop-long","shop-dao","rack","rack-outer","rack-past","night","night-first","night-long","night-crowded"]
const EXTRA := ["read-parts","read-tags","read-tags-foe","read-foe","terms-shop","read-loan","read-map","read-tonight","read-shop","read-pick","read-lay","read-seen","read-eight","read-wild","read-three","read-prize","read-over","read-shelf",
	"service","swap","install","loose","unflaw","merge","nest","take","held","tonight","blocked",
	"examine","shop-lift","twin","neighbor","scrap","spares","dao","dao-flaw","dao-parts","dao-lining","dents","rejected","part-held","lay","aim","lay-block","relocate","topple","topple-aim","shop-first","lining-only","spendable","leverage","seam","arms","trick",
	"actual","actual-foe","diff-merge","diff-nest","diff-swap","diff-lining","diff-skip","diff-next",
	"diff-good","diff-good-full","diff-aim","diff-mouth","diff-hover","diff-twin","diff-sale",
	"news-map","news-night","news-shop","event-deliver","event-now","talk-all","shop-sale","end-bag","end-next","bond","bond-detail","bond-next","dent-pick","dent-pass","quest","quest-more","quest-map","quest-bag","flaw","marks","rack-eight","event-shelf","rack-full"]

static func tutorial(id: String) -> Dictionary:
	var path: String = "res://data/story/guide.json"
	var steps: Array = JSON.parse_string(FileAccess.get_file_as_string(path)).steps
	for step: Dictionary in steps:
		if step.id != id:
			continue
		# 23-tutorial：phase 是一串页名，取头一个当样例的底；外壳（src/shell/guide.gd）会并进提示的 uid、格号这里照样补上
		var base: String = {"g09":"shop-long","g13":"quest-map","g14":"lay","g16":"nest","g18":"dao"}.get(id,str(step.phase[0]))
		var view: Dictionary = data(base)
		view.guide = step.duplicate(true)
		if id == "g03":
			var gate: Dictionary = data("night-first").shelf.items[1]
			gate.uid = 5
			gate.cell = 0
			view.bag.items = [gate]
			view.guide.uid = 5
		elif id == "g16":
			for c: Dictionary in view.shelf.items:
				if int(c.get("cells",1)) >= 2:
					view.guide.uid = int(c.uid)   # 外壳给的是那件空着的大件
					break
		elif id == "g00":
			view.guide.cell = int(view.shelf.cells)
			view.guide.text = str(view.guide.text).replace("{n}",str(int(view.shelf.cells)))
		return view
	push_error("%s 缺少 %s" % [path,id])
	return {}

static func data(n: String) -> Dictionary:
	if READING.has(n):
		return data(READING[n][0])
	if n in ["fork-last","fork-roadside"]:
		var v := data("fork")
		v.body.options[1]["last"] = "Gone after today"
		v.body.options[2].merge({"weight":"Normal","name":"Moving Ants","who":"Moving Ants","line":"They carry it out one grain at a time."},true)
		return v
	if n == "handle-groups":
		var state := RunFlow.new_run(2,"",0,{"runs":4})
		state.fam_pick = {"i":0,"options":[{"fam":"晃"},{"fam":"憋"},{"fam":"滚"}]}
		state.handle_best = {"plain":3}
		return RunFlow.view(state)
	if n == "rack-outer":
		var v := data("rack")
		v.body.planks = [{"seg":3,"name":"Payback Plank"}]
		v.body.foe["weight"] = "Normal"
		return v
	if n in ["morning-2","morning-4","morning-7"]:
		# 第一局的清早（day5 包截图里换掉占位图的那几张）：装水、帮人、套娃、明晚的钉子
		var v: Dictionary = data("map")
		var t: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/story/teach.json")).topics
		var rule := func(k: String) -> Dictionary:
			return {"what":k,"name":str(t[k].name),"who":"","line":str(t[k].text),"try_uid":0,"try_text":str(t[k].get("try",""))}
		var rows: Array = []
		match n:
			"morning-2":
				rows = [{"what":"merge","name":"Merge","who":"","line":"Merge two matching items to gain a level.","try_uid":1,"try_text":str(t.merge.try)},rule.call("margin"),rule.call("help")]
			"morning-4":
				rows = [{"what":"plank","name":"Plank","who":"","line":"Lay a plank on your side. It stays all run.","try_uid":0,"try_text":str(t.plank.try)},
					{"what":"fam5","name":"Nesting","who":"","line":"Shops now sell Nesting items.","try_uid":0,"try_text":str(t.fam5.try),"fam":"套",
						"show":[{"id":"taohe","name":"Boxes","cells":2,"tier":0},{"id":"nimuzi","name":"Stamp","cells":1,"tier":0}]}]
			_:
				rows = [rule.call("nails")]
		v.top["morning"] = {"title":{"morning-2":"Morning 2","morning-4":"Morning 4"}.get(n,"Morning 7"),"items":rows}
		return v
	if n in ["morning-3","morning-5"]:
		var v: Dictionary = data("map")
		v.top["morning"] = {"title":"Morning 3" if n == "morning-3" else "Morning 5","items":[
			{"what":"nest","name":"Put inside","who":"隔代","line":"Put a small item inside a big one. They trigger together. Deliveries go inside too.","try_uid":1,"try_text":"Drag a 1-slot item onto a big one."}] if n == "morning-3" else [
			{"what":"lining","name":"Boost part","who":"倒倒","line":"Fit a part to give an item a new trick.","try_uid":0,"try_text":"Buy a boost part and drag it onto an item."},
			{"what":"fam5","name":"Fishing","who":"","line":"Shops now sell Fishing items.","try_uid":0,"try_text":"","fam":"捞",
				"show":[{"id":"loushao","name":"Diving Helmet","cells":2,"tier":0},{"id":"chaowang","name":"Fishing Net","cells":1,"tier":0}]}]}
		return v
	if n == "terms-met":
		var notes := preload("res://src/view/common/term_notes.gd")
		notes.reset()
		notes.mark_seen({"id":"a","terms":["快进","泥巴","固定","圆球","挡板","内侧"]})
		notes.mark_seen({"id":"b","terms":["触发","减速","桶","木板","倍数"]})
		return data("pause")
	if n in ["pause-terms","words-long","words-far","seen-terms","words-new1","words-new2","words-new3"]:
		# 这几张看的是「全部」那一版：前面的样例画过词脚注，碰到过的词会把列表缩短。
		preload("res://src/view/common/term_notes.gd").reset()
		return data("pause") if n != "seen-terms" else data("seen")
	if n.begins_with("bag-marks"):
		# 细线条的新图（弹弓）在背包小格里带三个强化、一个缺陷：角标不许压住两成以上
		var v: Dictionary = data("shop")
		var pick := n.get_slice("-",2) if n.count("-") >= 2 else "chenggan"   # bag-marks-qiaogun：换成别的物品
		var c: Dictionary = RunCards.card({"uid":91,"id":pick,"tier":3,"cell":0,"dents":["yan","jian","ji"]})
		c["flaw"] = {"n":1,"name":"One use","clause":"Triggers once per fight.","off":""}
		v.bag.items = [c]
		return v
	if n.begins_with("real-"):
		return load("res://tests/view/screens/real.gd").call("page",n)
	if n.begins_with("bond") or n.begins_with("dent-") or n.begins_with("quest") or n in ["flaw","marks"]:
		return second(n)
	if n.begins_with("actual") or n.begins_with("diff-"):
		return live_data(n)
	if n in ["parts-note","terms-foe","terms-shop"]:
		return terms_example(n)
	if n == "loan":
		var page: Dictionary = data("rack")
		page.shelf.items[0].tonight_only = true
		page.bag.items[0].tonight_only = true
		return page
	if n == "rack-full":
		return full_rack()
	if n == "rack-eight":
		return eighth()
	if n in ["leverage","seam","arms","trick"]:
		return leverage(n)
	return special(n)

static func special(n: String) -> Dictionary:
	if n.begins_with("news-"):
		var v: Dictionary = data(n.trim_prefix("news-"))
		v.top["news"] = NEWS.duplicate(true)
		return v
	if n == "event-deliver":
		var v: Dictionary = data("event-reply")
		v.quests = data("quest-map").quests
		v.body.reply = {"who":"浅浅","text":"You brought it? I thought you'd forgotten!"}
		v.body.reply_more = [{"who":"浅浅","text":"It opens the bag and counts the nails. It looks up at six."},
			{"who":"","aside":"It tucks the nails inside and pats the bag twice."}]
		v.body.gain = "Got 6 coins. Bench is empty."
		return v
	if n in ["tip-shelf","tip-side","bench-loose"]:
		return icon_sample("shop-icons")
	if n == "tip-seen":
		return icon_sample("seen-parts")
	if n in ["seen-marks","seen-parts","shop-icons","plank-icons","bench-icons","read-icons"]:
		return icon_sample(n)
	if n in ["choices-real1","choices-real2"]:
		return real_choices(n)
	if n in ["shop-mixed","seen-full","shop-tags"]:
		return mixed_art(n)
	if n == "shop-sold":
		# 第五轮 4：一件买走了、几件买不起
		var sold: Dictionary = data("shop")
		sold.top.money = 4
		sold.top.spendable = 4
		sold.body.goods[1].sold = true
		return sold
	if n == "shop-sale":
		var v: Dictionary = data("shop")
		v.top.money = 0
		v.top.spendable = 0
		v.body.goods[0].list_price = int(v.body.goods[0].price)+3
		v.body.reroll = 0
		v.body.reroll_list = 1
		v.body.reroll_ok = true
		v.body.reroll_why = ""
		v.shelf.items[0].sell_note = "You get Wooden Egg back."
		return v
	if n in ["end-bag","end-next"]:
		var v: Dictionary = data("end")
		var bag: Array = v.bag.items
		v.shelf.items = []
		v.body.pick = []
		for i: int in bag.size():
			v.body.pick.append({"i":i,"uid":int(bag[i].uid),"name":str(bag[i].name)})
		if n == "end-next":
			v.can = ["next"]
		return v
	if n == "talk-all":
		return data("event-long")
	if n == "event-now":
		var v: Dictionary = data("event-reply")
		v.top["news"] = [{"who":"","text":"Salt Jar, level 1, tonight only","kind":"now"},{"who":"倒倒","text":"Here are the six coins I owe you.","kind":"later"}]
		return v
	if n in ["event-aside","event-line"]:
		var v: Dictionary = data("event-reply")
		var file := "res://data/story/scenes/day1_filler.json"
		var scene: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(file))
		v.body.reply = scene.choices[1 if n == "event-aside" else 2].reply
		return v
	if n.begins_with("edge-"):
		return edge_sample(n)
	if n.begins_with("way-"):
		var v: Dictionary = data("map")
		v.body.options[0].place = ["晒场","当中","水口","板缝","封口家"][int(n.get_slice("-",1))]
		return v
	if n.begins_with("place-") or n.begins_with("resident-"):
		return landscape(n)
	if n.begins_with("g"):
		return tutorial({"guide":"g03","guide-path":"g01","guide-shop":"g02","guide-event":"g11"}.get(n,n))
	if n == "pause-shop":
		return {"phase":"pause","body":{"overlay":true}}
	if n in ["title","title-save","pause","settings"]:
		return {"phase":n.get_slice("-",0),"body":{"has_save":n=="title-save","overlay":false}}
	if n.begins_with("seen"):
		var cards: Array = data("rack-past").shelf.items+data("rack-past").bag.items+data("shop").shelf.items
		cards[1].seen = false
		var unique: Dictionary = {}
		for c: Dictionary in cards:
			if not unique.has(c.id):
				unique[c.id] = c
		cards = unique.values()
		var quotes: Array = ["One bag to the Waterside in three days.","Please do not lift."]
		if n == "seen-more":
			quotes += ["Same as ever.","That box on Main Street isn't mine. Don't ask where it came from.",
				"Two lids. Good. Leave them on.","Please don't open it in front of me.","Someone heard a noise last night. There was no noise.","If you heard it, please sign here."]
		var people: Array = [{"name":"封口","lines":quotes}]
		return {"phase":"seen","body":{"items":cards,"people":people,"past":[data("rack-past").body.foe]}}
	return variant(n)

static func terms_example(n: String) -> Dictionary:
	var v: Dictionary = data("shop" if n == "terms-shop" else "rack")
	var card: Dictionary = v.body.goods[0].card if n == "terms-shop" else v.shelf.items[0]
	if n == "terms-foe":
		card = v.body.foe.shelf[0]
	card.terms = ["倍数","正对面","Part"]
	if n == "parts-note":
		card.patched = {"mouth":{"name":"Unfreeze","text":"Start the timer again."},"bottom":null,
			"lining":{"name":"Lining","text":"Keep one extra perk when merging."}}
		card.belly = {"name":"Red Bag","kind":"托付","left":1,"text":"Every 3s: the item on the right skips ahead 0.5s."}
	return v

static func second(n: String) -> Dictionary:
	if n.begins_with("bond"):
		var night: Dictionary = data("night-long")   # 结搭档要架上至少三件；真局导出的 night 只有两件
		night.can.append("acquaint")
		night.body.acquaint = []
		var records: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/systems/dents.json"))
		for i: int in 2:
			var a: Dictionary = night.shelf.items[i]
			var b: Dictionary = night.shelf.items[i+1]
			night.body.acquaint.append({"i":i,"a":a.uid,"b":b.uid,"names":[a.name,b.name],"dent":records[-2+i]})
		return night
	if n.begins_with("dent-"):
		return dent_pick()
	if n in ["flaw","marks"]:
		var shop: Dictionary = data("shop-dao")
		shop.top.money = 12
		shop.body.service.strip_flaw = {"price":6,"ok":true,"why":""}
		var flaw := {"n":1,"name":"One use","clause":"Triggers once per fight.","off":"After: triggers every time at 50% power."}
		shop.shelf.items[1].flaw = flaw
		shop.body.goods[2].card.flaw = flaw
		for i: int in 3:
			shop.shelf.items[i].mouth_state = ["糊","盖","敞"][i]
		return shop
	var place: Dictionary = data("map")
	place.quests = [{"uid":1,"want":"隔代","from":"一堆","name":"Bag of 18 Beans","nights_left":2,
		"text":"Split each piece between all 3 zones.","gain":"9 coins and a perk","ready":true}]
	var route: Dictionary = place.body.options[1]
	route.merge({"kind":"事","name":"Deliver the Bag of 18 Beans","who":"隔代","line":"Boxes are waiting for their beans.","reward":"Deliver for 7 coins"},true)
	if n == "quest-more":
		place.quests.append({"uid":3,"want":"响得很","from":"一肚子","name":"Bag of Long Nails","nights_left":0,
			"text":"Both sides hear it trigger.","gain":"11 coins and a perk","ready":true})
	if n == "quest-bag":
		place.quests[0].want = "挨个儿"
		place.bag.items = [place.shelf.items.pop_front()]
		place.bag.items[0].cell = 0
	return place

static func dent_pick() -> Dictionary:
	var scene: Dictionary = data("pick")
	var records: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/systems/dents.json"))
	scene.shelf.items[0].dents = [records[0],records[1],records[3]]
	scene.body = {"ask":"Wooden Egg has 3 perks. Replace one with Wall or skip.","kind":"dent","options":[],"skip":false}
	for d: Dictionary in scene.shelf.items[0].dents:
		scene.body.options.append({"i":scene.body.options.size(),"uid":0,"id":d.id,"name":d.name,"ok":true,"why":""})
	scene.body.options.append({"i":3,"uid":0,"id":"skip","name":"Skip","ok":true,"why":""})
	return scene

static func live_data(n: String) -> Dictionary:
	var base: String = {"diff-merge":"dents","diff-swap":"swap","diff-good-full":"shop-long","diff-lining":"dao","diff-mouth":"swap","diff-twin":"dents"}.get(n,"nest")
	var v: Dictionary = data("rack" if n.begins_with("actual") else base)
	var c: Dictionary = v.shelf.items[0]
	v.shelf.live = [{"id":c.id,"cell":c.cell,"lines":[effect("落圆 137")],"n":137,"plank":false}]
	if n.begins_with("actual"):
		var foe: Dictionary = v.body.foe.shelf[0]
		v.body.foe.live = [{"id":foe.id,"cell":foe.cell,"lines":[effect("落方 126")],"n":126,"plank":false}]
	else:
		v.preview = test_preview.bind(n)
	return v

## 早先样例用「落圆 137」这种短写法；现在卡上是整句（15），这里照引擎的说法拼成一句，数不变。
static func effect(text: String) -> Dictionary:
	var verb: String = text.get_slice(" ",0)
	var n: String = text.get_slice(" ",1)
	var said: String = {"落圆":"Every 3s: drop a %s ball.","落方":"Every 4s: drop a %s block.",
		"灌水":"Every 4s: the item on the right skips ahead %ss.","顶气":"Every 5s: add a %s bubble under their side."}.get(verb,"Every 3s: %s.") % n
	return {"on":said,"do":"","to":"","limit":""}

static func test_preview(action: Dictionary, n: String) -> Dictionary:
	if action["do"] == "merge" and n not in ["diff-merge","diff-twin"]:
		return {"ok":false,"error":"These items don't match."}
	if n == "diff-good-full":
		return {"ok":false,"error":"Shelf and bag are full."}
	if n == "diff-skip":
		return {"ok":false,"error":"Empty it first."}
	var picked: Array = {"diff-merge":[0,"danzhu"],"diff-swap":[2,"gundan"],"diff-lining":[1,"menkan"]}.get(n,[3,"lengbandeng"])
	var before: Array = [effect("落圆 137"),effect("灌水 10"),effect("顶气 13")]
	var after: Array = [effect("落圆 182"),effect("灌水 10"),effect("顶气 16")]
	var entries: Array = [{"id":picked[1],"cell":picked[0],"plank":false,"now":{"n":137,"lines":before},"after":{"n":182,"lines":after}}]
	if n in ["diff-merge","diff-twin"]:
		entries[0].where = "bag"
		entries[0].id = "danzhu"
		entries[0].cell = 0
	if n in ["diff-nest","diff-next"]:
		entries.append({"cell":1,"id":"gundan","now":{"n":137,"lines":[before[0]]},"after":null})
	if action["do"] == "buy":
		var stock: Dictionary = data("nest").body.goods[action.i].card
		entries = [{"cell":6,"id":stock.id,"now":null,"after":{"n":182,"lines":after}}]
	elif action["do"] == "move":
		entries = [{"cell":action.cell,"id":"gundan","now":null,"after":{"n":182,"lines":after}}]
	var drops: Array = ["Bent Spout"] if action.get("slot") == "mouth" else []
	var balance: int = {"diff-good":3,"diff-sale":12,"diff-merge":37,"diff-twin":37,
		"diff-swap":9,"diff-mouth":9,"diff-lining":9}.get(n,10)
	return {"ok":true,"error":"","cards":entries,"money":balance,"drops":drops}

static func leverage(n: String) -> Dictionary:
	var money: Dictionary = data("rack-past" if n == "arms" else ("rack" if n == "trick" else "shop"))
	if n == "trick":
		var longest: Dictionary = {"trick":""}
		for row: Dictionary in tricks():
			if row.trick.length() > longest.trick.length():
				longest = row
		with_trick(money,longest)
	money.top.money = 9
	money.top.spendable = 9
	money.top.money_pressure = 36
	money.top.high = 2
	if n == "arms":
		money.top.arms = [2,2,2]
	return money

static func full_rack() -> Dictionary:
	var v: Dictionary = data("trick")
	v.top.arms = [2,2,2]
	var ids := ["zhutongdaodouzi","danzhu","chuancuoxie","gundan","louqiqiu","zaopensai","jiumingdaocao","zhugong","qianxiazi"]
	var names := ["Grapes","Marbles","Wrong Shoes","Wooden Egg","Leaky Ball","Horseshoe","Last Straw","Bow","Pearl Necklace"]
	var cards: Array = []
	for i: int in names.size():
		var card: Dictionary = v.body.foe.shelf[1].duplicate(true)
		card.name = names[i]
		card.id = ids[i]
		card.cell = i+1
		card.cells = 1
		cards.append(card)
	v.body.foe.shelf = cards
	return v

static func eighth() -> Dictionary:
	var v: Dictionary = data("rack")
	var foes: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/foes/d8.json"))
	with_trick(v,foes[2])
	v.top.money_pressure = 40
	v.top.money = 10
	v.body.foe.origin = "Lives at the Bottom."
	v.body.warn = ["First trigger around 3s.","4 items drop balls.","Break 4 nails first."]
	v.body.need_diff = 1150
	v.body.nails = 4
	v.top.last_night = true
	v.body.foe.who = "封口"
	v.body.deliver = [{"uid":int(v.shelf.items[0].uid),"quest":"heli","name":"Gift","to":"封口"}]
	v.can.append("deliver")
	v.quests = [{"id":"heli","uid":int(v.shelf.items[0].uid),"name":"Gift","from":"隔代","want":"封口",
		"due_text":"Due today","gain_text":"Deliver for 12 coins","text":"A gift for Jar","nights_left":0,"ready":true}]
	return v

static func tricks() -> Array:
	var rows: Array = []
	for day: int in range(1,9):
		var file: String = "res://data/foes/d%d.json" % day
		var people: Array = JSON.parse_string(FileAccess.get_file_as_string(file))
		for foe: Dictionary in people:
			if foe.get("trick","") != "":
				rows.append(foe)
	return rows

static func with_trick(data_view: Dictionary, foe: Dictionary) -> void:
	data_view.top.day = foe.day
	data_view.top.tonight.name = foe.who
	data_view.body.foe.name = foe.who
	data_view.body.foe.trick = foe.trick
	data_view.body.foe.line = foe.line

static func edge_sample(n: String) -> Dictionary:
	var meta: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/art/characters/meta.json"))
	var result: Dictionary = data("event-long" if n == "edge-late" else "event")
	result.body.place = "当中"
	result.body.who = ""
	if n in ["edge-empty","edge-late"]:
		return result
	var folder: String = n.get_slice("-",1)
	result.body.who = meta.names.find_key(folder)
	result.body.pose = n.get_slice("-",2)
	return result

static func landscape(n: String) -> Dictionary:
	var meta: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/art/characters/meta.json"))
	var i: int = int(n.get_slice("-",1))
	var view: Dictionary = data("event")
	view.body.place = ["晒场","当中","水口","板缝","封口家"][i%5]
	view.body.who = meta.names.keys()[i%meta.names.size()]
	view.top.sky = 0.15 if i%10 < 5 else 0.95
	view.body.pose = ["idle","eager","upset","lie","farewell"][i%5] if n.begins_with("place-") else "平常"
	if n.begins_with("place-"):
		view.body.who = meta.names.keys()[i%5]
	return view

## 样例是早先导出的，卡上只有旧写法的 lines。卡面现在照引擎的整句（says）排，
## 这里按 id、等级向引擎要一份 says 补上（架子、uid 都不动，写死这些的测试照旧）。
static func engine_says(node: Variant) -> void:
	if node is Array:
		for v: Variant in node:
			engine_says(v)
	elif node is Dictionary:
		if node.has("id") and node.has("tier") and node.has("lines") and not (node.get("says") is Array and not node.says.is_empty()) \
				and not RunData.item(str(node.id)).is_empty():
			var said: Dictionary = RunCards.phrase_card({"id":str(node.id),"tier":int(node.tier)})
			node.says = said.get("says",[])
			node.name = str(RunData.item(str(node.id)).get("name",node.get("name","")))
			if node.get("star") is Dictionary:
				var sl: Dictionary = PhraseStar.star_line(str(node.id),int(node.tier))
				if str(sl.get("text","")) != "":
					node.star.text = str(sl.text)
		for v: Variant in node.values():
			engine_says(v)

## 架上的实算行（live）只带旧的 lines，界面会拿它盖掉卡上的 says；照同一件的 says 补上。
static func live_says(shelf: Variant) -> void:
	if not shelf is Dictionary or not shelf.get("live") is Array:
		return
	for row: Variant in shelf.live:
		if not row is Dictionary or row.has("says"):
			continue
		var items: Variant = shelf.get("items",shelf.get("shelf",[]))   # 对手（foe）的物品在 shelf 里
		for c: Variant in (items if items is Array else []):
			if c is Dictionary and str(c.get("id","")) == str(row.get("id","")) and int(c.get("cell",-1)) == int(row.get("cell",-2)):
				row.says = c.get("says",[])

static func fixture(name: String) -> Dictionary:
	var file: String = FIXTURES+name+".json"
	var view: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(file))
	# 真局导出的样例带着那一刻的清早一屏和后续台词；样例只看页面本身，要台词的样例自己加。
	if view.get("top") is Dictionary:
		view.top.erase("morning")
		view.top.erase("news")
		# 真局每一页都给「剩余金币开局加多少重量」（RunLive.money_pressure），手写的样例照同一条规则补上
		if not view.top.has("money_pressure") and view.top.has("money"):
			var r: Dictionary = RunData.rules()
			view.top["money_pressure"] = mini(int(view.top.money),int(r.get("money_max",20)))*int(r.get("money_w",4))
	engine_says(view)
	live_says(view.get("shelf"))
	if view.get("body") is Dictionary:
		live_says(view.body.get("foe"))
	if view.get("phase") == "plank":
		plank_words(view)
	if view.get("phase") == "rack" and view.get("body") is Dictionary and not view.body.has("need_text"):
		view.body.need_text = "Be 120 heavier to fill tonight. Less as water rises."   # 骨架 17 起给的那句，数是示意
	for c: Dictionary in view.get("shelf",{}).get("items",[])+view.get("bag",{}).get("items",[]):
		if c.get("belly") is Dictionary and c.belly.get("kind","空") == "空":
			c.belly = null
		c.partners = c.get("partners",[])
		for k: String in ["mouth","bottom","lining"]:
			var part: Variant = c.get("patched",{}).get(k)
			if part is String:
				c.patched[k] = null if part == "" else {"name":part,"text":""}
	if name == "shop-long":
		view.bag.items[0].partners = [22]
		view.bag.items[1].partners = [21]
	if name == "handle" and view.phase != "handle":
		view = unlocked_bends()
	return view

static func variant(n: String) -> Dictionary:
	var view: Dictionary = fixture(SOURCE.get(n,n))
	match n:
		"spendable":
			view.top.spendable = 0
			view.body.reroll_ok = false
			view.body.reroll_why = "Not enough coins."
		"shop-first":
			view.body.erase("parts")
			view.body.erase("service")
		"lining-only":
			view.body.parts = [view.body.parts[2]]
			view.body.service = {"lining":{"price":2,"ok":true,"why":""}}
			view.can.erase("scrap")
		"lay","aim","lay-block","relocate","topple","topple-aim":
			manual_plank(view,n)
		"pick-later":
			extra_choices(view)
		"choices-marks","choices-marks-two","choices","event":
			signed_marks(view,n)   # 样张也用新写法（每条带＋／－），免得拿旧的「会影响之后的剧情」看走眼
		"event-narration":
			# 旁白以后会长到三句（七十来个字）：对白区放得下，字号不缩（假数据，等剧情线的到了对上）
			var said := "The rain taps on the plank like someone counting underneath it. The water has reached the second mark. A voice calls out in the distance. Nobody answers."
			view.body.reply = {"who":"","text":said,"aside":said}
		"night-crowded":
			for i: int in 8:
				view.body.events.append("Bench and Mouse Trap spent 3 nights together.")
		"event-shelf":
			# 事件里也能整理架子（17：骨架 event 的 can 带上整理那几样）
			view.can = ["choose","move","arrange","bag","sell"]
		"end-later":
			# 架子最多九件，一排放得下；这里故意多给几件，看翻页。
			for k: int in 5:
				var extra: Dictionary = view.body.pick[k].duplicate(true)
				extra.i = view.body.pick.size()
				view.body.pick.append(extra)
		"end-choose":
			view.body.choices = [{"i":0,"kind":"今晚我来","text":"Under the planks"},{"i":1,"kind":"平","text":"The lid"}]
			view.can = ["choose","pick"]
		"end-flat","end-below","end-stay","end-moved","end-settle","end-grain":
			ending(view,n)
		"end-account","end-account-short":
			end_account(view,n == "end-account")
		"handle-all","handle-no-rank","handle-open":
			bends(view,n)
		"organize","fork","blocked","held","nest","neighbor","drop-swap":
			fill_shelf(view,n)
		"drop-note":
			# 第七轮试玩二：小件拖到大件上放不进去，悬停就说原因（预览照骨架的真话回）
			fill_shelf(view,n)
			view["preview"] = func(a: Dictionary) -> Dictionary:
				return {"ok":false,"error":"Wooden Egg has a part. It won't fit inside."} if str(a.get("do","")) == "nest" else {"ok":true}
		"drawer":
			# 第七轮试玩三：抽屉卡头写「里面不能放物品」
			view.body.goods[0].card = RunCards.card({"id":"chouti","tier":0,"uid":91})
		"bench":
			# 第六轮试玩一 6：挑了「今晚不上场」的那件，架上变灰、写「今晚歇着」
			fill_shelf(view,n)
			view.shelf.items[1].bench = true
		"map-last":
			# 第六轮试玩二 9：最后一步还摆着只开到今天的事
			view.top.step = 3
			for o: Dictionary in view.body.options:
				if str(o.get("kind","")) == "事":
					o["last"] = "Today only"
		"last-night":
			# 第六轮试玩一 1：第八天顶栏不再写「还能输 3 次」
			view.top.day = 8
			view.top.last_night = true
		"swap","install","part-held":
			swap_preview(view)
		"dents":
			add_marks(view)
		"spares":
			with_spare(view)
		"dao","dao-flaw","dao-parts","dao-lining","spares-tag":
			dao(view)   # spares-tag：第七轮试玩，背包上面「配件 N」不压提手
		"tonight":
			view.top.tonight = data("rack").body.foe
		"take":
			view.can.append_array(["nest","take_out"])
		"unflaw","loose":
			view.top.money = 12
			view.body.service.unflaw = {"price":6,"ok":true,"why":"",
				"options":[{"uid":11,"name":"Mouse Trap","card":view.shelf.items[0],"text":"Triggers once per fight."}],
				"people":[{"name":"浅浅","id":"qian","text":"One job per visit"}]}
	return view

static func with_spare(view: Dictionary) -> void:
	view.can.append("swap_part")
	view.bag.loose = data("shop-dao").body.parts
	var after: Dictionary = view.shelf.items[0].duplicate(true)
	after.lines[0] = effect("落圆 8")
	after.erase("says")
	view.bag.loose[0].previews = [{"uid":1,"card":after}]

static func extra_choices(view: Dictionary) -> void:
	for c: Dictionary in data("end").shelf.items.slice(4):
		view.body.options.append({"i":view.body.options.size(),"name":c.name,"card":c,"ok":true,"why":""})

## 木板的名字和说明照引擎现在的说法（样例是早先导出的，木板换过名字）。
static func plank_words(view: Dictionary) -> void:
	var table: Dictionary = SysData.db().get("planks",{})
	var day: int = int(view.get("top",{}).get("day",1))
	for k: String in ["options","spare","laid"]:
		for p: Variant in view.body.get(k,[]):
			if p is Dictionary and table.has(str(p.get("id",""))):
				p.name = str(table[str(p.id)].get("name",p.id))
				p.text = SysText.plank_text(str(p.id),day)

static func manual_plank(view: Dictionary, n: String) -> void:
	view.can = ["lay","leave"]
	view.body.laid = [{"id":"dingban","name":"","seg":1},{"id":"tuban","name":"","seg":1},
		{"id":"kaimenban","name":"","seg":3}]
	view.body.options[0].segs = [1,2,3]
	view.body.options[1].segs = [2]
	view.body.options[2].segments = [{"seg":1,"ok":false,"why":"This zone is full."},{"seg":2,"ok":true},
		{"seg":3,"ok":false,"why":"Middle only"}]
	view.body.options[0].seg_why = {"1":"Full. Replace a plank.","2":"","3":""}
	if n == "relocate":
		view.body.laid[0] = view.body.options[0].duplicate(true)
		view.body.laid[0].seg = 1
		view.body.spare = [{"i":0,"id":"dingban","name":"","text":"","segs":[2,3]}]
		view.body.options = []
	plank_words(view)

# 首局样例已跳过弯法，按真实功能表组装第三局可见的选择页。
static func unlocked_bends() -> Dictionary:
	var opts: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/systems/handles.json"))
	var ranks: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/run/ranks.json"))
	for i: int in opts.size():
		opts[i].i = i
		opts[i].locked = i > 0
	for row: Dictionary in ranks:
		row.locked = row.rank > 0
	return {"phase":"handle","body":{"rank":0,"rank_max":ranks.size()-1,"ranks":ranks,"options":opts},
		"can":["pick","choose"]}

static func bends(view: Dictionary, n: String) -> void:
	# 说明照 data/systems/handles.json（15 号文档改好的），不再用旧写法覆盖。
	for i: int in view.body.options.size():
		var choice: Dictionary = view.body.options[i]
		choice.locked = n == "handle-open" and i >= 2
	view.body.ranks[1].locked = false
	if n == "handle-no-rank":
		view.body.erase("rank")
		view.body.erase("rank_max")
		view.can.erase("pick")

static func fill_shelf(view: Dictionary, n: String) -> void:
	var full: Dictionary = data("night-first")
	view.shelf = full.shelf
	view.bag = full.bag
	view.can.append_array(["nest","take_out"])
	if n == "fork":
		other_paths(view)
	elif n == "neighbor":
		view.shelf.items[0].lines = [{"on":"Every 4s: the item on the left skips ahead 2s.","do":"","to":"","limit":""}]
		view.shelf.items[0].erase("says")

static func add_marks(view: Dictionary) -> void:
	var marks: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/systems/dents.json"))
	for card: Dictionary in view.shelf.items+view.bag.items:
		if int(card.uid) in [21,22]:
			card.dents = marks.slice(0,3) if card.uid == 21 else marks.slice(3,6)

static func dao(view: Dictionary) -> void:
	view.top.money = 14
	view.body.service = {}
	view.bag.loose = view.body.parts.duplicate(true)
	view.bag.loose_max = 6
	view.can.append("unflaw")
	for key: String in ["swap","scrap","strip_flaw","lining"]:
		view.body.service[key] = {"price":3,"ok":true,"why":""}
	for i: int in view.body.parts.size():
		view.body.parts[i].i = i
		view.body.parts[i].sold = i == 2

static func swap_preview(view: Dictionary) -> void:
	view.top.money = 12
	var card: Dictionary = view.shelf.items[1].duplicate(true)
	card.lines[0] = effect("落圆 55")
	card.erase("says")
	view.body.service.swap.previews = [{"uid":12,"slot":"mouth","from":11,"card":card,"why":""}]

static func ending(view: Dictionary, n: String) -> void:
	var ids := {"end-flat":"flat","end-below":"tonight","end-stay":"household","end-moved":"moved",
		"end-settle":"settle","end-grain":"flat_last"}
	var file: String = "res://data/story/scenes/ending_"+str(ids[n])+".json"
	var e: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(file))
	view.body.kind = e.title if n != "end-grain" else "平"
	view.body.stage = e.frames[0]
	if n == "end-settle":
		view.body.stats = {"nights_won":1,"nights_lost":7,"money_spent":54,"delivered":1}
	else:
		view.body.stats = {"nights_won":8,"nights_lost":0,"money_spent":999,"delivered":12}
	view.body.lines = []
	for frame: String in e.frames.slice(1):
		view.body.lines.append({"who":"","text":frame})
	view.body.lines.append_array(e.get("lines",[]))
	view.body.lines.append(e.last)

## 收场页主按钮下面的账最满的样子：开了新难度、解锁了两种开局、线索最长。12-28 出包时真局里最后一行压到进度条，样例里没有这一页。
static func end_account(view: Dictionary, full: bool) -> void:
	ending(view,"end-settle")
	view.body.stats = {"nights_won":6,"nights_lost":2,"money_spent":1010,"delivered":12}
	view.body.next = {"endings_seen":1,"endings_all":5,"items_seen":299,"items_all":324,
		"hint":{"who":"Stone Post","text":"Keep something long enough and it starts to feel like yours. Don't tell anyone."},
		"unlocked_now":["Merge"],"unlocks":[{"name":"No rolling","left":"14 more nights","have":6,"need":20}]}
	if full:
		var ranks: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/run/ranks.json"))
		var longest: Dictionary = ranks[0]
		for r: Dictionary in ranks:
			if str(r.text).length() > str(longest.text).length():
				longest = r
		view.body.next.merge({"rank":int(longest.rank),"rank_max":7,"rank_text":longest.text})
		view.body.next.unlocked_now = ["Merge","Two parts"]

static func other_paths(view: Dictionary) -> void:
	var scene: Dictionary = data("event").body
	var fight: Dictionary = data("wild").body.options[0]
	view.body.options[1] = {"i":1,"kind":"事","place":"晒场","name":scene.title,
		"who":scene.who,"line":scene.stage,"reward":"An item"}
	view.body.options[2] = {"i":2,"kind":"小板","place":"板缝","name":fight.name,"who":fight.name,
		"line":fight.line,"loot":fight.loot,"money":fight.money,"reward":"Win %d coins" % fight.money}

static func actions(n: String) -> Array:
	if READING.has(n):
		var base: Array = actions(READING[n][0]).duplicate()
		base.append("@"+READING[n][1])
		return base
	if n.begins_with("real-"):
		return load("res://tests/view/screens/real.gd").get("steps")
	match n:
		"fork-last":
			return ["path1"]
		"fork-roadside":
			return ["path2"]
		"actual":
			return ["@own1"]
		"actual-foe":
			return ["@foe0"]
		"diff-good","diff-good-full":
			return ["@good0"]
		"diff-aim":
			return ["own1","@cell7"]
		"diff-mouth":
			return ["service","swap","@mouth"]
		"diff-hover":
			return ["own1","@own3"]
		"drop-swap":
			return ["own5","@own2"]
		"drop-note":
			return ["own1","@own3"]
		"drawer":
			return ["good0"]
		"sell-drag":
			return ["~own1","@sell_zone"]   # 第六轮试玩二 3：拖着自己的物品停在货架上，整片写「放这里卖掉」   # 背包里的弹珠拖到架上的捕鼠夹上：一样大，松手直接换位置
		"diff-twin":
			return ["own21","@own22"]
		"diff-sale":
			return ["own1","@sell"]
		"diff-swap":
			return ["service","swap","mouth","install"]
		"diff-lining":
			return ["spares","spare_prev"]
		"diff-merge":
			return ["own21","own22"]
		"diff-nest","diff-skip":
			return ["own1","own3"]
		"diff-next":
			return ["own1","own3","change_next"]
	return other_actions(n)

static func other_actions(n: String) -> Array:
	match n:
		"event-shelf":
			return ["rack"]
		"bond-detail":
			return ["bond"]
		"bond-next":
			return ["bond","pair_next"]
		"quest":
			return ["quests"]
		"quest-more":
			return ["quests","quest_next"]
		"flaw":
			return ["service","unflaw"]
		"dent-pass":
			return ["@pick3"]
		"seam":
			return ["~good4","@cell3"]
		"aim":
			return ["plank0","@seg2"]
		"topple":
			return ["plank0","seg1","@replace1"]
		"topple-aim":
			return ["plank0","@seg1"]
		"lay-block":
			return ["plank2","seg1"]
		"relocate":
			return ["plank0","@seg3"]
		"handle-all":
			return ["handle4"]
		"end-later":
			return ["flip"]
		"pick-later":
			return ["more"]
		"shop-lift":
			return ["~good2","@cell2"]
		"twin":
			return ["own21","@own22"]
		"neighbor":
			return ["own1","@cell6"]
		"pause-terms":
			return ["terms"]
		"terms-met":
			return ["terms"]
		"seen-marks":
			return ["tab4"]
		"tip-shelf":
			return ["^2"]
		"bench-loose":
			return ["spares"]
		"tip-side":
			return ["@good1","^9"]
		"tip-seen":
			return ["tab4","family1","^4"]
		"seen-parts":
			return ["tab4","family1"]
		"bench-icons":
			return ["service"]
		"seen-terms":
			return ["tab3","@word_桶"]
		"words-long":
			return ["terms","@word_重量"]
		"map-third":
			return ["path2"]   # 第五轮 1：选着 3 号
		"words-new1":
			return ["terms","wgroup_块","?word_削掉"]   # 引擎 e6cce16b 以后补画的小图：块那一组往后翻到为止（差不多重、削掉、吃掉、掉水）
		"words-new2":
			return ["terms","wgroup_动作","?word_快进过头"]   # 动作那一组往后翻到为止（快进过头、白白浪费、提前触发、复制）
		"words-new3":
			return ["terms","wgroup_位置","?word_倍数"]   # 位置那一组往后翻到为止（倍数、放）
		"words-far":
			return ["terms","?word_外侧"]
		"seen-more":
			return ["tab1","later"]
		"seen-people":
			return ["tab1"]
		"seen-past":
			return ["tab2"]
		"choices","choices-long","choices-marks","choices-marks-two","choices-real1","choices-real2","guide-event":
			return ["all"]   # 第七轮试玩：跳过对话直接到选项
		"talk-all":
			return ["all"]
	return shelf_actions(n)

static func shelf_actions(n: String) -> Array:
	match n:
		"service":
			return ["service"]
		"swap":
			return ["service","swap"]
		"spares":
			return ["spares"]
		"scrap":
			return ["own11","scrap"]
		"install":
			return ["service","swap","mouth","install"]
		"loose","dao","lining-only":
			return ["service"]
		"dao-lining":
			return ["spares","spare_prev"]
		"dao-flaw":
			return ["service","unflaw"]
		"dao-parts":
			return ["service","scrap"]
		"unflaw":
			return ["service","unflaw"]
		"merge","dents":
			return ["own21","own22"]
		"part-held":
			return ["service","swap","mouth","@install"]
		"nest":
			return ["own1","own3"]
		"take":
			return ["own14"]
		"held":
			return ["own1","@cell7"]
		"blocked":
			return ["own3","cell7"]
		"tonight":
			return ["tonight"]
		"examine":
			return ["@own13"]
	return []

## 新旧图混着：闷壶、秤砣、柴火垛是新图（四级共用画布，四周有空），其余旧图。货卡、背包、图鉴都撑满图框。
const NEW_ART := [["menhu",0],["chengtuo",3],["chaihuoduo",1]]
static func real_card(id: String, tier: int, uid: int = 0, cell: int = 0) -> Dictionary:
	var h: Dictionary = preload("res://src/shell/shell_views.gd").holder(id)
	h.tier = tier
	h.uid = uid
	h.cell = cell
	return RunCards.card(h)

static func mixed_art(n: String) -> Dictionary:
	if n == "seen-full":
		var cards: Array = []
		var fam: String = str(real_card("menhu",0).get("fam",""))
		for id: String in ["menhu","chengtuo"]+RunData.items().keys():
			var c: Dictionary = real_card(id,0)
			if str(c.get("fam","")) == fam and not cards.any(func(x: Dictionary) -> bool: return x.id == c.id):
				c.seen = cards.size() != 7
				cards.append(c)
		return {"phase":"seen","body":{"items":cards.slice(0,18),"people":[],"past":[]}}
	var v: Dictionary = data("shop-long")
	if n == "shop-tags":
		# 卡头本事小标签：玻璃柜 4 级三个本事（放不下一行要折）、乌坛 4 级一个、一件没有本事的
		v.body.goods[0].card = real_card("dadutan",3)
		v.body.goods[1].card = real_card("wutan",3)
		v.body.goods[2].card = real_card("menhu",0)
		return v
	for i: int in NEW_ART.size():
		v.body.goods[i].card = real_card(NEW_ART[i][0],NEW_ART[i][1])
	v.bag.items[1] = real_card("menhu",2,int(v.bag.items[1].uid))
	v.bag.items[3] = real_card("chengtuo",1,int(v.bag.items[3].uid))
	return v

## 事件选项小字分好坏（假数据）：剧情线会在每条前面带「＋」或「－」，好的苔绿、坏的灰紫，好的在前。
## -two：一项好坏各几条，一行放不下折成两行，选项条跟着加高；再压暗一项看原因和小字一起放。
static func signed_marks(view: Dictionary, n: String) -> void:
	var sets: Array = [["- Pay 2 coins","+ Get a doorstop"],["+ Your next rival loses 1 item","(Drip will remember this)"],["- Lose Diving Helmet from the bag"]]
	if n == "choices-marks-two":
		sets = [["- Pay 3 coins","+ Get a jar","- Drip gets upset","+ Nesting items on Day 3","(Find out later)"],["+ Your next rival loses 1 item","(Take a delivery for Flip. Carry it inside a big item.)"],["- Lose Diving Helmet from the bag","+ Get 4 coins"]]
		view.body.choices[2].ok = false
		view.body.choices[2].why = "No Diving Helmet in the bag"
	for i: int in mini(sets.size(),view.body.choices.size()):
		view.body.choices[i].marks = sets[i]

## 真局开出来的事件选项（剧情线带＋－的真小字），长小字要挪到选项文字下面一行。
const REAL_CHOICES := {"choices-real1":["daodao_rope_end",2,"随手二"],"choices-real2":["",3,"按需"]}
static func real_choices(n: String) -> Dictionary:
	var want: Array = REAL_CHOICES[n]
	var census := preload("res://src/run/choice_census.gd")
	var best: Dictionary = {}
	var most := -1
	for sc: Dictionary in RunData.get_all()["scenes"]:
		if want[0] != "" and str(sc.id) != want[0]:
			continue
		if str(sc.id).begins_with("ending_"):
			continue
		var s: Dictionary = census._open(sc,int(want[1]),str(want[2]))
		if s.is_empty():
			continue
		var v: Dictionary = RunFlow.view(s)
		if str(v.get("phase","")) != "event":
			continue
		var length: int = str(v.body.get("choices",[]).map(func(c: Dictionary) -> Array: return c.get("marks",[]))).length()
		if length > most:
			most = length
			best = v
		if want[0] != "":
			break
	return best

## 小图标在白天（木板店、架子、背包、货卡、改装台、配件店、图鉴、说明栏）：用引擎现在的编号，图标都对得上。
static func icon_sample(n: String) -> Dictionary:
	var db: Dictionary = SysData.db()
	var part_ids: Array = db.parts.keys()
	var dent_rows: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/systems/dents.json"))
	if n in ["seen-marks","seen-parts"]:
		var seen := {"planks":db.planks.keys().slice(0,30),"parts":part_ids.slice(0,40)}
		var v: Dictionary = data("seen")
		v.body["marks"] = preload("res://src/shell/seen_marks.gd").book({"seen_marks":seen})
		return v
	if n == "plank-icons":
		var v: Dictionary = data("plank")
		var ids: Array = db.planks.keys()
		for i: int in v.body.options.size():
			var id: String = ids[i*7]
			v.body.options[i].id = id
			v.body.options[i].name = str(db.planks[id].get("name",id))
			v.body.options[i].text = SysText.plank_text(id,2)
			v.body.options[i].segs = RunPlanks.segs_of(id)   # 跟真局一样：能铺哪几段照 segs
		v.body.laid = [{"id":ids[3],"name":str(db.planks[ids[3]].name),"seg":1,"text":SysText.plank_text(ids[3],2)}]
		v.can = ["lay","leave"]
		return v
	# 架子、背包、货卡：几件带强化（一个、三个、五个）、带缺陷、装了配件
	var v: Dictionary = data("shop-dao")
	var marked := func(card: Dictionary, k: int, flaw: int) -> Dictionary:
		var c: Dictionary = card.duplicate(true)
		c.dents = []
		for j: int in k:
			var d: Dictionary = dent_rows[(j*5+k) % dent_rows.size()]
			c.dents.append({"id":d.id,"name":str(d.get("name",d.id)),"text":str(d.get("text",d.get("says","")))})
		if flaw > 0:
			c.flaw = {"n":flaw,"name":"One use","clause":"Triggers once per fight.","off":"Triggers normally after the fix."}
		c.patched = {"mouth":{"id":part_ids[0],"name":str(db.parts[part_ids[0]].name),"text":SysText.part_text(part_ids[0])},
			"bottom":null,"lining":{"id":part_ids[50],"name":str(db.parts[part_ids[50]].name),"text":SysText.part_text(part_ids[50])}}
		return c
	v.shelf.items[0] = marked.call(v.shelf.items[0],1,0)
	v.shelf.items[2] = marked.call(v.shelf.items[2],3,3)
	v.shelf.items[3] = marked.call(v.shelf.items[3],5,0)
	v.bag.items[0] = marked.call(v.bag.items[0],2,1)
	v.body.goods[1].card = marked.call(v.body.goods[1].card,2,2)
	v.body.parts = []
	for j: int in 3:
		var id: String = part_ids[j*20]
		v.body.parts.append({"i":j,"id":id,"name":str(db.parts[id].name),"slot":str(db.parts[id].get("slot","mouth")),
			"text":SysText.part_text(id),"price":3+j,"ok":true,"why":""})
	v.bag.loose = [v.body.parts[1].duplicate()]
	return v
