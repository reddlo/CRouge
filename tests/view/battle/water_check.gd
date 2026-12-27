extends SceneTree
## 审查四 8：画面上的桶数和规则逐拍对得上。随机阵容（一半带停装、多装的物品）打两千场，
## 每拍拿规则的真水量（water_spy）和回放 bucket_at 比，差到 0.05 桶以上算错；画面先满、规则没满另记。
const Battle := preload("res://src/rules/battle.gd")
const CatalogT := preload("res://src/rules/catalog.gd")
const IO := preload("res://src/rules/data_io.gd")
const Spy := preload("res://tests/view/battle/water_spy.gd")
const Replay := preload("res://src/view/battle/battle_replay.gd")
const STOP := ["poluo","huodipiao","jiedou","jiaoni"]
const RUSH := ["jixingzi","pianshi","jiacenggui","jiaoni"]
const GAMES := 2000
const TOLERANCE := 0.05

func _initialize() -> void:
	var cat: RefCounted = CatalogT.default_catalog()
	var ids: Array = cat.items.keys()
	ids.sort()
	var games := 0
	var bad := 0
	var early := 0
	var worst := 0.0
	var example := ""
	var start := Time.get_ticks_msec()
	for k: int in GAMES:
		var rng := RandomNumberGenerator.new()
		rng.seed = 7000+k
		var day := rng.randi_range(2,8)
		var cells: int = [5,6,7,8,9,9,9,9][day-1]
		var me := _lineup(rng,cat,ids,cells,mini(3,day/2),[RUSH[rng.randi()%RUSH.size()]] if k%2 == 0 else [])
		var foe := _lineup(rng,cat,ids,cells,mini(3,day/2),[STOP[rng.randi()%STOP.size()]] if k%2 == 0 else [])
		var opts := {"line":int(RunData.rules()["water_line"][day-1]),"log":true}
		var b := Spy.new()
		if Battle.setup(b,IO.norm(me),IO.norm(foe),opts,cat) != "":
			continue
		b.run_all()
		var log: Array = b.events
		var trace: Array = b.trace
		var per := [b.side_ticks[0],b.side_ticks[1]]
		var need := [b.need[0],b.need[1]]
		b.release()
		var g := Replay.new()
		opts["calls_need"] = need
		opts["day"] = day
		if not g.setup(me,foe,log,{},opts):
			continue
		games += 1
		var idx := -1
		var miss := 0.0
		var ahead := false
		for row: Array in trace:
			var moved := false
			while idx+1 < log.size() and int(log[idx+1].t) <= int(row[0]):
				idx += 1
				moved = true
			if moved:
				g.seek(idx)
			for s: int in 2:
				var truth := float(row[1+s])/float(per[s])
				var shown := g.bucket_at(s,float(row[0]))
				miss = maxf(miss,absf(truth-minf(shown,float(need[s]))))
				if shown >= need[s] and truth < need[s]-0.35:
					ahead = true
		if miss >= TOLERANCE:
			bad += 1
			if miss > worst:
				worst = miss
				example = "种子 %d 第 %d 天 差 %.2f 桶" % [7000+k,day,miss]
		if ahead:
			early += 1
	var text := "%d 场逐拍核对，差 %.2f 桶以上 %d 场，画面先满 %d 场，用时 %d 毫秒 %s" % [games,TOLERANCE,bad,early,Time.get_ticks_msec()-start,example]
	if games >= GAMES*9/10 and bad == 0 and early == 0:
		print("WATER_PASS ",text)
		quit(0)
	else:
		printerr("WATER_FAIL ",text)
		quit(1)

static func _lineup(rng: RandomNumberGenerator, cat: RefCounted, ids: Array, cells: int, tmax: int, want: Array) -> Dictionary:
	var items: Array = []
	var c := 1
	var w := want.duplicate()
	var guard := 0
	while c <= cells and guard < 60:
		guard += 1
		var id: String = w.pop_front() if not w.is_empty() else str(ids[rng.randi()%ids.size()])
		var size := int(cat.items[id]["cells"])
		if c+size-1 > cells:
			continue
		items.append({"id":id,"tier":rng.randi_range(0,tmax),"cell":c})
		c += size
	return {"cells":cells,"money":rng.randi_range(0,20),"items":items,
		"ctx":{"nights":rng.randi_range(0,7),"losses":rng.randi_range(0,2),"delivered":rng.randi_range(0,3),"spent":rng.randi_range(0,16)}}
