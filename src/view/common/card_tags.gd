extends RefCounted
## 卡头：第一行只写「占几格 · 类型 · 每几秒」；一直有的本事（不会被减速、有挡板、大容量……）另起一行，
## 做成描边小框，字和正文同一档，放不下再折一行；没有本事的卡不占行。
## 说明卡、右侧说明栏、现在→之后、战斗悬停、图鉴、对手卡都走这里，悬停标签出名词解释。

const Cut := preload("res://src/view/common/cut_theme.gd")
const Copy := preload("res://src/view/common/card_copy.gd")
const PAD := 10.0       # 框里字两边留白
const GAP := 10.0       # 同一行两个标签之间
const ROW_GAP := 6.0    # 两行标签之间，也是标签行和下面正文之间

## 卡头第一行。引擎线 12-27：多久一次用卡片的 every（真正按时触发的那个，空串就不写）；没这个字段的旧卡才按 secs 写。
## with_tier：战斗悬停那张说明卡名字旁边没写等级，等级跟在这行末尾。
static func head(card: Dictionary, with_tier: bool = false) -> String:
	var meta := PackedStringArray()
	if int(card.get("cells",1)) > 0:
		meta.append("Slots: %d" % int(card.get("cells",1)))
	if str(card.get("fam","")) != "":
		meta.append(Copy.family_name(str(card.fam)))
	if card.has("every"):
		if str(card.every) != "":
			meta.append(str(card.every))
	elif float(card.get("secs",0)) > 0:
		meta.append("Every %ss" % str(float(card.secs)).trim_suffix(".0"))
	if with_tier:
		meta.append(Cut.TIERS[clampi(int(card.get("tier",0)),0,3)])
	return " · ".join(meta)

static func tag_height(px: int) -> float:
	return roundf(px*1.17)+8.0

## 标签摆在 area 里（从左上角起，宽放不下换行）。返回 [{rect, text, key}]；没有本事就是空的。
static func place(card: Dictionary, area: Rect2, px: int, font: Font = null) -> Array[Dictionary]:
	var face: Font = font if font != null else Cut.body()
	var out: Array[Dictionary] = []
	var h := tag_height(px)
	var x := area.position.x
	var y := area.position.y
	for b: Dictionary in Copy.badges(card):
		var text := str(b.text)
		var w := minf(area.size.x,face.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x+PAD*2)
		if x > area.position.x and x+w > area.end.x:
			x = area.position.x
			y += h+ROW_GAP
		out.append({"rect":Rect2(x,y,w,h),"text":text,"key":str(b.key)})
		x += w+GAP
	return out

## 标签块连同下面的空隙一共多高；没有本事是 0（不留空行）。
static func block_height(card: Dictionary, width: float, px: int, font: Font = null) -> float:
	var boxes := place(card,Rect2(0,0,width,0),px,font)
	return 0.0 if boxes.is_empty() else boxes.back().rect.end.y+ROW_GAP

## 小框：纸底墨边；悬停着的那个整块填墨。字由各处自己写（画面上走 words，好让检查读到）。
static func frame(c: CanvasItem, rect: Rect2, ink: Color, hot: bool) -> void:
	c.draw_rect(rect,ink if hot else Cut.PAPER)
	c.draw_rect(rect,ink,false,2.0)

## 悬停在标签上时那条名词解释。
static func explain(key: String) -> String:
	return preload("res://src/view/common/term_notes.gd").text_of(key)
