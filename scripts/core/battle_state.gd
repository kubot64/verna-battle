extends RefCounted
## 1回の戦闘の状態とターン処理。画面は持たない。
## resolve_turn() に味方のコマンドを渡すと、そのターンに起きたことを
## 「出来事の列」（Dictionary の配列）で返す。画面はそれを順に表示するだけ。
##
## 出来事の種類:
##   {"type": "turn_start", "turn": 数}
##   {"type": "action", "actor": uid, "actor_name", "skill": id, "skill_name", "target": uid, "target_name"}
##   {"type": "damage", "target": uid, "target_name", "amount": 数, "hp": 残りHP}
##   {"type": "down", "target": uid, "target_name"}
##   {"type": "battle_end", "outcome": "win" または "lose"}

const Battler = preload("res://scripts/core/battler.gd")
const TurnOrder = preload("res://scripts/core/turn_order.gd")
const Damage = preload("res://scripts/core/damage.gd")

enum Outcome { ONGOING, WIN, LOSE }

var party: Array = []
var enemies: Array = []
var turn: int = 0
var outcome: int = Outcome.ONGOING
var encounter_name: String = ""

## DataLoader（res://scripts/data/data_loader.gd）
var _data
var _rng: RandomNumberGenerator


func _init(data, rng: RandomNumberGenerator) -> void:
	_data = data
	_rng = rng


## 味方全員と、encounter_id の敵の編成で戦闘を始める
func setup(encounter_id: String) -> void:
	party.clear()
	enemies.clear()
	turn = 0
	outcome = Outcome.ONGOING

	var i := 0
	for unit_def in _data.party:
		party.append(_make_battler(unit_def, "p%d" % i, Battler.SIDE_PARTY, unit_def.name))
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
	return events


## 自動対戦用。味方それぞれが手持ちの技からランダムに選び、ランダムな敵を狙う
func auto_party_commands() -> Array:
	var result: Array = []
	for m in party:
		if not m.is_alive() or m.skills.is_empty():
			continue
		var skill_id: String = m.skills[_rng.randi_range(0, m.skills.size() - 1)]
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
	b.strength = unit_def.strength
	b.agility = unit_def.agility
	b.defense = unit_def.defense
	b.weapon_atk = unit_def.weapon_atk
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

	events.append({
		"type": "action",
		"actor": actor.uid, "actor_name": actor.name,
		"skill": skill.id, "skill_name": skill.name,
		"target": target.uid, "target_name": target.name,
	})

	var amount: int = Damage.calc(skill.power, actor, target, _rng, _data.rules)
	target.hp = maxi(0, target.hp - amount)
	events.append({"type": "damage", "target": target.uid, "target_name": target.name, "amount": amount, "hp": target.hp})
	if not target.is_alive():
		events.append({"type": "down", "target": target.uid, "target_name": target.name})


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
