extends RefCounted
## JSONの辞書を型付きの定義に変える。
## ゲーム中はJSONを直接触らず、ここで作った定義だけを使う。


class SkillDef:
	var id: String
	var name: String
	var family: String
	var power: int
	var cost: int
	var target: String
	var chain: String

	static func from_dict(d: Dictionary) -> SkillDef:
		var s := SkillDef.new()
		s.id = str(d["id"])
		s.name = str(d.get("name", s.id))
		s.family = str(d.get("family", "none"))
		s.power = int(d.get("power", 0))
		s.cost = int(d.get("cost", 0))
		s.target = str(d.get("target", "single"))
		s.chain = str(d.get("chain", "none"))
		return s


## 味方と敵で共通の能力値
class UnitDef:
	var id: String
	var name: String
	var max_hp: int
	var strength: int
	var agility: int
	var defense: int
	var weapon_atk: int
	var skills: Array[String] = []
	## 敵の行動の重み。[{"skill": id, "weight": 数}] の形
	var ai: Array = []

	static func from_dict(d: Dictionary) -> UnitDef:
		var u := UnitDef.new()
		u.id = str(d["id"])
		u.name = str(d.get("name", u.id))
		u.max_hp = int(d.get("max_hp", 1))
		u.strength = int(d.get("strength", 0))
		u.agility = int(d.get("agility", 0))
		u.defense = int(d.get("defense", 0))
		u.weapon_atk = int(d.get("weapon_atk", 0))
		for skill_id in d.get("skills", []):
			u.skills.append(str(skill_id))
		u.ai = d.get("ai", [])
		return u


class EncounterDef:
	var id: String
	var name: String
	var threat: int
	var enemies: Array[String] = []

	static func from_dict(d: Dictionary) -> EncounterDef:
		var e := EncounterDef.new()
		e.id = str(d["id"])
		e.name = str(d.get("name", e.id))
		e.threat = int(d.get("threat", 0))
		for enemy_id in d.get("enemies", []):
			e.enemies.append(str(enemy_id))
		return e
