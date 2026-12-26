extends "res://tests/view/screens/smoke.gd"
## 从实际功能表取每一条说明，大字号下在摊子、散件工作台和板材选择页逐条排版。
var failed: int

func run() -> void:
	var boards: Array = table("planks")
	var parts: Array = table("parts")
	var handles: Array = table("handles")
	var plank: Dictionary = Samples.data("plank")
	var shop: Dictionary = Samples.data("dao")
	var handle: Dictionary = Samples.data("handle")
	for i: int in range(0,boards.size(),3):
		var opts: Array = boards.slice(i,i+3)
		for op: Dictionary in opts:
			op.seg = int(op.get("segs",[1])[0])
		plank.body.options = opts
		await examine(plank,"板材 %d" % i)
	for i: int in range(0,parts.size(),3):
		shop.body.parts = parts.slice(i,i+3)
		await examine(shop,"散件 %d" % i,["service"])
	for i: int in parts.size():
		shop.bag.loose = [parts[i]]
		await examine(shop,"安装 "+str(parts[i].name),["spares"])
	handle.body.options = handles
	for i: int in handles.size():
		for j: int in handles.size():
			handles[j].locked = i != j
		await examine(handle,"弯法 "+str(handles[i].name))
	var tactics: Array = Samples.tricks()
	var rack: Dictionary = Samples.data("rack")
	for foe: Dictionary in tactics:
		Samples.with_trick(rack,foe)
		await examine(rack,"对手 "+str(foe.id))
	print("大字号 ",tactics.size()," 条对手招数")
	print("大字号 ",boards.size()," 块板材，",parts.size()," 个零件，",handles.size()," 个弯法")
	print("MATERIAL PASS" if failed == 0 else "MATERIAL FAIL %d" % failed)
	quit(1 if failed else 0)

func table(key: String) -> Array:
	var file: String = "res://data/systems/"+key+".json"
	var rows: Variant = JSON.parse_string(FileAccess.get_file_as_string(file))
	if rows is Array and not rows.is_empty():
		return rows
	printerr(file," 未提供可用记录")
	failed += 1
	return []

func examine(data: Dictionary, label: String, steps: Array = []) -> void:
	var page: Screen = load("res://src/view/screens/"+data.phase+".tscn").instantiate()
	root.add_child(page)
	page.motion = 0
	page.large = true
	page.show_view(data)
	await process_frame
	await process_frame
	for step: String in steps:
		if page.zone(step).is_empty():
			printerr(label," 缺少 ",step)
			failed += 1
			break
		page.trigger(step)
		await process_frame
		await process_frame
	failed += inspect_layout(label,page)
	page.free()
