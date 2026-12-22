extends RefCounted
## 連戦を通して残る味方の成長。覚えた技と、技ごとの熟練（使った回数）を持つ。
## 戦闘が変わっても引き継ぐので、戦闘の外（RunState）で1つ持つ。

## 味方のID -> 開眼で覚えた技のIDの配列
var learned: Dictionary = {}
## 味方のID -> {技のID: 使った回数}
var mastery: Dictionary = {}
## 味方のID -> {"max_hp": 数, "strength": 数, "agility": 数, "defense": 数}。戦闘後の成長の合計
var bonus: Dictionary = {}
## 道具のID -> 持っている数。連戦を通して持ち越す（初めの数は battle_rules.json の item_start）
var items: Dictionary = {}
var items_ready := false
## ダンジョンの中で次の戦闘へ持ち越すHP（味方のID -> HP）。空なら満タンで始める
var carry_hp: Dictionary = {}
## 2人の組み合わせ（pair_key）-> 息（0〜10）。共鳴が成功するたびに上がる
var breath: Dictionary = {}
## 出撃する3人（味方のID）。酒場で入れ替える。戦闘に出た仲間だけが育つ
const DEFAULT_LINEUP := ["courier", "brawler", "gunner"]
var lineup: Array = DEFAULT_LINEUP.duplicate()
## もう仲間になった味方のID（初めの3人は初めから）。加わったときに一度だけ、そのときの出撃メンバーの成長に合わせて能力を上げる
var recruited: Array = DEFAULT_LINEUP.duplicate()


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


## 仲間に加える。能力は、いまの出撃メンバーの成長の平均の ratio 倍だけ上げて始める
## （遅れて加わった仲間が育てられないほど弱くならないように。それでも少し後ろから育てる）
func recruit(member_id: String, ratio: float = 0.8) -> void:
	if recruited.has(member_id):
		return
	recruited.append(member_id)
	for stat in ["max_hp", "strength", "agility", "defense"]:
		var total := 0
		for other in lineup:
			total += get_bonus(str(other), stat)
		var amount := roundi(float(total) / maxf(lineup.size(), 1) * ratio)
		if amount > 0:
			add_bonus(member_id, stat, amount)


## 初めの道具を持たせる（連戦の最初の戦闘で1回だけ）
func init_items(start: Dictionary) -> void:
	if items_ready:
		return
	items_ready = true
	for item_id in start:
		items[item_id] = int(start[item_id])


func item_count(item_id: String) -> int:
	return int(items.get(item_id, 0))


func add_item(item_id: String, amount: int, max_count: int) -> int:
	var before := item_count(item_id)
	items[item_id] = clampi(before + amount, 0, max_count)
	return item_count(item_id) - before


## ダンジョンに入り直すとき。HPは満タン、道具は初めの数に戻す（覚えた技・熟練・成長・息は残す）
func enter_dungeon(start_items: Dictionary) -> void:
	carry_hp.clear()
	items.clear()
	items_ready = false
	init_items(start_items)


## セーブ用に、持っているものを辞書にする（JSONにそのまま書ける形）
func to_dict() -> Dictionary:
	return {
		"learned": learned.duplicate(true),
		"mastery": mastery.duplicate(true),
		"bonus": bonus.duplicate(true),
		"items": items.duplicate(true),
		"items_ready": items_ready,
		"carry_hp": carry_hp.duplicate(true),
		"breath": breath.duplicate(true),
		"lineup": lineup.duplicate(),
		"recruited": recruited.duplicate(),
	}


## セーブから戻す。JSONの数は小数で戻るので整数に直す。もう無い技は読み飛ばす
func load_dict(d: Dictionary, known_skills: Dictionary) -> void:
	learned.clear()
	for member_id in d.get("learned", {}):
		var list: Array = []
		for skill_id in d["learned"][member_id]:
			if known_skills.has(str(skill_id)):
				list.append(str(skill_id))
		learned[str(member_id)] = list
	mastery = _int_nested(d.get("mastery", {}))
	bonus = _int_nested(d.get("bonus", {}))
	items = _int_flat(d.get("items", {}))
	items_ready = bool(d.get("items_ready", false))
	carry_hp = _int_flat(d.get("carry_hp", {}))
	breath = _int_flat(d.get("breath", {}))
	recruited = DEFAULT_LINEUP.duplicate()
	for member_id in d.get("recruited", []):
		if not recruited.has(str(member_id)):
			recruited.append(str(member_id))
	lineup = DEFAULT_LINEUP.duplicate()
	var saved = d.get("lineup", [])
	if saved is Array and saved.size() == 3:
		lineup = saved.map(func(x): return str(x))


static func _int_flat(src) -> Dictionary:
	var out: Dictionary = {}
	if src is Dictionary:
		for k in src:
			out[str(k)] = int(src[k])
	return out


static func _int_nested(src) -> Dictionary:
	var out: Dictionary = {}
	if src is Dictionary:
		for k in src:
			out[str(k)] = _int_flat(src[k])
	return out
