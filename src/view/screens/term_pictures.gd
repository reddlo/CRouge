extends RefCounted
## 词表的版画小图。已画过的族、零件、口和凹痕继续用原图，其余按 terms.json 的图意落笔。
const Press := preload("res://src/view/screens/press.gd")
const DARK := Press.INK
const BLUE := Press.WATER
const PURPLE := Press.PLUM
const OLIVE := Press.GREEN
const WHITE := Press.PAPER
const CUTS := {
	"抽":["parts","借水管"],"糊":["states","糊"],"盖":["states","盖"],"敞":["states","敞"],
	"抹":["parts","花布头"],"溢":["families","溢"],"震":["parts","一激灵"],"动一次":["parts","牵线"],
	"敲":["parts","锤子"],"催":["parts","锤子"],"钉":["parts","钉帽"],"钉子":["planks","绊子钉"],
	"加重":["parts","压秤"],"捞":["families","捞"],"合并":["planks","抱团"],"吹":["parts","吹泡"],
	"送":["parts","挑担"],"再落一遍":["parts","再来一碗"],"攒":["families","攒"],"倒":["parts","倒着来"],
	"吞":["parts","吞砖"],"抖":["parts","一激灵"],"木板":["planks","铁板一块"],"剩余钱":["planks","找零"],
	"配件":["parts","夹层"],"套":["families","套"],"照做":["parts","有样学样"],"零件":["parts","拉手"],
	"沿":["dents","沿"],"尖":["dents","尖"],"滑":["dents","滑"],"放债":["dents","赊"],
	"委托":["planks","包袱皮"],"起始能力":["parts","拉手"],"扑空":["dents","空响"]
}
var ink: Press

## 名词解释换了新键（剧情线 30 条）：新词借用旧图意的那张小图。
const ALIAS := {"方块":"方","圆球":"圆","泥巴":"软","气泡":"气","减速":"糊","封住":"盖","加速":"敞","快进":"灌",
	"倒退":"抽","固定":"钉","攒":"攒","挡板":"沿","尖刺":"尖","防减速":"滑","嘲讽":"招","放进去":"套","大容量":"肚",
	"等级":"档","水位":"水面","一堆":"堆","重量":"总重","金币":"剩余的钱",
	# 引擎 e6cce16b 之后的新词：意思跟旧图一样的借旧图，没有的在 misc 里补画
	"快进过头":"溢","白白浪费":"浪费","差不多重":"板平","倍数":"臂","吃掉":"吞","放":"放块"}

var missed: bool = false
static var _told: Dictionary = {}

## 这个键有没有自己的图（词条图、借来的旧图标、或下面现画的一种）。不画，只走一遍分支。
func known(key: String) -> bool:
	if not Press.mark_info("words",key).is_empty():
		return true
	key = str(ALIAS.get(key,key))
	if CUTS.has(key) and not Press.mark_info(CUTS[key][0],CUTS[key][1]).is_empty():
		return true
	var keep: Press = ink
	ink = null
	missed = false
	if not water(key) and not blocks(key) and not board(key) and not scoop(key) and not item(key):
		misc(key)
	ink = keep
	return not missed

func draw(s: Press, key: String, r: Rect2) -> void:
	# 46 个词条各有一张按意思用部件拼的配图（assets/art/marks/words，对照表 docs/design/items/art/words-map.md），
	# 先用它；下面借旧图标、现画的只给词条以外的键兜底。
	if s.mark("words", key, r):
		return
	key = str(ALIAS.get(key,key))
	if CUTS.has(key):
		var cut: Array = CUTS[key]
		if s.mark(cut[0],cut[1],r):
			return
	ink = s
	missed = false
	s.draw_set_transform(s.margin+r.position,0,r.size/32.0)
	if not water(key) and not blocks(key) and not board(key) and not scoop(key) and not item(key):
		misc(key)
	if missed and not _told.has(key):
		_told[key] = true
		push_error("名词小图缺图："+key)
	s.draw_set_transform(s.margin)
	ink = null

func shape(points: Array, color: Color = DARK) -> void:
	if ink != null:
		ink.shape(points,color)

func box(x: int, y: int, w: int, h: int, color: Color = DARK) -> void:
	if ink != null:
		ink.slab(Rect2(x,y,w,h),color,-1)

func circle(x: int, y: int, radius: float, color: Color = DARK) -> void:
	if ink != null:
		ink.draw_circle(Vector2(x,y),radius,color)

