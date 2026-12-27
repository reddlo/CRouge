extends SceneTree
## 重新生成 data/run/story_keys.json（契约七第六节）。
## 用法：godot --headless --path . -s tests/run/export_story_keys.gd


func _init() -> void:
	var f := FileAccess.open(ProjectSettings.globalize_path(RunStoryKeys.PATH), FileAccess.WRITE)
	f.store_string(RunStoryKeys.text())
	f.close()
	print("写好 ", RunStoryKeys.PATH)
	quit(0)
