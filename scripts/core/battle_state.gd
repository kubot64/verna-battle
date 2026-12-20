extends RefCounted
## 1回の戦闘の状態とターン処理。画面は持たない。
## resolve_turn() に味方のコマンドを渡すと、そのターンに起きたことを
## 「出来事の列」（Dictionary の配列）で返す。画面はそれを順に表示するだけ。
##
## 出来事の種類:
##   {"type": "turn_start", "turn": 数}
##   {"type": "awaken", "actor": uid, "actor_name", "from_name", "skill": id, "skill_name"}
##   {"type": "action", "actor": uid, "actor_name", "skill": id, "skill_name", "target": uid, "target_name", "ki": 残りの気力}
##   {"type": "ki_regen"}（ターンの終わりに味方の気力が戻った）
##   {"type": "resonance", "count": つながった数, "actor_uids": [...], "actor_names": [...], "skill_names": [...], "target": uid}
##   {"type": "damage", "target": uid, "target_name", "amount": 数, "hp": 残りHP, "linked": 共鳴の2つ目以降か}
##   {"type": "down", "target": uid, "target_name"}
##   {"type": "battle_end", "outcome": "win" または "lose"}

const Battler = preload("res://scripts/core/battler.gd")
const TurnOrder = preload("res://scripts/core/turn_order.gd")
const Damage = preload("res://scripts/core/damage.gd")
const Awakening = preload("res://scripts/core/awakening.gd")
const PartyProgress = preload("res://scripts/core/party_progress.gd")
const Resonance = preload("res://scripts/core/resonance.gd")

enum Outcome { ONGOING, WIN, LOSE }

var party: Array = []
var enemies: Array = []
var turn: int = 0
var outcome: int = Outcome.ONGOING
var encounter_name: String = ""

## 連戦を通して残る味方の成長（覚えた技と熟練）
var progress: PartyProgress

## DataLoader（res://scripts/data/data_loader.gd）
var _data
var _rng: RandomNumberGenerator
## この戦闘で開眼した味方の uid。開眼は1戦闘につき1人1回まで
var _awakened: Dictionary = {}
## このターンに続いている共鳴
var _chain := Resonance.Chain.new()


func _init(data, rng: RandomNumberGenerator, party_progress: PartyProgress = null) -> void:
	_data = data
	_rng = rng
	progress = party_progress if party_progress != null else PartyProgress.new()


## 味方全員と、encounter_id の敵の編成で戦闘を始める
func setup(encounter_id: String) -> void:
	party.clear()
	enemies.clear()
	turn = 0
	outcome = Outcome.ONGOING
	_awakened.clear()

	var i := 0
	for unit_def in _data.party:
		var member = _make_battler(unit_def, "p%d" % i, Battler.SIDE_PARTY, unit_def.name)
		member.skills = progress.skills_for(unit_def.id, unit_def.skills)
		party.append(member)
		i += 1

	var enc = _data.find_encounter(encounter_id)
	if enc == null:
		return
	encounter_name = enc.name
	var seen: Dictionary = {}
	i = 0
	for enemy_id in enc.enemies:
		var unit_def = _data.enemies[enemy_id]
		var display_name: String = unit_def.name
		# 同じ敵が複数いるときは A, B, C… を付ける
		if enc.enemies.count(enemy_id) > 1:
			var n: int = seen.get(enemy_id, 0)
			seen[enemy_id] = n + 1
			display_name += String.chr(65 + n)
		enemies.append(_make_battler(unit_def, "e%d" % i, Battler.SIDE_ENEMY, display_name))
		i += 1


## 1ターン分を処理する。party_commands は {"actor", "skill", "target"} の配列
func resolve_turn(party_commands: Array) -> Array:
	var events: Array = []
	if outcome != Outcome.ONGOING:
		return events

	turn += 1
	events.append({"type": "turn_start", "turn": turn})
	_chain.reset()

	var commands: Dictionary = {}
	for c in party_commands:
		commands[c["actor"].uid] = c
	for e in enemies:
		if e.is_alive():
			commands[e.uid] = _choose_enemy_command(e)

	var spread: float = float(_data.rules.get("speed_spread", 0.2))
	var order: Array = TurnOrder.order(party + enemies, _rng, spread)
	for actor in order:
		if not actor.is_alive() or not commands.has(actor.uid):
			continue
		_execute(commands[actor.uid], events)
		_update_outcome()
		if outcome != Outcome.ONGOING:
			break

	if outcome != Outcome.ONGOING:
		events.append({"type": "battle_end", "outcome": "win" if outcome == Outcome.WIN else "lose"})
	else:
		var regen: int = int(_data.rules.get("ki_regen_per_turn", 1))
		for m in party:
			if m.is_alive():
				m.ki = mini(m.ki + regen, m.max_ki)
		events.append({"type": "ki_regen"})
	return events


## 味方がいまこの技を使えるか（気力が足りるか）
func can_use(member, skill_id: String) -> bool:
	var skill = _data.skills.get(skill_id)
	return skill != null and member.ki >= skill.cost


## 自動対戦用。味方それぞれが手持ちの技からランダムに選び、ランダムな敵を狙う
func auto_party_commands() -> Array:
	var result: Array = []
	for m in party:
		if not m.is_alive() or m.skills.is_empty():
			continue
		var usable: Array = m.skills.filter(func(s): return can_use(m, s))
		if usable.is_empty():
			usable = ["attack"]
		var skill_id: String = usable[_rng.randi_range(0, usable.size() - 1)]
		result.append({"actor": m, "skill": skill_id, "target": _random_alive(enemies)})
	return result


