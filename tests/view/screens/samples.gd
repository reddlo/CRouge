extends RefCounted

const FIXTURES := "res://tests/fixtures/views/"
const SOURCE := {
	"service":"shop-dao","swap":"shop-dao","install":"shop-dao","loose":"shop-dao","unflaw":"shop-dao",
	"merge":"shop-long","nest":"shop","take":"shop-long","held":"map","tonight":"map","blocked":"shop",
	"examine":"rack-past","choices":"event","choices-long":"event-long"
}
const FIRST := ["map","shop","shop-long","shop-dao","rack","rack-past","night","night-first","night-long"]
const EXTRA := ["service","swap","install","loose","unflaw","merge","nest","take","held","tonight","blocked","examine"]

static func data(n: String) -> Dictionary:
	if n in ["title","title-save","pause"]:
		return {"phase":n.get_slice("-",0),"body":{"has_save":n=="title-save","overlay":false}}
	var name: String = SOURCE.get(n,n)
	var file: String = FIXTURES+name+".json"
	var view: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(file))
	match n:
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
		"choices","choices-long":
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
