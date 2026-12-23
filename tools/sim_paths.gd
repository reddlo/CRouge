extends SceneTree
## 开发辅助：不开画面，直接用规则层把泥沟与石坡（各条路）打一遍，打印战后清单。调数值时用。
## 用法：godot --headless --path . -s res://tools/sim_paths.gd

const GameData := preload("res://scripts/pact/game_data.gd")
const Report := preload("res://scripts/pact/battle_report.gd")

const DEBT := [{"debtor": "xiaoke", "creditor": "monk"}]


func _initialize() -> void:
	var data = GameData.load_default()
	var ditch = data.build_battle("ditch", [], DEBT, {})
	ditch.run_to_end()
	_print("泥沟", ditch, data)
	var paths := {
		"不立约（买了药）": [[], DEBT, {}],
		"还钱：修士包小柯（没买药，小柯带伤）": [["monk_bandage_kid"], [], {"xiaoke": true}],
		"瓦妮护小柯（买了药）": [["vani_guard_kid"], DEBT, {}],
		"小柯记恨：捅打修士的人（买了药）": [["kid_stab"], DEBT, {}],
		"修士先包瓦妮（买了药）": [["monk_bandage_vani"], DEBT, {}],
		"瓦妮护修士（买了药）": [["vani_guard_monk"], DEBT, {}],
	}
	for k in paths:
		var b = data.build_battle("slope", paths[k][0], paths[k][1], paths[k][2])
		b.run_to_end()
		_print("石坡 · " + k, b, data)
	quit(0)


func _print(title: String, b, data) -> void:
	print("\n== %s ==" % title)
	for line in Report.report_lines(b, data):
		print("  " + line)
	var f := Report.facts(b)
	print("  hp: ", b.allies().map(func(u): return "%s=%d/%d" % [u.name, u.hp, u.max_hp]))
