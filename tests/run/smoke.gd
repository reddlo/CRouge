extends SceneTree
func _init() -> void:
	var s := RunFlow.new_run(42, "plain", 0, {})
	print(RunData.errors)
	print(JSON.stringify(RunFlow.view(s)).substr(0, 1500))
	quit()
