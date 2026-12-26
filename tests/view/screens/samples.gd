extends RefCounted

const FIXTURES := "res://tests/fixtures/views/"
const SOURCE := {
	"end-choose":"end","end-last":"end","end-flat":"end","end-below":"end","end-stay":"end","guide-shop":"shop","guide-path":"map","guide-event":"event","guide":"map","service":"shop-dao","swap":"shop-dao","install":"shop-dao","loose":"shop-dao","unflaw":"shop-dao",
	"merge":"shop-long","nest":"shop","take":"shop-long","held":"map","tonight":"map","blocked":"shop",
	"examine":"rack-past","choices":"event","choices-long":"event-long"
}
const REST := ["title","title-save","handle","event","event-long","event-reply","choices","choices-long","pick",
	"plank","wild","wild-full","wild-three","end","end-high","end-choose","end-last","end-flat","end-below","end-stay","seen","seen-people","seen-past","settings","pause","guide","guide-path","guide-shop","guide-event"]
const FIRST := ["map","shop","shop-long","shop-dao","rack","rack-past","night","night-first","night-long"]
const EXTRA := ["service","swap","install","loose","unflaw","merge","nest","take","held","tonight","blocked","examine"]

static func data(n: String) -> Dictionary:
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
		return {"phase":"seen","body":{"items":cards,"people":[{"name":"封口","lines":["一包东西。送水口。三天。","……请勿提。"]}],"past":[data("rack-past").body.foe]}}
	var name: String = SOURCE.get(n,n)
	var file: String = FIXTURES+name+".json"
	var view: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(file))
	match n:
		"end-choose","end-last","end-flat","end-below","end-stay":
			view.body.stats = {"nights_won":6,"nights_lost":2,"money_spent":43,"delivered":2,"day":8}
			if n == "end-choose":
				view.body.kind = ""
				view.body.lines = []
				view.body.choices = [{"i":0,"text":"板底下"},{"i":1,"text":"盖子"}]
				view.can = ["choose","pick"]
			else:
				view.body.kind = {"end-last":"动了一下","end-flat":"平","end-below":"今晚我来","end-stay":"本户"}[n]
				view.body.done = true
				view.body.pick = []
				view.can = []
		"guide-shop":
			view.guide = {"text":"点一件，买下来","point":"goods"}
		"guide-path":
			view.guide = {"text":"挑一处去，先去摊子","point":"options"}
		"guide-event":
			view.guide = {"text":"标签写着动哪一处","point":"choices.marks"}
		"guide":
			view.guide = {"text":"把门槛拖到它外头","point":"shelf.item:gundan"}
			view.shelf.items = [view.shelf.items[0]]
			var gate: Dictionary = data("map").shelf.items[1]
			gate.uid = 5
			gate.cell = 0
			view.bag.items = [gate]
			view.shelf.cells = 5
			view.top.day = 1
		"tonight":
			view.top.tonight.shelf = data("rack").body.foe.shelf
		"nest","take":
			view.can.append_array(["nest","take_out"])
		"unflaw","loose":
			view.top.money = 12
			view.body.service.unflaw = {"price":6,"ok":true,"why":"",
				"options":[{"uid":11,"name":"门槛","card":view.shelf.items[0],"text":"每场只响一次"}],
				"people":[{"name":"浅浅","id":"qian","text":"一次见面只肯办一件事"}]}
	return view

static func actions(n: String) -> Array:
	match n:
		"seen-people":
			return ["tab1"]
		"seen-past":
			return ["tab2"]
		"choices","choices-long","guide-event":
			return ["all"]
		"service":
			return ["service"]
		"swap":
			return ["service","swap"]
		"install":
			return ["service","swap","mouth","install"]
		"loose":
			return ["service","part0"]
		"unflaw":
			return ["service","unflaw"]
		"merge":
			return ["own21","own22"]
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
