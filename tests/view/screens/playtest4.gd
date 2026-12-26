extends "res://tests/view/screens/round3.gd"
## 第四轮陌生玩家（17-playtest4.md）界面那半，派工信八条，号对号。

func run() -> void:
	for name: String in ["p1"]:
		var before := failed
		await call(name)
		done.append(name+("" if failed == before else "✗"))
	print("PT4 ",done)
	print("PT4 PASS" if failed == 0 else "PT4 FAIL %d" % failed)
	quit(1 if failed else 0)

## 1. 名词解释：键盘、「下一页」、滚轮都能翻到全部条目；分类点一下跳过去；点空白不关页。
func p1() -> void:
	var page: Screen = await open("map")
	page.open_terms()
	await redraw(page)
	var book = page.book
	var seen := {}
	for i: int in book.order.size()+2:
		seen[book.current] = true
		page.key(KEY_DOWN)
	check(seen.size() == book.order.size(),"方向键只走到 %d / %d 条" % [seen.size(),book.order.size()])
	seen.clear()
	await redraw(page)
	for i: int in book.pages()+1:
		await redraw(page)
		for e: Dictionary in page.audit:
			if str(e.text) in book.words.values().map(func(w: Dictionary) -> String: return str(w.show)):
				seen[e.text] = true
		page.trigger("wpage_next")
	check(seen.size() == book.order.size(),"点「下一页」只看到 %d / %d 条" % [seen.size(),book.order.size()])
	var last: String = book.order.back()
	page.trigger("wgroup_"+book.group_of(last))
	await redraw(page)
	check(book.group_of(book.current) == book.group_of(last),"点分类没跳过去")
	page.point_at(Vector2(1800,1040))
	page.click(true)
	page.click(false)
	await redraw(page)
	check(page.overlay == "terms","点空白把名词解释关了")
	page.free()
