extends RefCounted
## data/ のJSONを読み込み、型付きの定義にして持つ。
## 画面にも自動対戦（tools/simulate.gd）にも同じものを使う。

const Defs = preload("res://scripts/data/defs.gd")

## 技のID -> Defs.SkillDef
var skills: Dictionary = {}
## 敵のID -> Defs.UnitDef
var enemies: Dictionary = {}
## 味方（Defs.UnitDef）を並び順に
var party: Array = []
## 敵の編成（Defs.EncounterDef）を並び順に
var encounters: Array = []
## ダンジョン（Defs.DungeonDef）を並び順に
var dungeons: Array = []
## 道具のID -> Defs.ItemDef
var items: Dictionary = {}
## 開眼の派生表（Defs.DerivationDef）
var derivations: Array = []
## 戦闘の数値ルール（防御の効き方、乱数の幅など）
var rules: Dictionary = {}


func load_all(dir: String = "res://data") -> void:
	skills.clear()
	enemies.clear()
	party.clear()
	encounters.clear()
	derivations.clear()
	items.clear()
	dungeons.clear()

	for d in _read_array(dir + "/skills.json"):
		var s: Defs.SkillDef = Defs.SkillDef.from_dict(d)
		skills[s.id] = s
	for d in _read_array(dir + "/enemies.json"):
		var u: Defs.UnitDef = Defs.UnitDef.from_dict(d)
		enemies[u.id] = u
	for d in _read_array(dir + "/party.json"):
		party.append(Defs.UnitDef.from_dict(d))
	for d in _read_array(dir + "/encounters.json"):
		encounters.append(Defs.EncounterDef.from_dict(d))
	for d in _read_array(dir + "/derivations.json"):
		derivations.append(Defs.DerivationDef.from_dict(d))
	for d in _read_array(dir + "/items.json"):
		var it: Defs.ItemDef = Defs.ItemDef.from_dict(d)
		items[it.id] = it
	for d in _read_array(dir + "/dungeons.json"):
		dungeons.append(Defs.DungeonDef.from_dict(d))
	rules = _read_dict(dir + "/battle_rules.json")

	_validate()


func find_encounter(encounter_id: String) -> Defs.EncounterDef:
	for e in encounters:
		if e.id == encounter_id:
			return e
	push_error("敵の編成が見つかりません: " + encounter_id)
	return null


## IDの書き間違いを起動時に見つける
func _validate() -> void:
	for u in party:
		_check_skills(u)
	for u in enemies.values():
		_check_skills(u)
		for a in u.ai:
			if not skills.has(str(a.get("skill", ""))):
				push_error("%s の行動に無い技があります: %s" % [u.id, a.get("skill", "")])
		var big: String = str(u.gimmick.get("telegraph", {}).get("skill", ""))
		if big != "" and not skills.has(big):
			push_error("%s の予告に無い技があります: %s" % [u.id, big])
	for v in derivations:
		if not skills.has(v.from) or not skills.has(v.to):
			push_error("開眼の派生に無い技があります: %s -> %s" % [v.from, v.to])
	for g in dungeons:
		for f in g.floors:
			for enc_id in f:
				if encounters.filter(func(x): return x.id == enc_id).is_empty():
					push_error("%s に無い編成があります: %s" % [g.id, enc_id])
	for e in encounters:
		for enemy_id in e.enemies:
			if not enemies.has(enemy_id):
				push_error("%s に無い敵があります: %s" % [e.id, enemy_id])


func _check_skills(u: Defs.UnitDef) -> void:
	for skill_id in u.skills:
		if not skills.has(skill_id):
			push_error("%s に無い技があります: %s" % [u.id, skill_id])


func _read_json(path: String) -> Variant:
	if not FileAccess.file_exists(path):
		push_error("ファイルがありません: " + path)
		return null
	var text := FileAccess.get_file_as_string(path)
	var parsed: Variant = JSON.parse_string(text)
	if parsed == null:
		push_error("JSONとして読めません: " + path)
	return parsed


func _read_array(path: String) -> Array:
	var parsed: Variant = _read_json(path)
	if typeof(parsed) != TYPE_ARRAY:
		push_error("配列ではありません: " + path)
		return []
	return parsed


func _read_dict(path: String) -> Dictionary:
	var parsed: Variant = _read_json(path)
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("オブジェクトではありません: " + path)
		return {}
	return parsed
