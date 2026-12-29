extends RefCounted
## 设计 16：所有画面同一套分区（1920×1080 逻辑坐标；1280×720 下乘 2/3）。
## 信息栏只能看；系统区是细线描边的小键；场景区左边是东西，右边三分之一是说明栏和本页按钮；
## 我的区在最下面，每屏位置大小都一样。
const INFO := Rect2(0,0,1280,84)            # 第几天、金币、还能输几次、今晚的对手
const SYS := Rect2(1280,0,640,84)           # 图鉴、名词解释、设置、暂停
const STAGE := Rect2(0,84,1280,696)         # 场景区左边：东西
const SIDE := Rect2(1280,84,640,696)        # 场景区右边：说明栏和本页按钮
const MINE_Y := 780.0                       # 我的区从这里到底
const READ := Rect2(1296,98,608,280)        # 说明栏（读条）
const MONEY := Rect2(250,728,1010,44)        # 剩余金币压多少重量（场景区最下面一行小字，右侧整块留给物品卡）
const PRIMARY := Rect2(1300,676,600,90)     # 主按钮：橙色实心，每屏一个，在说明栏最下面
const SECOND := [Rect2(1300,588,600,76),Rect2(1300,502,600,76),Rect2(1300,416,600,76)]   # 次按钮：墨色实心，在主按钮上面
## 次按钮一排放几个（主人 12-27：右侧物品卡要高，刷新、离开这些并排放在主按钮上面一排，位置固定）。
static func cell(row: int, i: int, n: int) -> Rect2:
	var r: Rect2 = SECOND[row]
	var gap := 10.0
	var w: float = (r.size.x-gap*(n-1))/n
	return Rect2(r.position.x+(w+gap)*i,r.position.y,w,r.size.y)

const SYS_KEYS := [["seen","Collection"],["terms","Glossary"],["settings","Settings"],["pause","Pause"]]