func drop(x: int, y: int, radius: int) -> void:
	if ink != null:
		ink.shape([0,-radius*2,radius,0,0,radius,-radius,0],DARK,Vector2(x,y))
	circle(x,y,radius)
	circle(x,y,radius-2,BLUE)

func arrow(right: bool, y: int = 10) -> void:
	var f: int = 1 if right else -1
	if ink != null:
		ink.shape([-14*f,-2,3*f,-3,3*f,-8,14*f,0,4*f,7,4*f,2,-14*f,3],DARK,Vector2(16,y))

func water(key: String) -> bool:
	match key:
		"杯":
			drop(16,12,6)
			box(4,20,24,10)
			box(8,22,16,4,BLUE)
		"触发":
			box(4,7,24,23)
			box(7,10,18,16,BLUE)
			box(2,5,28,4)
		"响","空触发":
			box(5,10,22,17)
			box(10,14,12,8,BLUE if key == "响" else WHITE)
			shape([11,2,15,1,14,8,11,7])
			shape([23,1,27,4,20,9,18,7])
			shape([2,2,8,7,6,10,0,6])
		"灌","浪费":
			box(0,5,15,10)
			shape([10,7,23,9,25,15,20,14,18,12,10,11],BLUE)
			drop(22,18,3)
			if key == "灌":
				box(14,23,17,7)
			else:
				box(1,14,16,5)
		"加快","接水":
			drop(8,13,5)
			drop(20,21,5)
			if key == "加快":
				drop(26,7,3)
			else:
				circle(22,8,7)
				shape([21,3,23,4,23,8,27,10,24,12,20,9],WHITE)
		_:
			return false
	return true

func blocks(key: String) -> bool:
	match key:
		"方","块":
			box(4,4,24,24)
			if key == "块":
				box(11,11,10,10,WHITE)
		"圆":
			circle(16,16,13)
		"软":
			# 21 号文档：一摊泥，上沿平缓两三个鼓包，底边平贴（不是浪头）
			shape([1,27,3,21,8,19,11,15,16,15,19,13,24,15,28,20,31,27],PURPLE)
		"气","戳气":
			# 21 号文档：五六个鼓包连成的白泡，薄墨边，左上一处缺口高光；挂在板子底下
			box(1,2,30,5)
			for b: Array in [[11,15,6],[18,14,6],[24,19,5],[18,24,6],[10,22,6]]:
				circle(b[0],b[1],b[2]+1.6)
			for b: Array in [[11,15,6],[18,14,6],[24,19,5],[18,24,6],[10,22,6]]:
				circle(b[0],b[1],b[2],WHITE)
			shape([6,13,8,10,10,11,8,14],WHITE)
			if key == "戳气":
				shape([26,7,31,10,15,21])
		"堆","加重":
			box(2,17,12,12)
			box(16,15,14,14,PURPLE)
			box(9,2,13,13)
		"推","按住","借座","递":
			box(3 if key in ["递","借座"] else 17,15,13,14,OLIVE)
			if key == "按住":
				shape([2,2,25,5,28,14,15,13,9,19,7,15,13,10,1,9])
			else:
				arrow(true,9)
		"劈","裂":
			shape([2,5,18,3,10,15,15,17,9,29,3,26])
			shape([22,5,29,4,30,26,13,29,20,16,15,14],PURPLE)
		"变":
			box(0,16,13,13)
			circle(24,22,7,OLIVE)
			arrow(true)
		"交换","改装":
			arrow(true,8)
			arrow(false,24)
		"放块","下方那段":
			box(7,1,18,9)
			shape([13,11,18,11,18,17,24,17,16,25,8,17,13,17],OLIVE)
			box(2,27,28,4)
		_:
			return false
	return true

func board(key: String) -> bool:
	match key:
		"内侧","中间","外侧","段","臂":
			for i: int in 3:
				var active: bool = i == ["内侧","中间","外侧"].find(key)
				box(i*11,17,10,9,DARK if active or key in ["段","臂"] else OLIVE)
				if active or key == "臂":
					for k: int in i+1:
						box(i*11+2+k*3,8,2,7)
		"左边","外侧","当成更靠内计算","当成更靠外计算":
			arrow(key in ["外侧","当成更靠外计算"])
			for i: int in 3:
				box(i*11,20,10,6,DARK if i == 1 else OLIVE)
		"邻居","左边的物品","右边的物品":
			box(1,15,13,14)
			box(17,15,13,14,PURPLE)
			if key != "邻居":
				arrow(key == "右边的物品",8)
		"正对面":
			box(5,1,22,9)
			box(14,7,4,17)
			box(5,22,22,9,PURPLE)
		"垫子","板我方更重时","板对方更重时","板平","滚过垫子":
			shape([6,29,14,15,18,15,27,29],OLIVE)
			var slope: int = {"板我方更重时":5,"板对方更重时":-5}.get(key,0)
			shape([0,10+slope,32,10-slope,32,15-slope,0,15+slope])
			if key == "滚过垫子":
				circle(23,5,5)
		_:
			return false
	return true

