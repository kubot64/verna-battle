extends RefCounted
## 連戦を通して残る味方の成長。覚えた技と、技ごとの熟練（使った回数）を持つ。
## 戦闘が変わっても引き継ぐので、戦闘の外（RunState）で1つ持つ。

## 味方のID -> 開眼で覚えた技のIDの配列
var learned: Dictionary = {}
## 味方のID -> {技のID: 使った回数}
var mastery: Dictionary = {}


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
