extends "res://tests/view/screens/smoke.gd"
## 不依赖角色和事件恰好在同一地点出现。每幅景都和所有人物、已有情绪交叉检查。
const SceneArt := preload("res://src/view/screens/scenery.gd")

func run() -> void:
	var base: Dictionary = Samples.data("event")
	var folder := "res://assets/art/"
	var people: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(folder+"characters/meta.json"))
	var worlds: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(folder+"scenes/meta.json"))
	var page: Screen = load("res://src/view/screens/event.tscn").instantiate()
	page.motion = 0
	root.add_child(page)
	var bad: int = 0
	var n: int = 0
	var maximum: float = 0
	for world: Dictionary in worlds.scenes.values():
		base.body.place = world.name
		base.top.sky = 0.95 if world.late else 0.1
		for who: String in people.names:
			if who == "提手":
				continue
			base.body.who = who
			for pose: String in people.poses[people.names[who]]:
				base.body.pose = pose
				page.show_view(base)
				await process_frame
				await process_frame
				var actor: Rect2 = page.get("actor_rect")
				var distant: Rect2 = SceneArt.distant
				var ratio: float = actor.intersection(distant).get_area()/distant.get_area()
				if actor.get_area() == 0 or ratio > 1.0/3.0:
					printerr(world.name," ",who," ",pose," 人物范围 ",actor," 远板被挡 ",ratio)
					bad += 1
				maximum = maxf(maximum,ratio)
				n += 1
	page.free()
	if n < 200:
		bad += 1
	print("已查 ",n," 个组合，最多遮挡 ",maximum,"，保护区 ",SceneArt.distant)
	print("SIGHT PASS" if not bad else "SIGHT FAIL")
	quit(1 if bad else 0)
