extends RefCounted
## 16 号分区里几页（起始能力、设置、图鉴、结局、铺木板）共用的小零件。
## 放在这里不放 screen.gd：screen.gd 是界面线的公用文件，已经到 800 行上限。
## 每个函数第一个参数是正在画的那一页（screen.gd 的子类）。
const L := preload("res://src/view/screens/layout16.gd")

## 局外的页（起始能力、设置、图鉴）和结局：没有「今晚的对手」这些，信息栏只写这一页是什么。
## 系统区四个键位置不变；这一页点不动的键不画（留出原位，不挪别的键）。extra 是 can 里没有、但这页照样能点的键。
static func page_bar(s: Control, title: String, note: String = "", extra: Array = []) -> void:
	var info: Rect2 = L.INFO
	s.draw_rect(Rect2(-s.margin.x,-s.margin.y,info.end.x+s.margin.x,info.size.y+s.margin.y),s.INK)
	s.words(Rect2(28,4,400,76),title,38,s.PAPER,true)
	if note != "":
		s.words(Rect2(440,4,info.end.x-452,76),note,26,s.PAPER,false,0,2)
	var area: Rect2 = L.SYS
	s.draw_rect(Rect2(area.position.x,-s.margin.y,area.size.x+s.margin.x,area.size.y+s.margin.y),s.INK.lerp(s.PAPER,0.22))
	var w: float = area.size.x/L.SYS_KEYS.size()
	# 这一页能点的键照常画；正在看的那一页的键灰着留在原位；别的点不动的键连同两边的竖线都不画（统筹 12-28）
	var shown: Array[bool] = []
	for k: int in L.SYS_KEYS.size():
		var id: String = L.SYS_KEYS[k][0]
		var r := Rect2(area.position.x+w*k+10,12,w-20,60)
		if id == str(s.view.get("phase","")):
			s.sys_key_idle(id,r,L.SYS_KEYS[k][1])
			shown.append(true)
		elif id == "terms" or s.can(id) or extra.has(id):
			s.sys_key(id,r,L.SYS_KEYS[k][1])
			shown.append(true)
		else:
			shown.append(false)
	for k: int in range(1,L.SYS_KEYS.size()):
		if shown[k-1] and shown[k]:
			s.draw_line(Vector2(area.position.x+w*k,14),Vector2(area.position.x+w*k,70),s.PAPER,2)

## 用不到我的区的页：右边说明栏一直铺到底，主按钮位置不变，主按钮下面放这一页的补充说明。
static func side_column(s: Control) -> void:
	var top: float = L.SIDE.position.y
	s.draw_rect(Rect2(L.SIDE.position.x,top,L.SIDE.size.x+s.margin.x,1080+s.margin.y-top),s.PAPER.lerp(s.INK,0.06))
	s.draw_line(Vector2(L.SIDE.position.x,top),Vector2(L.SIDE.position.x,1080+s.margin.y),s.INK,4)

## 一段字从框的顶上往下排（words 在框里上下居中），返回用掉的高度。放不下时 words 自己缩字。
static func paragraph(s: Control, box: Rect2, msg: String, point: int = 28, color: Color = Color("181926"), lines: int = 6) -> float:
	if msg.is_empty():
		return 0.0
	var px: int = roundi(point*(1.25 if s.large else 1.0))
	var rows: int = clampi(s.wrap_text(s._body,msg,px,box.size.x).size(),1,lines)
	var h: float = minf(box.size.y,rows*px*1.17+6)
	s.words(Rect2(box.position,Vector2(box.size.x,h)),msg,point,color,false,0,lines)
	return h

## 点不动的小键（难度到头了这类）：细线框、灰字，点了说为什么。
static func idle_key(s: Control, id: String, r: Rect2, label: String, why: String) -> void:
	s.draw_rect(r,Color(s.INK,0.3),false,3)
	s.words(r,label,32,Color(s.INK,0.35),true,1)
	s.target(id,r,{},why)
