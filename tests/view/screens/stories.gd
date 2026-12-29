extends "res://tests/view/screens/smoke.gd"
## 原句由剧情文件取出。测试用场面拼接和标签替身只检查排版，不执行剧情后果。
const FOLDER := "res://data/story/scenes/"
var failed: int
var count: int
var mapped: int
var replies: int
var event: Screen
var fork: Screen

func run() -> void:
	event = load("res://src/view/screens/event.tscn").instantiate()
	fork = load("res://src/view/screens/map.tscn").instantiate()
	for screen: Screen in [event,fork]:
		screen.motion = 0
		screen.large = true
		root.add_child(screen)
	var files: PackedStringArray = DirAccess.get_files_at(FOLDER)
	var data: Dictionary = Samples.data("event")
	var crossroads: Dictionary = Samples.data("fork")
	for file: String in files:
		if not file.ends_with(".json"):
			continue
		var text: Variant = JSON.parse_string(FileAccess.get_file_as_string(FOLDER+file))
		if not text is Dictionary:
			printerr("无法读场面 ",file)
			failed += 1
			continue
		await examine(file,text,data,crossroads)
	print("大字号 ",count," 场事，",mapped," 张路牌，",replies," 句回应")
	event.free()
	fork.free()
	if count < 1:
		failed += 1
	print("STORY PASS" if failed == 0 else "STORY FAIL %d" % failed)
	quit(1 if failed else 0)

func examine(file: String, text: Dictionary, data: Dictionary, crossroads: Dictionary) -> void:
	var cast: Array = text.get("cast",[])
	var who: String = str(cast[0]) if not cast.is_empty() else ""
	var answer: Array = []
	var options: Array = []
	for i: int in text.choices.size():
		var option: Dictionary = text.choices[i]
		options.append({"i":i,"text":option.text,"marks":["Clock sits out tonight.","Put a delivery inside."],"ok":true,"why":""})
		if option.get("reply") is Dictionary:
			answer.append(option.reply)
	data.body = {"title":text.title,"who":who,"stage":text.stage,"lines":text.lines,"choices":options,"reply":null}
	crossroads.body.options[1] = {"i":1,"kind":"事","place":text.get("place","当中"),"name":text.title,
		"who":who,"line":text.stage,"reward":"Room inside one item"}
	event.show_view(data)
	fork.show_view(crossroads)
	for i: int in maxi(1,text.lines.size()):
		event.set("spoken",mini(i+1,text.lines.size()))
		event.queue_redraw()
		await process_frame
		await process_frame
		failed += inspect_layout(file+" 第 %d 句" % (i+1),event)
	failed += inspect_layout(file+" 去处",fork)
	# 选中后多一枚勾签，右栏也换成这场事的真实地名、人物和介绍。
	fork.set("chosen",1)
	fork.queue_redraw()
	await process_frame
	await process_frame
	failed += inspect_layout(file+" 选中去处",fork)
	count += 1
	mapped += 1
	for reply: Dictionary in answer:
		data.body.reply = reply
		data.body.choices = []
		event.show_view(data)
		await process_frame
		await process_frame
		failed += inspect_layout(file+" 回话",event)
		replies += 1
