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
	## 画面で見せる短い説明
	var desc: String
	## 当たったときの見た目と音（style: slash / strike / shot / bite / blunt、color、pitch、count、scale、beam）。
	## 空なら、使った人の武器の系統で決める（「攻撃」など）
	var hit: Dictionary = {}
	## 回復の技（target が "ally"）の回復量の目安
	var heal: int
	## 回復する相手の最大HPに対する割合（足し算で加える）。強くなっても回復が追いつくように
	var heal_ratio: float
	## 守りの技（target が "self"）の効き目。kind: guard / parry / stance / smoke / ward / cover（仲間を狙う攻撃を代わりに受ける）/ veil（よけて、次のターンの技が ambush 倍）、
	## mult（受けるダメージの倍率）、ki（たまる気力）、counter（斬り返しの技のID）、endure（HP1で踏みとどまる）、miss（敵の攻撃が外れる率）
	var defend: Dictionary = {}
	## ボタンに出す短い説明（守りの技）
	var short: String
	## 1人を狙う技で、続けて当てる回数（大狼の連撃など）。守りは1回ごとに効く
	var hits: int = 1
	## 術の属性（earth / water / fire / wind）。空なら属性なし。敵の弱点なら1.5倍、耐性なら0.5倍
	var element: String = ""
	## 当てた相手（味方）にかける状態 {"kind": poison/chill, "turns": 数, "chance": 確率}
	var inflict: Dictionary = {}
	## 味方全員にかける補助（target が "party"）{"agility": 足す素早さ, "sight": 霧でも外さず弱点を突く, "turns": 数}
	var buff: Dictionary = {}
	## 当たれば、予告した大技を止める（影縫い）。素早さに関係なく最初に動き、物陰に隠れた敵にも届く
	var pin: bool = false
	## 使った者が、そこで倒れる（ぜんまいネズミの はじけ飛び）
	var self_down: bool = false
	## 味方全員の状態（毒・凍え）を消す（target が "party" の回復の術）
	var cleanse: bool = false

	static func from_dict(d: Dictionary) -> SkillDef:
		var s := SkillDef.new()
		s.id = str(d["id"])
		s.name = str(d.get("name", s.id))
		s.family = str(d.get("family", "none"))
		s.power = int(d.get("power", 0))
		s.cost = int(d.get("cost", 0))
		s.target = str(d.get("target", "single"))
		s.chain = str(d.get("chain", "none"))
		s.desc = str(d.get("desc", ""))
		s.hit = d.get("hit", {})
		s.heal = int(d.get("heal", 0))
		s.heal_ratio = float(d.get("heal_ratio", 0.0))
		s.defend = d.get("defend", {})
		s.short = str(d.get("short", ""))
		s.hits = maxi(int(d.get("hits", 1)), 1)
		s.element = str(d.get("element", ""))
		s.inflict = d.get("inflict", {})
		s.buff = d.get("buff", {})
		s.cleanse = bool(d.get("cleanse", false))
		s.pin = bool(d.get("pin", false))
		s.self_down = bool(d.get("self_down", false))
		return s


## 味方と敵で共通の能力値
class UnitDef:
	var id: String
	var name: String
	var max_hp: int
	## 技に使う気力の最大値（敵は使わない）
	var max_ki: int
	var strength: int
	var agility: int
	var defense: int
	var weapon_atk: int
	## 武器の系統（sword / martial / gun、敵は blunt / beast）。開眼の派生を絞るのと、当たったときの見た目に使う
	var weapon_family: String
	## 味方の生い立ち（ステータス画面に出す1行）
	var profile: String = ""
	var title: String = ""  # ステータスに出す肩書き（職業と武器）
	## 強さの格。開眼のしやすさを決める（格上の敵ほど閃きやすい）
	var rank: int
	## 画面での形（circle / triangle / diamond / square / hexagon / star）と色
	var shape: String
	var color: Color
	## 敵の狙い方（random: ランダム、weakest: HPが一番少ない味方、revenge: 最後に自分を攻撃した味方）
	var target_rule: String
	## 1ターンに行動する回数（ボスは2回）
	var actions: int = 1
	## 図形の大きさの倍率（ボスは大きく描く）
	var size: float = 1.0
	var skills: Array[String] = []
	## 敵の行動の重み。[{"skill": id, "weight": 数}] の形
	var ai: Array = []
	## ボスの仕掛け（cover: 隠れる物の敵ID、telegraph: 予告つきの大技、half_target_rule: HPが半分を切ったあとの狙い方、
	## prop: 動かない置き物で、倒さなくても勝てる、
	## arms: 腕の敵ID（腕も prop で、それぞれ自分の技で動く）、armed_actions: 腕が残っているあいだの行動の回数、arm_skill: この腕を壊すと止まる技、
	## arm_shock: 腕が壊れるたびに体が受ける傷（最大HPに対する割合）、rebuild: HPが半分を切ったら壊れた腕を一度だけ組み直す（ratio: 戻るHPの割合）、
	## match_growth: 3人の育ち具合に合わせて敵全員を強くする（attack・hp: もとにした値、rate: 合わせる割合））
	var gimmick: Dictionary = {}
	## 属性の弱点と耐性（敵）。術の属性がここにあれば1.5倍・0.5倍
	var weak: Array = []
	var resist: Array = []
	## 術使いの属性（味方）。空なら術は使わない
	var element: String = ""
	## 仲間になる条件（味方）。空なら初めから。{"town": 町のID（入れるようになったら）, "temp": 仮の条件 {"town_clears": 町のID, "count": 踏破の数}}
	var join: Dictionary = {}

	static func from_dict(d: Dictionary) -> UnitDef:
		var u := UnitDef.new()
		u.id = str(d["id"])
		u.name = str(d.get("name", u.id))
		u.max_hp = int(d.get("max_hp", 1))
		u.max_ki = int(d.get("max_ki", 0))
		u.strength = int(d.get("strength", 0))
		u.agility = int(d.get("agility", 0))
		u.defense = int(d.get("defense", 0))
		u.weapon_atk = int(d.get("weapon_atk", 0))
		u.weapon_family = str(d.get("weapon_family", ""))
		u.profile = str(d.get("profile", ""))
		u.title = str(d.get("title", ""))
		u.rank = int(d.get("rank", 1))
		u.shape = str(d.get("shape", "circle"))
		u.target_rule = str(d.get("target_rule", "random"))
		u.color = Color.from_string(str(d.get("color", "#cccccc")), Color(0.8, 0.8, 0.8))
		for skill_id in d.get("skills", []):
			u.skills.append(str(skill_id))
		u.ai = d.get("ai", [])
		u.actions = int(d.get("actions", 1))
		u.size = float(d.get("size", 1.0))
		u.gimmick = d.get("gimmick", {})
		u.weak = d.get("weak", [])
		u.resist = d.get("resist", [])
		u.element = str(d.get("element", ""))
		u.join = d.get("join", {})
		return u


