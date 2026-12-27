## 照原样跑规则，每拍收场时记下两边桶里的真水量（拍数），给 water_check 逐拍核对回放。
extends "res://src/rules/b_core.gd"
var trace: Array = []

func step_close() -> void:
	super.step_close()
	trace.append([t, water_of(0), water_of(1)])
