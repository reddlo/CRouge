extends RefCounted
## 战斗、战后和说明卡只在画字之前取整。规则、压差、块的分量仍用原值。

static var _quantity := RegEx.create_from_string("([0-9]+(?:\\.[0-9]+)?)\\s*([杯滴])")

static func amount(drops: int) -> String:
	if drops > 0 and drops < 100:
		return "a little water"
	var tenths := roundi(drops/100.0)
	if tenths % 10 == 0:
		return "1 cup" if tenths == 10 else "%d cups" % roundi(tenths/10.0)
	return "%.1f cups" % (tenths/10.0)

## 接受规则层拼好的句子，也支持旧存档的「滴」。不碰水杯名、时间、百分比或其他数字。
static func line(value: String) -> String:
	if not ("杯" in value or "滴" in value):
		return value
	var hits := _quantity.search_all(value)
	for i: int in range(hits.size()-1,-1,-1):
		var hit := hits[i]
		var unit := 1000 if hit.get_string(2) == "杯" else 1
		var rendered := amount(roundi(hit.get_string(1).to_float()*unit))
		value = value.left(hit.get_start()) + rendered + value.substr(hit.get_end())
	return value
