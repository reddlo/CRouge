class_name Plural
## 数字配名词（docs/design/22-english.md：1 coin、2 coins、1 slot、3 slots）。全线共用，别各处自己拼。
##   Plural.of(1, "coin")        -> "1 coin"
##   Plural.of(3, "bucket")      -> "3 buckets"
##   Plural.of(2, "box")         -> "2 boxes"
##   Plural.word(2, "day")       -> "days"（只要名词，数字自己另写）
##   Plural.of(2, "leaf", "leaves") -> "2 leaves"（不规则的自己给复数）
## 0 和负数按复数（0 coins）；绝对值是 1 按单数（-1 coin）。


static func word(n: int, one: String, many: String = "") -> String:
	if absi(n) == 1:
		return one
	return many if many != "" else _many(one)


static func of(n: int, one: String, many: String = "") -> String:
	return "%d %s" % [n, word(n, one, many)]


static func _many(one: String) -> String:
	for tail in ["s", "x", "ch", "sh"]:
		if one.ends_with(tail):
			return one + "es"
	if one.length() > 1 and one.ends_with("y") and not "aeiou".contains(one[one.length() - 2]):
		return one.left(one.length() - 1) + "ies"
	return one + "s"