func scoop(key: String) -> bool:
	match key:
		"输一晚","高一晚","离水":
			shape([1,25,6,5,25,4,31,26,26,26,22,9,10,10,6,26])
			box(1,27,30,4,BLUE if key == "离水" else DARK)
		"水面","涨水","第六秒前":
			box(0,20,32,11,BLUE)
			box(0,19,32,4)
			if key == "涨水":
				shape([7,11,16,1,25,11,19,11,18,20,13,20,13,11])
		"桶","沾水","装满一桶","声","断声","断水","抢声","抢水":
			shape([2,5,30,5,26,28,7,28])
			for i: int in 3:
				box(7+i,8+i*6,18-2*i,4,BLUE if i == 2 else WHITE)
			if key == "沾水":
				box(0,24,32,7,BLUE)
			if key in ["断声","断水","抢声","抢水"]:
				box(19,1,13,5,PURPLE)
				if key in ["抢声","抢水"]:
					box(23,0,5,11,PURPLE)
		_:
			return false
	return true

func item(key: String) -> bool:
	match key:
		"口","壁","底","肚","强化","痕","长死","容":
			box(4,6,24,24)
			box(8,10,16,15,OLIVE if key in ["肚","容"] else WHITE)
			if key == "长死":
				box(10,11,12,15,PURPLE)
			elif key == "口":
				box(1,2,30,7,OLIVE)
			elif key == "壁":
				box(3,6,7,21,OLIVE)
			elif key == "底":
				box(3,23,26,7,OLIVE)
			elif key in ["痕","强化"]:
				shape([9,32,17,20,15,32,23,19,21,32],BLUE)
		"档","薄","厚","实","沉":
			box(1,4,30,25)
			var n: int = maxi(1,["档","薄","厚","实","沉"].find(key))
			for i: int in n:
				var x: int = 16-n*3+6*i
				shape([x,2,x+5,3,x+2,23,x-1,20],WHITE)
		"合成升级":
			box(1,2,13,11)
			box(18,2,13,11)
			box(8,16,16,15,OLIVE)
		"★":
			shape([16,0,21,10,31,11,23,19,26,31,16,25,5,30,9,18,0,10,12,10])
		"出几成力":
			box(1,9,30,15)
			box(4,12,24,9,WHITE)
			box(4,12,13,9,OLIVE)
		_:
			return false
	return true

func misc(key: String) -> void:
	match key:
		"招":
			box(5,1,4,30)
			shape([9,3,28,1,24,9,29,14,9,18],OLIVE)
		"缺陷":
			circle(16,16,12)
			shape([13,2,22,2,16,14,24,14,11,31,14,19,7,19],WHITE)
		"到头":
			box(22,1,9,30)
			box(1,15,19,5)
		"提前触发":
			# 触发的桶，左边一道箭头：比原来早
			box(12,9,18,20)
			box(15,12,12,13,BLUE)
			box(10,7,22,4)
			arrow(false,4)
		"削掉":
			# 一块被削去一角，削下的碎片落在旁边
			box(2,8,20,22)
			shape([12,8,22,8,22,18],WHITE)
			shape([24,4,31,7,27,13])
			shape([25,16,30,18,27,22],PURPLE)
		"复制":
			# 一件旁边多出一件一模一样的（描边的那件是复制出来的）
			box(2,2,17,17)
			box(13,13,17,17,OLIVE)
			box(16,16,11,11,WHITE)
		"掉水":
			# 一块从板边翻下去，落进水里
			box(0,4,18,5)
			box(17,10,9,9,PURPLE)
			drop(22,23,3)
			box(0,25,32,7,BLUE)
		"格":
			# 架子横杆，三个挂钩隔出三格，中间那格挂着一件
			box(1,4,30,5)
			for i: int in 3:
				box(4+i*10,9,3,6)
			box(13,15,8,12,OLIVE)
		_:
			# 没有图的键不画占位方块（原来的黑底两道杠看着像没做完），留空；known() 查得出来，检查会报。
			missed = true
