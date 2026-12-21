extends RefCounted
## 共鳴の技名。加わった技の名前を組み合わせて1つの名前にする（例: パンチ＋縦斬り → パン斬り）。
##   2人: 1人目の頭 ＋ 2人目の尾
##   3人以上: 1人目の頭 ＋ 2人目の頭 … ＋ 最後の人の尾
## 頭と尾は battle_rules.json の combo_parts に技の名前ごとに書く（["頭", "尾"]）。
## 書いていない名前は、前半を頭、後半を尾にする。


static func make(skill_names: Array, parts: Dictionary) -> String:
	if skill_names.size() < 2:
		return "" if skill_names.is_empty() else str(skill_names[0])
	var result := ""
	for i in skill_names.size() - 1:
		result += _part(str(skill_names[i]), parts, 0)
	result += _part(str(skill_names[-1]), parts, 1)
	return result


## which: 0 なら頭、1 なら尾
static func _part(skill_name: String, parts: Dictionary, which: int) -> String:
	var p = parts.get(skill_name)
	if p is Array and p.size() >= 2:
		return str(p[which])
	var half := int(ceil(skill_name.length() / 2.0))
	return skill_name.substr(0, half) if which == 0 else skill_name.substr(skill_name.length() - half)
