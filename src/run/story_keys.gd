class_name RunStoryKeys
## 契约七第六节：剧情数据能用的键，导出成 data/run/story_keys.json 给 tools/story/check.py 查。
## when、history、filter、bind、fill 取系统这半的常量；need、do、after、until 取骨架线在 verbs.gd、later.gd 的常量表
## （NEED_SPEC、DO_SPEC、AFTER_SPEC、UNTIL_SPEC），那几张表还没写的，先导出代码现在认得的。

const PATH := "res://data/run/story_keys.json"

## 骨架线常量表写好之前，代码现在认得的（verbs.gd 的 _need_one、later.gd 的 _match）。
const NEED_NOW := {"money": "int", "free_cell": "int", "belly_empty": null, "empty_belly": null, "has": null, "here": "str",
	"arch_free": null, "flag": "str", "no_flag": "str"}
const AFTER_NOW := ["now", "next_step", "next_morning", "in_days:", "day:", "night:", "stall:", "meet:", "delivered:",
	"expired:", "night8", "next_run"]
const UNTIL_NOW := ["once", "run_end"]


static func build() -> Dictionary:
	var verbs: Dictionary = load("res://src/run/verbs.gd").get_script_constant_map()
	var later: Dictionary = load("res://src/run/later.gd").get_script_constant_map()
	var do_spec := {}
	for k in RunVerbs.KNOWN:
		do_spec[k] = null
	return {
		"v": 1,
		"when": RunScenesData.WHEN_SPEC,
		"history": RunHistory.HISTORY_SPEC,
		"filter": RunScenesData.FILTER_SPEC,
		"bind": {"pick": RunScenesData.BIND_PICK, "from": RunScenesData.BIND_FROM},
		"need": verbs.get("NEED_SPEC", NEED_NOW),
		"do": verbs.get("DO_SPEC", do_spec),
		"after": later.get("AFTER_SPEC", AFTER_NOW),
		"until": later.get("UNTIL_SPEC", UNTIL_NOW),
		"fill": RunWords.FILL,
	}


static func text() -> String:
	return JSON.stringify(build(), "  ", false) + "\n"
