## 木板、配件、强化、缺陷给玩家看的说明，照游戏里显示的样子导成一个 json（{n}、{pct} 换成算好的数）。
## 给大白话检查和念读用：Godot_console --headless --path . --script res://src/cli/rules_sys_dump.gd [-- --day=2] [-- --out=res://.scratch/sys_text.json] [-- --print]
extends SceneTree


func _init() -> void:
	var day := 2
	var out_path := "res://.scratch/sys_text.json"
	var show := false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--day="):
			day = int(a.substr(6))
		elif a.begins_with("--out="):
			out_path = a.substr(6)
		elif a == "--print":
			show = true
	var db := SysData.db()
	var rows: Array = []
	for id in db.get("planks", {}):
		var p: Dictionary = db["planks"][id]
		rows.append({"kind": "木板", "id": id, "who": p.get("name", ""), "text": SysText.plank_text(id, day, db)})
	for id in db.get("parts", {}):
		var p: Dictionary = db["parts"][id]
		rows.append({"kind": "配件", "id": id, "who": p.get("name", ""), "slot": p.get("slot", ""), "text": SysText.part_text(id, {}, db)})
	for id in db.get("dents", {}):
		var p: Dictionary = db["dents"][id]
		rows.append({"kind": "强化", "id": id, "who": p.get("name", ""), "text": SysText.dent_text(id, db)})
	for n in db.get("flaws", {}):
		var p: Dictionary = db["flaws"][n]
		rows.append({"kind": "缺陷", "id": str(n), "who": p.get("name", ""), "clause": p.get("clause", ""),
			"text": str(p.get("text", p.get("clause", ""))), "text_off": str(p.get("text_off", "")).replace("{pct}", "80%")})
	var f := FileAccess.open(out_path, FileAccess.WRITE)
	f.store_string(JSON.stringify({"rows": rows}, " "))
	if show:
		for r in rows:
			print("%s｜%s｜%s｜%s%s" % [r["kind"], r["id"], r["who"], r["text"], ("｜" + str(r.get("text_off", ""))) if r.has("text_off") else ""])
	print("导出 %d 条到 %s" % [rows.size(), out_path])
	quit(0)
