extends "res://tests/view/screens/round3.gd"
## day3 前那批（统筹 12-27 第二封）界面这半。每条一个函数，号对号。

func run() -> void:
	for name: String in ["d2"]:
		var before := failed
		await call(name)
		done.append(name+("" if failed == before else "✗"))
	print("DAY3 ",done)
	print("DAY3 PASS" if failed == 0 and done.size() > 0 else "DAY3 FAIL %d" % failed)
	quit(1 if failed else 0)

## 2：换屏后 0.4 秒内主按钮不接点击和回车；过了就接。
func d2() -> void:
	Screen.guard_seconds = 0.4
	var page := await open("map")
	page.chosen = 0
	page.queue_redraw()
	await process_frame
	var go: Dictionary = page.zone("go")
	check(not go.is_empty(),"路口没有前往")
	page.point_at(go.rect.get_center())
	page.click(true)
	page.click(false)
	page.key(KEY_ENTER)
	await process_frame
	check(sent.is_empty(),"换屏 0.4 秒内主按钮还接了 %s" % [sent])
	await create_timer(0.5).timeout
	page.point_at(go.rect.get_center())
	page.click(true)
	page.click(false)
	await process_frame
	check(sent.size() == 1 and sent[0].get("do") == "go","过了 0.4 秒主按钮不接 %s" % [sent])
	Screen.guard_seconds = -1.0
	page.free()