## ダンジョン。floors は階ごとの編成の候補（その中から1つを選ぶ）。最後の階がボス
class DungeonDef:
	var id: String
	var name: String
	## 難しさ（★の数）と、行き先を選ぶ画面に出す説明、戦闘の背景の色
	var stars: int = 1
	var desc: String = ""
	var bg: Color = Color(0.18, 0.18, 0.2)
	var floors: Array = []
	## このダンジョンがある町（world.json の場所のID）
	var town: String = "verna"
	## ダンジョン全体の仕掛け（どの戦闘でも起きる）。kind: rockfall（予告の次のターンに全員へ落盤）/ blizzard（そのターンは気力がたまらない）
	var hazard: Dictionary = {}
	## 3Dで歩いて、敵に触れると戦闘になるダンジョンか（scenes/walk/）
	var walk: bool = false

	static func from_dict(d: Dictionary) -> DungeonDef:
		var g := DungeonDef.new()
		g.id = str(d["id"])
		g.town = str(d.get("town", "verna"))
		g.hazard = d.get("hazard", {})
		g.walk = bool(d.get("walk", false))
		g.name = str(d.get("name", g.id))
		g.stars = int(d.get("stars", 1))
		g.desc = str(d.get("desc", ""))
		g.bg = Color.from_string(str(d.get("bg", "#2e2e33")), Color(0.18, 0.18, 0.2))
		for f in d.get("floors", []):
			var choices: Array[String] = []
			for enc in f:
				choices.append(str(enc))
			g.floors.append(choices)
		return g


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


## 戦闘で使う道具（いまは回復の道具だけ）
class ItemDef:
	var id: String
	var name: String
	var heal: int
	## 回復する相手の最大HPに対する割合（足し算で加える）。強くなっても回復が追いつくように
	var heal_ratio: float
	var desc: String

	static func from_dict(d: Dictionary) -> ItemDef:
		var it := ItemDef.new()
		it.id = str(d["id"])
		it.name = str(d.get("name", it.id))
		it.heal = int(d.get("heal", 0))
		it.heal_ratio = float(d.get("heal_ratio", 0.0))
		it.desc = str(d.get("desc", ""))
		return it


## 開眼の派生。from の技を使ったとき、to の技を閃くことがある
class DerivationDef:
	var from: String
	var to: String
	## 空でなければ、この武器の系統の味方だけが閃く
	var family: String
	## from の技を何回使えば閃く候補になるか
	var need_mastery: int
	## 同格の敵を相手にしたときの、1回あたりの閃く確率
	var base_rate: float
	## このダンジョンの中でだけ閃く（空ならどこでも）。ダンジョンごとに閃ける技を変える
	var dungeons: Array[String] = []

	static func from_dict(d: Dictionary) -> DerivationDef:
		var v := DerivationDef.new()
		v.from = str(d["from"])
		v.to = str(d["to"])
		v.family = str(d.get("family", ""))
		v.need_mastery = int(d.get("need_mastery", 0))
		v.base_rate = float(d.get("base_rate", 0.0))
		for g in d.get("dungeons", []):
			v.dungeons.append(str(g))
		return v
