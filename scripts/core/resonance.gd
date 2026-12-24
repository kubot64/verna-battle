extends RefCounted
## 共鳴（連携）。同じ敵を狙った味方の技が続き、技の型がつながると1つの大技になる。
##
## 型のつながり: 始動(starter)・中継(relay)のあとに、中継・締め(finisher)が続ける。
##              締めのあとは続かない。敵の技（none）はつながらない。
## 発生率 = resonance_base_rate + その技の組み合わせを決めた回数 × resonance_per_combo（上限 resonance_max_rate）
## 組み合わせは「掌底→狙い撃ち」のように技と順番で数え、だれが使ったかは問わない（PartyProgress.combos）。確率は画面に出さない
## 2つ目以降の技は 威力 × resonance_power で、敵の防御を無視する。
## 属性の術が加わると、その共鳴は属性を帯びる（element）。そのあとにつながる属性のない技にも
## その属性が乗り、敵の弱点・耐性が効く。違う属性の術が加わったら、新しいほうの属性になる。

const OPENS := ["starter", "relay"]
const FOLLOWS := ["relay", "finisher"]


## 1ターンの中で続いている共鳴の状態
class Chain:
	var target_uid: String = ""
	var last_type: String = ""
	var last_def_id: String = ""
	var last_skill_id: String = ""
	var count: int = 0
	var actor_uids: Array[String] = []
	var actor_names: Array[String] = []
	var skill_names: Array[String] = []
	## いま帯びている属性（最後に加わった属性の術のもの）と、加わった順の属性の一覧
	var element: String = ""
	var elements: Array[String] = []

	func reset() -> void:
		target_uid = ""
		last_type = ""
		last_def_id = ""
		last_skill_id = ""
		count = 0
		actor_uids.clear()
		actor_names.clear()
		skill_names.clear()
		element = ""
		elements.clear()

	## 属性の術が加わったら、共鳴がその属性を帯びる
	func take_element(skill) -> void:
		var e: String = skill.element if skill != null else ""
		if e == "":
			return
		element = e
		if not elements.has(e):
			elements.append(e)

	## この行動から新しく共鳴を始める（つながる相手を待つ状態にする）
	func start(actor, skill, target, display_name: String = "") -> void:
		reset()
		target_uid = target.uid
		last_type = skill.chain
		last_def_id = actor.def_id
		last_skill_id = skill.id
		count = 1
		actor_uids.append(actor.uid)
		actor_names.append(actor.name)
		skill_names.append(display_name if display_name != "" else skill.name)
		take_element(skill)


## 技 a のすぐあとに技 b がつながる型か（どちらも敵1体に当てる技）
static func types_link(a, b) -> bool:
	return a.target == "single" and b.target == "single" and OPENS.has(a.chain) and FOLLOWS.has(b.chain)


## この行動が、続いている共鳴につながる形かどうか
static func can_link(chain: Chain, actor, skill, target) -> bool:
	return (chain.count > 0
		and chain.target_uid == target.uid
		and chain.last_def_id != actor.def_id
		and OPENS.has(chain.last_type)
		and FOLLOWS.has(skill.chain))


static func rate(combo: int, rules: Dictionary) -> float:
	var value := float(rules.get("resonance_base_rate", 0.3)) + combo * float(rules.get("resonance_per_combo", 0.01))
	return minf(value, float(rules.get("resonance_max_rate", 0.8)))


## 上限の確率に届く回数。ここまで決めた組み合わせを「得意な連携」と呼ぶ
static func combo_full(rules: Dictionary) -> int:
	var room := float(rules.get("resonance_max_rate", 0.8)) - float(rules.get("resonance_base_rate", 0.3))
	return maxi(1, ceili(room / maxf(float(rules.get("resonance_per_combo", 0.01)), 0.001) - 0.001))


## 決めた回数の節目: "best"（上限に届いた。今は40回）、"used"（半分まで来た。今は20回）、""（まだ）
static func combo_stage(combo: int, rules: Dictionary) -> String:
	var full := combo_full(rules)
	if combo >= full:
		return "best"
	return "used" if combo * 2 >= full else ""