func alive(units: Array) -> Array:
	return units.filter(func(u): return u.is_alive())


func _make_battler(unit_def, uid: String, side: int, display_name: String):
	var b := Battler.new()
	b.uid = uid
	b.def_id = unit_def.id
	b.name = display_name
	b.side = side
	b.max_hp = unit_def.max_hp
	b.hp = unit_def.max_hp
	b.max_ki = unit_def.max_ki
	b.ki = unit_def.max_ki
	b.strength = unit_def.strength
	b.agility = unit_def.agility
	b.defense = unit_def.defense
	b.weapon_atk = unit_def.weapon_atk
	b.weapon_family = unit_def.weapon_family
	b.rank = unit_def.rank
	b.shape = unit_def.shape
	b.color = unit_def.color
	b.skills.assign(unit_def.skills)
	b.ai = unit_def.ai
	return b


func _execute(cmd: Dictionary, events: Array) -> void:
	var actor = cmd["actor"]
	var skill = _data.skills.get(cmd["skill"])
	if skill == null:
		push_error("技がありません: %s" % cmd["skill"])
		return

	# 狙った相手がもう倒れていたら、生きている相手に狙いを移す
	var target = cmd.get("target")
	if target == null or not target.is_alive():
		target = _random_alive(_opponents_of(actor))
		if target == null:
			return

	# 気力を払う。足りなければ気力を使わない「攻撃」に切り替える
	if actor.side == Battler.SIDE_PARTY:
		if actor.ki < skill.cost:
			skill = _data.skills.get("attack")
		actor.ki -= skill.cost

	# 開眼: 味方が技を使うとき、派生した新しい技を閃くことがある
	if actor.side == Battler.SIDE_PARTY and not _awakened.has(actor.uid):
		var new_id: String = Awakening.try_awaken(actor, skill.id, target, _data.derivations, progress, _rng, _data.rules)
		var new_skill = _data.skills.get(new_id) if new_id != "" else null
		if new_skill != null:
			_awakened[actor.uid] = true
			progress.learn(actor.def_id, new_id)
			actor.skills.append(new_id)
			events.append({
				"type": "awaken",
				"actor": actor.uid, "actor_name": actor.name,
				"from_name": skill.name,
				"skill": new_skill.id, "skill_name": new_skill.name,
			})
			skill = new_skill

	if actor.side == Battler.SIDE_PARTY:
		progress.add_use(actor.def_id, skill.id)

	events.append({
		"type": "action",
		"actor": actor.uid, "actor_name": actor.name,
		"skill": skill.id, "skill_name": skill.name,
		"target": target.uid, "target_name": target.name,
		"ki": actor.ki,
	})

	var linked := _update_chain(actor, skill, target, events)
	var power: float = skill.power
	if linked:
		power *= float(_data.rules.get("resonance_power", 1.2))
	var amount: int = Damage.calc(roundi(power), actor, target, _rng, _data.rules, linked)
	target.hp = maxi(0, target.hp - amount)
	events.append({"type": "damage", "target": target.uid, "target_name": target.name, "amount": amount, "hp": target.hp, "linked": linked})
	if not target.is_alive():
		events.append({"type": "down", "target": target.uid, "target_name": target.name})


## 共鳴の判定。この行動が直前の味方の技につながったら true を返す
func _update_chain(actor, skill, target, events: Array) -> bool:
	if actor.side != Battler.SIDE_PARTY:
		if _data.rules.get("resonance_break_on_enemy", false):
			_chain.reset()
		return false

	if Resonance.can_link(_chain, actor, skill, target):
		var breath: int = progress.get_breath(_chain.last_def_id, actor.def_id)
		if _rng.randf() < Resonance.rate(breath, _data.rules):
			progress.add_breath(_chain.last_def_id, actor.def_id)
			_chain.count += 1
			_chain.last_type = skill.chain
			_chain.last_def_id = actor.def_id
			_chain.actor_uids.append(actor.uid)
			_chain.actor_names.append(actor.name)
			_chain.skill_names.append(skill.name)
			events.append({
				"type": "resonance",
				"count": _chain.count,
				"actor_uids": _chain.actor_uids.duplicate(),
				"actor_names": _chain.actor_names.duplicate(),
				"skill_names": _chain.skill_names.duplicate(),
				"target": target.uid,
			})
			return true

	# つながらなかったら、この行動から新しく始める
	_chain.start(actor, skill, target)
	return false


## 敵の行動を重み付きの乱数で選ぶ
func _choose_enemy_command(e) -> Dictionary:
	var skill_id := "attack"
	var total := 0.0
	for a in e.ai:
		total += float(a.get("weight", 1))
	if total > 0.0:
		var roll := _rng.randf() * total
		for a in e.ai:
			roll -= float(a.get("weight", 1))
			if roll <= 0.0:
				skill_id = str(a["skill"])
				break
	return {"actor": e, "skill": skill_id, "target": _random_alive(party)}


func _opponents_of(actor) -> Array:
	return enemies if actor.side == Battler.SIDE_PARTY else party


func _random_alive(units: Array):
	var candidates := alive(units)
	if candidates.is_empty():
		return null
	return candidates[_rng.randi_range(0, candidates.size() - 1)]


func _update_outcome() -> void:
	if alive(enemies).is_empty():
		outcome = Outcome.WIN
	elif alive(party).is_empty():
		outcome = Outcome.LOSE
