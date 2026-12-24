extends RefCounted
## 連戦を通して残る味方の成長。覚えた技と、技ごとの熟練（使った回数）を持つ。
## 戦闘が変わっても引き継ぐので、戦闘の外（RunState）で1つ持つ。

const Resonance = preload("res://scripts/core/resonance.gd")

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
## 技の組み合わせ（"前の技のID>次の技のID"）-> 共鳴を決めた回数。決めるほど、その組み合わせは共鳴しやすくなる
var combos: Dictionary = {}
## セーブに書く、1回で上がる割合（%）。battle_rules.json の resonance_per_combo を変えるときは、ここもそろえる。
## 違う割合で遊んだセーブは、読むときに回数を直して、同じ起きやすさのまま引き継ぐ
const COMBO_PACE := 1
## この値をまだ書いていなかった版（2c2f38f）の割合
const COMBO_PACE_OLD := 10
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


func get_combo(from_skill: String, to_skill: String) -> int:
	return int(combos.get(from_skill + ">" + to_skill, 0))


func add_combo(from_skill: String, to_skill: String) -> int:
	combos[from_skill + ">" + to_skill] = get_combo(from_skill, to_skill) + 1
	return get_combo(from_skill, to_skill)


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


## ダンジョンに入り直すとき。HPは満タン、道具は初めの数に戻す（覚えた技・熟練・成長・得意な連携は残す）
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
		"combos": combos.duplicate(true),
		"combo_pace": COMBO_PACE,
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
	combos = {}
	var saved_combos := _int_flat(d.get("combos", {}))
	var pace := int(d.get("combo_pace", COMBO_PACE_OLD))
	for key in saved_combos:
		var ids: PackedStringArray = str(key).split(">")
		if ids.size() == 2 and known_skills.has(ids[0]) and known_skills.has(ids[1]):
			combos[key] = ceili(float(saved_combos[key] * pace) / COMBO_PACE)
	if not d.has("combos"):
		_combos_from_breath(_int_flat(d.get("breath", {})), known_skills)
	recruited = DEFAULT_LINEUP.duplicate()
	for member_id in d.get("recruited", []):
		if not recruited.has(str(member_id)):
			recruited.append(str(member_id))
	lineup = DEFAULT_LINEUP.duplicate()
	var saved = d.get("lineup", [])
	if saved is Array and saved.size() == 3:
		lineup = saved.map(func(x): return str(x))


## 前の版のセーブは、起きやすさを「2人の息」（0〜10、1つで5%）で持っていた。
## よく使ってきた技どうし（どちらも12回以上）は、息のぶんをそのまま技の組み合わせの回数（1つで1%）に置きかえる。
## あまり使っていない技の組は、使った回数に合わせて少なめにする
func _combos_from_breath(breath: Dictionary, known_skills: Dictionary) -> void:
	for pair in breath:
		var who: PackedStringArray = str(pair).split("+")
		if who.size() != 2:
			continue
		var level: int = breath[pair] * 5
		for way in [[who[0], who[1]], [who[1], who[0]]]:
			for a in mastery.get(way[0], {}):
				for b in mastery.get(way[1], {}):
					if not known_skills.has(a) or not known_skills.has(b) or not Resonance.types_link(known_skills[a], known_skills[b]):
						continue
					var n := mini(level, mini(get_mastery(way[0], a), get_mastery(way[1], b)) * 10 / 3)
					if n > get_combo(a, b):
						combos[a + ">" + b] = n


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
