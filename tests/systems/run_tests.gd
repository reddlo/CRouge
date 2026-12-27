## 功能系统的测试入口。一条命令：
##   Godot_v4.8-stable_win64_console.exe --headless --path . --script res://tests/systems/run_tests.gd
## 每个 test_*.gd 里凡是 test_ 开头的方法都跑一遍；有失败就以 1 退出。
extends SceneTree

const FILES := [
	"res://tests/systems/test_data.gd",
	"res://tests/systems/test_assemble.gd",
	"res://tests/systems/test_merge.gd",
	"res://tests/systems/test_belly.gd",
	"res://tests/systems/test_swap.gd",
	"res://tests/systems/test_dents.gd",
	"res://tests/systems/test_flaw_plank.gd",
	"res://tests/systems/test_walkthrough.gd",
	"res://tests/systems/test_day.gd",
	"res://tests/systems/test_round2.gd",
	"res://tests/systems/test_planks_fire.gd",
	"res://tests/systems/test_review1.gd",
	"res://tests/systems/test_effects_fire.gd",
	"res://tests/systems/test_flaws_all.gd",
	"res://tests/systems/test_review2.gd",
]


func _initialize() -> void:
	create_timer(50.0).timeout.connect(func() -> void:
		print("功能系统测试：超时")
		quit(2))
	var T := preload("res://tests/systems/t.gd")
	var t: RefCounted = T.new()
	for path in FILES:
		var script: GDScript = load(path)
		if script == null or not script.can_instantiate():
			t.fail_msg("读不到 %s" % path)
			continue
		var obj: Object = script.new()
		for m in script.get_script_method_list():
			var name: String = m["name"]
			if name.begins_with("test_"):
				t.current = "%s:%s" % [path.get_file(), name]
				obj.call(name, t)
				t.ran += 1
	print("功能系统测试：%d 个，失败 %d 处" % [t.ran, t.failed])
	for line in t.lines:
		print("  ✗ " + line)
	quit(1 if t.failed > 0 else 0)
