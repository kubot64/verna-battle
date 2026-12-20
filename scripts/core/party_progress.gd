extends RefCounted
## 連戦を通して残る味方の成長。覚えた技と、技ごとの熟練（使った回数）を持つ。
## 戦闘が変わっても引き継ぐので、戦闘の外（RunState）で1つ持つ。

## 味方のID -> 開眼で覚えた技のIDの配列
var learned: Dictionary = {}
## 味方のID -> {技のID: 使った回数}
var mastery: Dictionary = {}
## 味方のID -> {"max_hp": 数, "strength": 数, "agility": 数, "defense": 数}。戦闘後の成長の合計
var bonus: Dictionary = {}
## 2人の組み合わせ（pair_key）-> 息（0〜10）。共鳴が成功するたびに上がる
var breath: Dictionary = {}


## 初めから持っている技と、開眼で覚えた技を合わせて返す
func skills_for(member_id: String, base: Array) -> Array[String]:
	var result: Array[String] = []
	for skill_id in base:
		result.append(str(skill_id))
	for skill_id in learned.get(member_id, []):
		if not result.has(skill_id):
			result.append(skill_id)
	return result


func learn(member_id: String, skill_id: String) -> void:
	if not learned.has(member_id):
		learned[member_id] = []
	if not learned[member_id].has(skill_id):
		learned[member_id].append(skill_id)


func get_mastery(member_id: String, skill_id: String) -> int:
	return int(mastery.get(member_id, {}).get(skill_id, 0))


func add_use(member_id: String, skill_id: String) -> void:
	if not mastery.has(member_id):
		mastery[member_id] = {}
	mastery[member_id][skill_id] = get_mastery(member_id, skill_id) + 1


## 2人の組み合わせを、並び順に関係なく同じキーにする
static func pair_key(a: String, b: String) -> String:
	return a + "+" + b if a < b else b + "+" + a


func get_breath(a: String, b: String) -> int:
	return int(breath.get(pair_key(a, b), 0))


func add_breath(a: String, b: String, max_value: int = 10) -> void:
	breath[pair_key(a, b)] = mini(get_breath(a, b) + 1, max_value)


func get_bonus(member_id: String, stat: String) -> int:
	return int(bonus.get(member_id, {}).get(stat, 0))


func add_bonus(member_id: String, stat: String, amount: int) -> void:
	if not bonus.has(member_id):
		bonus[member_id] = {}
	bonus[member_id][stat] = get_bonus(member_id, stat) + amount
