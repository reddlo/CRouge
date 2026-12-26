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
		if foe.day == 8:
			rack = Samples.eighth()
		Samples.with_trick(rack,foe)
		await examine(rack,"对手 "+str(foe.id))
	await deliveries()
	check_marks()
	print("大字号 ",tactics.size()," 条对手招数")
	print("大字号 ",boards.size()," 块板材，",parts.size()," 个零件，",handles.size()," 个弯法")
	print("MATERIAL PASS" if failed == 0 else "MATERIAL FAIL %d" % failed)
	quit(1 if failed else 0)

func deliveries() -> void:
	var jobs: Array = table("quests")
	var map: Dictionary = Samples.data("quest-map")
	for job: Dictionary in jobs:
		map.quests = [{"uid":1,"from":job["from"],"want":job.to,"name":job.name,"nights_left":job.days,
			"gain":"11 块，留一道「带小」","text":job.text,"ready":true}]
		map.body.options[1].who = job.to
		await examine(map,"托付 "+str(job.name),["quests"])
	var pick: Dictionary = Samples.data("dent-pick")
	var dents: Array = table("dents")
	for i: int in range(0,dents.size(),3):
		pick.shelf.items[0].dents = dents.slice(i,i+3)
		for j: int in 3:
			var d: Dictionary = dents[i+j]
			pick.body.options[j].merge({"id":str(d.id),"name":str(d.name)},true)
		await examine(pick,"交货换痕 "+str(i))
	var shop: Dictionary = Samples.data("flaw")
	var flaws: Array = table("flaws")
	for flaw: Dictionary in flaws:
		shop.shelf.items[1].flaw = {"n":flaw.n,"clause":flaw.clause,"name":flaw.name,
			"off":str(flaw.text_off).replace("{pct}","一成半")}
		await examine(shop,"毛病 "+str(flaw.name),["service","unflaw"])
	print("大字号 ",jobs.size()," 件托付，",dents.size()," 道痕，",flaws.size()," 种毛病")

func check_marks() -> void:
	var count: int = 0
	for group: String in ["families","states","flaws","dents"]:
		var path: String = "res://assets/art/marks/"+group+"/meta.json"
		var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
		for key: String in data.order:
			var entry: Dictionary = Screen.mark_info(group,key)
			if entry.is_empty() or Screen.image_at(entry.path) == null or Screen.mark_info(group,entry.name) != entry:
				printerr("找不到正式图 ",group," ",key)
				failed += 1
			count += 1
	print("图标检查 ",count," 个")

func table(key: String) -> Array:
	var file: String = "res://data/systems/"+key+".json"
	var rows: Variant = JSON.parse_string(FileAccess.get_file_as_string(file))
	if rows is Dictionary:
		rows = rows.get("list",[])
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
