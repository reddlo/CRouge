extends SceneTree

const Lineups = preload("res://tools/trailer/lineups.gd")
const Score = preload("res://src/view/battle/battle_score.gd")

func _initialize():
	var table := Lineups.new()
	var casts = Lineups.Rules.IO.load_json("res://tools/trailer/casts.json")
	var out := {}
	for key in casts:
		var m := table.match_data(casts[key])
		var score := Score.new()
		assert(score.build(m.log))
		var rows := []
		for e in m.log:
			if e.k in ["水","压","开场","响","涨"]:
				continue
			rows.append([snappedf(score.hits[e.i],.001),e.k,e.s,e.o,e.n,e.get("d",0),e.get("x",{}).get("how",""),snappedf(score.starts[e.i],.001),e.get("x",{}).get("to","")])
		out[key] = rows
	FileAccess.open(OS.get_cmdline_user_args()[2]+"/events.json",FileAccess.WRITE).store_string(JSON.stringify(out))
	print("PV_OK")
	quit()
