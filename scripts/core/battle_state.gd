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
##   {"type": "resonance", "count": つながった数, "actor_uids": [...], "actor_names": [...], "skill_names": [...], "elements": [...], "element": "fire", "target": uid}
##   {"type": "combo_up", "stage": "used"（なじんできた）か "best"（得意な連携になった）, "skill_names": [前の技, 次の技]}（ターンの終わりに出る）
##   {"type": "damage", "target": uid, "target_name", "amount": 数, "hp": 残りHP, "max_hp", "power": 威力, "linked": 共鳴の2つ目以降か}
##   {"type": "down", "target": uid, "target_name"}
##   {"type": "battle_end", "outcome": "win" または "lose"}
##   {"type": "heal", "target": uid, "target_name", "amount": 数, "hp": 回復後のHP}
##   {"type": "item_gain", "item_name", "amount": 数, "total": 持っている数}（勝ったとき）
## 回復の技・道具の action は "support": true が付く（道具なら "item": 道具のID も）。
##   {"type": "growth", "items": [{"member": uid, "name", "stat", "stat_name", "amount"}]}（戦闘の後。負けても伸びることがある）
## 全体に当たる技の action は "target": "all" になり、damage が相手の数だけ続く。
## 守り（防御・受け流し・構え・煙幕）はターンの初めに、素早さに関係なく先に構える:
##   {"type": "defend", "actor": uid, "actor_name", "skill": id, "skill_name", "kind": guard/parry/stance/smoke, "ki": 残りの気力, "turns": 煙幕の残りターン}
##   {"type": "parry", "kind": "parry" または "stance", "target": uid, "target_name", "attacker": uid}
##     受け流し（無傷）か、構え（よけた。続けて打ち返しの action と damage が来る）
##   {"type": "miss", "target": uid, "target_name", "attacker": uid}（煙幕に隠れた味方への攻撃が外れた）
##   {"type": "smoke_end", "target": uid}（煙幕が切れた）
##   防御で減った damage には "guarded": "guard" が付く。
## ボスの仕掛け:
##   {"type": "blocked", "target": 隠れた敵の uid, "target_name", "cover": 当たった物の uid, "cover_name"}（木箱に阻まれ、木箱に当たる）
##   {"type": "telegraph", "actor": uid, "actor_name", "skill": id, "skill_name", "target": 狙う味方の uid（全体なら ""）, "text": 予告の文}（次のターンに大技が来る）
##   {"type": "fog_warn", "actor": uid, "text"}（次のターンは霧。こちらの攻撃がその敵に外れやすい）
##   {"type": "fog_end", "actor": uid, "text"}（霧が晴れた）
##   {"type": "enrage", "actor": uid, "actor_name", "text"}（HPが半分を切って、狙い方が変わった）
##   {"type": "telegraph_fail", "actor": uid, "actor_name", "text"}（予告した大技が使えなくなった。木箱を全部壊したなど）
##     雑魚の構え（telegraph の charge）では、構えた敵が先に倒れたとき・狙った味方が先に倒れたときに出る。"target" は狙っていた味方の uid
##   {"type": "burrow_warn", "actor": uid, "text"}（次のターン、その敵は地中に潜る。攻撃が当たらず、その敵も動かない）
##   {"type": "burrow_end", "actor": uid, "text"}（地中から出てくる。出てきたターンは無防備で、受けるダメージが増える）
##   miss に "burrow": true が付くと、地中の敵への攻撃が当たらなかった
##   damage に "exposed": true（出てきたばかりで無防備）、"shielded": true（結晶に守られて減った）が付く
##   {"type": "shield_break", "actor": uid, "actor_name", "text"}（守りの結晶が全部壊れた）
##   {"type": "part_break", "actor": 壊れた腕の uid, "actor_name", "skill_name": 止まった技の名前, "text"}（ボスの腕が壊れ、その腕の技が止まった。体も傷つくなら "boss": uid, "boss_name", "amount", "hp" が付く）
##   {"type": "parts_gone", "actor": 腕を全部失ったボスの uid, "actor_name", "text"}（ここから動き方が変わる）
##   {"type": "rebuild", "actor": ボスの uid, "actor_name", "arms": [{"uid", "hp"}], "text"}（HPが半分を切ったターンの終わりに、壊れた腕を一度だけ組み直した）
## ダンジョンの仕掛け（dungeons.json の hazard）:
##   {"type": "hazard_warn", "kind": rockfall/blizzard, "text"}（次のターンに起きる）
##   {"type": "hazard", "kind", "skill": id, "skill_name", "text"}（このターンに起きた。落盤なら続けて味方全員への damage）
##   {"type": "hazard_end", "kind", "text"}（吹雪がやんだ）
## 術と状態:
##   damage に "weak": true（弱点の属性）、"resist": true（耐性）、"poison": true（毒で減った）が付く
##   {"type": "status_add", "target": uid, "target_name", "kind": poison/chill, "name": 毒/凍え, "turns"}
##   {"type": "status_end", "target": uid, "target_name", "kind", "name"}（治った・切れた）
##   {"type": "buff", "actor": uid, "actor_name", "skill_name", "text"}（味方全員に補助）
##   味方全員を回復する術の action は "target" が使った人の uid、"target_name" が "味方全員"、続けて heal が人数ぶん
##   守りの kind "ward"（岩の守り）は味方全員の受けるダメージを減らす
## かばう・影縫い:
##   {"type": "cover", "actor": かばった味方の uid, "actor_name", "target": 狙われていた味方の uid, "target_name"}（続く damage は actor に来る）
##   telegraph_fail に "pinned": true が付くと、影縫いで大技が止まった
##   {"type": "pin_resist", "actor": 敵の uid, "actor_name", "text"}（警戒していて、影縫いが効かなかった）

const Battler = preload("res://scripts/core/battler.gd")
const TurnOrder = preload("res://scripts/core/turn_order.gd")
const Damage = preload("res://scripts/core/damage.gd")
const Awakening = preload("res://scripts/core/awakening.gd")
const PartyProgress = preload("res://scripts/core/party_progress.gd")
const Resonance = preload("res://scripts/core/resonance.gd")
const Growth = preload("res://scripts/core/growth.gd")

enum Outcome { ONGOING, WIN, LOSE }

var party: Array = []
var enemies: Array = []
var turn: int = 0
var outcome: int = Outcome.ONGOING
var encounter_name: String = ""
## 連戦の何巡目か（0が1巡目）
var lap: int = 0
## いま入っているダンジョンのID（閃ける技が変わる）。空ならダンジョンの外
var dungeon_id: String = ""
## 火の嵐が起きるか（お試し戦だけ。本編では切ってある）。
## 火の術と風の術を同じターンに使うと、順番や狙い・技の型に関係なく必ずつながり、敵全体に当たる
var storm_on := false
## お試し戦か。成長・閃き・道具の入手をなくす
var practice := false
## 技の型がつながれば、共鳴が必ず起きるか（火の嵐のお試し戦だけ）
var sure_link := false
## このターンに使った術の属性 -> 威力（連撃は合計）。火の嵐の強さに使う
var _spell_power: Dictionary = {}
## 火の嵐を当てている最中か（火と風の、敵が弱いほうの属性で当たる）
var _storming := false
const STORM_PAIR := {"fire": "wind", "wind": "fire"}
## このターンに済ませた共鳴の判定（"前の人のuid>次の人のuid" -> つながったか）。_roll_link が置く
var _rolls: Dictionary = {}
## このターンに節目に来た技の組み合わせ（combo_up の出来事）
var _combo_news: Array = []

## 連戦を通して残る味方の成長（覚えた技と熟練）
var progress: PartyProgress

## DataLoader（res://scripts/data/data_loader.gd）
var _data
var _rng: RandomNumberGenerator
## この戦闘で開眼した味方の uid。開眼は1戦闘につき1人1回まで
var _awakened: Dictionary = {}
## このターンに続いている共鳴
var _chain := Resonance.Chain.new()
## 共鳴が帯びている属性。つながった技を当てる間だけ置く（_hit が使う）
var _chain_element := ""
## この戦闘で味方が行動した回数・攻撃を受けた回数（戦闘後の成長に使う）
var _actions_used: Dictionary = {}
var _hits_taken: Dictionary = {}
## 敵の uid -> 最後にその敵を攻撃した味方（「狙い返し」の敵が使う）
var _last_attacker: Dictionary = {}
## このターンに守りを構えた味方の uid -> {"skill", "kind", "mult", "nullify", "dodge", "counter"}
var _defending: Dictionary = {}
## 予告した大技（敵の uid -> {"skill": 技のID, "target": 狙う味方の uid（全体なら ""）}）。次のターンはその技だけを使う
var telegraph: Dictionary = {}
## 雑魚の構え: 敵の uid -> 次に大技を構えられるターン
var _charge_due: Dictionary = {}
## 腕を組み直すことになったボス（そのターンの終わりに組み直す）
var _rebuilding: Array = []
## このターンに構えた大技を出そうとしている雑魚の uid -> 狙っている味方の uid。先に倒せば出ない
var _charging: Dictionary = {}
## 影縫いで大技を止められた敵の uid（このターンだけ）
var _pinned: Dictionary = {}
## このターンに予告した大技を出そうとしている、雑魚の構えでない敵（ボス）の uid -> {"skill", "wary"}
var _big_move: Dictionary = {}
## 影縫いで止められて警戒している敵の uid。次に予告する大技は止められない
var _wary: Dictionary = {}
## 影潜みのあと、不意打ちができる味方の uid -> {"turn": 使えるターン, "mult": 威力の倍率}
var ambush: Dictionary = {}
## 煙幕に隠れている味方の uid -> {"turns": 残りターン, "hide": 狙われにくさ, "evade": 攻撃が外れる率}
var smoke: Dictionary = {}
## 味方の状態（uid -> {"poison": 残りターン, "chill": 残りターン}）。毒はターンの終わりにHPが減り、凍えは気力がたまらない
var status: Dictionary = {}
## 味方への補助（uid -> {"agility": 足した素早さ, "sight": 霧でも外さない, "turns": 残りターン}）
var buffs: Dictionary = {}
const STATUS_NAMES := {"poison": "毒", "chill": "凍え"}
## このダンジョンの仕掛け（DungeonDef.hazard）。setup で dungeon_id から読む
var hazard: Dictionary = {}
## 落盤を起こす見えない相手（ダメージの計算に使う）
var _hazard_actor = null


func _init(data, rng: RandomNumberGenerator, party_progress: PartyProgress = null) -> void:
	_data = data
	_rng = rng
	progress = party_progress if party_progress != null else PartyProgress.new()


## 味方全員と、encounter_id の敵の編成で戦闘を始める。
## lap は連戦の何巡目か（0が1巡目）。巡るたびに敵が強くなる（battle_rules.json の enemy_*_per_lap）。
## carry_hp が true なら、前の戦闘のHPを持ち越して始める（ダンジョン）。
## そのとき、生きていた味方は最大HPの dungeon_rest_heal 割だけ休んで回復し、
## 倒れていた味方は最大HPの dungeon_revive_ratio 割で起き上がる。
## rest_heal を 0 以上で渡すと、休んで回復する割合を dungeon_rest_heal の代わりにそれにする（ボスの前の一息）。
func setup(encounter_id: String, lap: int = 0, carry_hp: bool = false, rest_heal: float = -1.0) -> void:
	party.clear()
	enemies.clear()
	turn = 0
	outcome = Outcome.ONGOING
	_awakened.clear()
	smoke.clear()
	status.clear()
	buffs.clear()
	telegraph.clear()
	_charge_due.clear()
	_rebuilding.clear()
	_charging.clear()
	_pinned.clear()
	_big_move.clear()
	_wary.clear()
	ambush.clear()
	_actions_used.clear()
	_hits_taken.clear()
	_last_attacker.clear()
	hazard = {}
	for g in _data.dungeons:
		if g.id == dungeon_id:
			hazard = g.hazard
	_hazard_actor = null
	if hazard.get("kind", "") == "rockfall":
		_hazard_actor = Battler.new()
		_hazard_actor.uid = "hazard"
		_hazard_actor.name = str(hazard.get("name", "落盤"))
		_hazard_actor.side = Battler.SIDE_ENEMY
		_hazard_actor.max_hp = 1
		_hazard_actor.hp = 1
		_hazard_actor.strength = int(hazard.get("strength", 16)) + int(round(lap * float(_data.rules.get("enemy_strength_per_lap", 0.0))))
		_hazard_actor.weapon_atk = int(hazard.get("weapon", 10))

	progress.init_items(_data.rules.get("item_start", {}))
	var i := 0
	for unit_def in lineup_defs():
		var member = _make_battler(unit_def, "p%d" % i, Battler.SIDE_PARTY, unit_def.name)
		member.skills = progress.skills_for(unit_def.id, unit_def.skills)
		# 戦闘後の成長で伸びたぶんを足す
		member.max_hp += progress.get_bonus(unit_def.id, "max_hp")
		member.hp = member.max_hp
		if carry_hp and progress.carry_hp.has(unit_def.id):
			var before: int = int(progress.carry_hp[unit_def.id])
			if before <= 0:
				member.hp = maxi(1, roundi(member.max_hp * float(_data.rules.get("dungeon_revive_ratio", 0.25))))
			else:
				var rest: float = rest_heal if rest_heal >= 0.0 else float(_data.rules.get("dungeon_rest_heal", 0.15))
				member.hp = mini(member.max_hp, before + roundi(member.max_hp * rest))
		member.strength += progress.get_bonus(unit_def.id, "strength")
		member.agility += progress.get_bonus(unit_def.id, "agility")
		member.defense += progress.get_bonus(unit_def.id, "defense")
		party.append(member)
		i += 1

	if encounter_id == "":
		# 敵は呼んだ側が足す（お試し戦）
		return
	var enc = _data.find_encounter(encounter_id)
	if enc == null:
		return
	encounter_name = enc.name
	self.lap = lap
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
		var enemy = _make_battler(unit_def, "e%d" % i, Battler.SIDE_ENEMY, display_name)
		_scale_for_lap(enemy, lap)
		enemies.append(enemy)
		i += 1
	_match_growth()


## 出撃する3人の定義（progress.lineup の順）。読めない ID は飛ばし、足りなければ並び順の初めから埋める
func lineup_defs() -> Array:
	var out: Array = []
	for member_id in progress.lineup:
		for d in _data.party:
			if d.id == str(member_id) and not out.has(d):
				out.append(d)
	for d in _data.party:
		if out.size() >= 3:
			break
		if not out.has(d):
			out.append(d)
	return out


## 巡目に合わせて敵を強くする。最大HPは割合で、腕力・武器・守り・素早さは足し算で上げる
func _scale_for_lap(enemy, lap: int) -> void:
	if lap <= 0:
		return
	var rules: Dictionary = _data.rules
	enemy.max_hp = int(round(enemy.max_hp * (1.0 + lap * float(rules.get("enemy_hp_per_lap", 0.0)))))
	enemy.hp = enemy.max_hp
	enemy.strength += int(round(lap * float(rules.get("enemy_strength_per_lap", 0.0))))
	enemy.weapon_atk += int(round(lap * float(rules.get("enemy_weapon_per_lap", 0.0))))
	enemy.defense += int(round(lap * float(rules.get("enemy_defense_per_lap", 0.0))))
	enemy.agility += int(round(lap * float(rules.get("enemy_agility_per_lap", 0.0))))


## 育った3人に合わせて手ごわくなるボス（gimmick の match_growth）。
## 出撃する3人の攻める力（腕力＋武器）と最大HPの平均が、もとにした値（attack と hp）を超えたぶんの rate だけ、
## 敵全員のHPと攻める力を割合で上げる。もとの強さより弱くはならない。rate は1より小さく、育てたほうが楽なのは変わらない
func _match_growth() -> void:
	for boss in enemies:
		var want: Dictionary = boss.gimmick.get("match_growth", {})
		if want.is_empty() or party.is_empty():
			continue
		var attack := 0.0
		var life := 0.0
		for m in party:
			attack += float(m.strength + m.weapon_atk) / party.size()
			life += float(m.max_hp) / party.size()
		var rate: float = float(want.get("rate", 0.0))
		var tough: float = 1.0 + rate * maxf(attack / float(want["attack"]) - 1.0, 0.0)
		var power: float = 1.0 + rate * maxf(life / float(want["hp"]) - 1.0, 0.0)
		for e in enemies:
			# くり返し挑んで強くなったぶん（_scale_for_lap）とは重ねず、大きいほうだけを使う
			var base = _data.enemies[e.def_id]
			e.max_hp = maxi(e.max_hp, roundi(base.max_hp * tough))
			e.hp = e.max_hp
			e.strength = maxi(e.strength, roundi((base.strength + base.weapon_atk) * power) - e.weapon_atk)
		return


## 1ターン分を処理する。party_commands は {"actor", "skill", "target"} の配列
func resolve_turn(party_commands: Array) -> Array:
	var events: Array = []
	if outcome != Outcome.ONGOING:
		return events

	turn += 1
	events.append({"type": "turn_start", "turn": turn})
	_chain.reset()
	_spell_power.clear()
	_defending.clear()
	_charging.clear()
	_pinned.clear()
	_big_move.clear()

	# 行動する者の uid -> コマンドの配列（ボスは1ターンに2回動く）
	var commands: Dictionary = {}
	for c in party_commands:
		# 守りの技は、素早さに関係なくターンの初めに構える
		if _start_defense(c, events):
			continue
		commands[c["actor"].uid] = [c]
	for e in enemies:
		if e.is_alive() and e.actions > 0:
			var list: Array = []
			if _burrow_on(e, turn):
				# 地中に潜っている間は動かない
				commands[e.uid] = list
				continue
			if telegraph.has(e.uid):
				# 予告した大技は、そのターンそれだけを使う
				var planned: Dictionary = telegraph[e.uid]
				var aim = _find_member(str(planned.get("target", "")))
				if aim == null or not aim.is_alive():
					aim = _enemy_target(e)
				list.append({"actor": e, "skill": planned["skill"], "target": aim, "telegraphed": true})
				if _is_charge(e):
					_charging[e.uid] = str(planned.get("target", ""))
				else:
					_big_move[e.uid] = planned
				telegraph.erase(e.uid)
			else:
				# 木箱の陰に隠れている間は、動きが少ない（covered_actions）
				var times: int = e.actions
				if e.gimmick.has("covered_actions") and _cover_of(e) != null:
					times = int(e.gimmick["covered_actions"])
				# 腕の残っているボスは、腕が代わりに動くぶん、体の動きが少ない（armed_actions）
				if e.gimmick.has("armed_actions") and not arms_of(e).is_empty():
					times = int(e.gimmick["armed_actions"])
				for _i in times:
					list.append(_choose_enemy_command(e))
				# 1人への連続攻撃（focus）: そのターンは全部同じ味方を狙う
				if e.gimmick.get("focus", false) and list.size() > 1:
					for c in list:
						c["target"] = list[0]["target"]
			commands[e.uid] = list

	# ダンジョンの仕掛け: 落盤は守りを構えたあと、だれよりも先に来る。吹雪はこのターンの気力が増えない
	_run_hazard(events)
	var spread: float = float(_data.rules.get("speed_spread", 0.2))
	var order: Array = TurnOrder.order(party + enemies, _rng, spread)
	# 大技を構えた雑魚は最後に動く（味方3人の全員に、先に倒す機会がある）
	for e in enemies:
		if _charging.has(e.uid) and order.has(e):
			order.erase(e)
			order.append(e)
	# 影縫いは、素早さに関係なく最初に動く（ボスの大技より先に当てるため）
	for m in party:
		if _uses_pin(m, commands):
			order.erase(m)
			order.push_front(m)
	if outcome != Outcome.ONGOING:
		order.clear()
	_rolls.clear()
	var pulled := false
	while not order.is_empty():
		var actor = order.pop_front()
		if not commands.has(actor.uid):
			continue
		# 味方の番が来たら、つながる順の1人目を先に動かす（引き寄せられて動く味方は、もう順番が決まっている）
		if actor.side == Battler.SIDE_PARTY and not pulled:
			var opener = _pick_opener(actor, order, commands)
			if opener != actor:
				order.erase(opener)
				order.push_front(actor)
				actor = opener
		pulled = false
		for cmd in commands[actor.uid]:
			if not actor.is_alive():
				break
			_execute(cmd, events)
			_update_outcome()
			if outcome != Outcome.ONGOING:
				break
		if outcome != Outcome.ONGOING:
			break
		if actor.side == Battler.SIDE_PARTY:
			pulled = _pull_resonance_partner(order, commands)

	events.append_array(_combo_news)
	_combo_news.clear()
	if outcome != Outcome.ONGOING:
		events.append({"type": "battle_end", "outcome": "win" if outcome == Outcome.WIN else "lose"})
		# 次の戦闘へ持ち越すHP（ダンジョンで使う）
		for m in party:
			progress.carry_hp[m.def_id] = m.hp
		if outcome == Outcome.WIN:
			var gains: Dictionary = {} if practice else _data.rules.get("item_gain_on_win", {})
			for item_id in gains:
				var got: int = progress.add_item(item_id, int(gains[item_id]), int(_data.rules.get("item_max", 5)))
				if got > 0 and _data.items.has(item_id):
					events.append({"type": "item_gain", "item_name": _data.items[item_id].name,
						"amount": got, "total": progress.item_count(item_id)})
		# 負けても経験は残る（伸びる確率は growth_lose_scale 倍）
		var items: Array = [] if practice else Growth.apply(self, _data.rules, outcome == Outcome.WIN)
		if not items.is_empty():
			events.append({"type": "growth", "items": items})
	else:
		var regen: int = 0 if _blizzard_now() else int(_data.rules.get("ki_regen_per_turn", 1))
		for m in party:
			if m.is_alive() and not _has_status(m, "chill"):
				m.ki = mini(m.ki + regen, m.max_ki)
		_tick_status(events)
		_tick_buffs(events)
		_update_outcome()
		# 煙幕の残りを減らす。倒れた味方の煙幕も消す
		for uid in smoke.keys():
			var member = _find_member(uid)
			smoke[uid]["turns"] = int(smoke[uid]["turns"]) - 1
			if int(smoke[uid]["turns"]) <= 0 or member == null or not member.is_alive():
				smoke.erase(uid)
				events.append({"type": "smoke_end", "target": uid})
		_rebuild_arms(events)
		_plan_telegraphs(events)
		_plan_charges(events)
		_plan_fog(events)
		_plan_burrow(events)
		_plan_hazard(events)
		events.append({"type": "ki_regen"})
	return events


## 守りの技なら、ここで気力を払って構え、true を返す。気力が足りなければ false（ふつうに攻撃する）
func _start_defense(cmd: Dictionary, events: Array) -> bool:
	if cmd.has("item"):
		return false
	var actor = cmd["actor"]
	var skill = _data.skills.get(cmd.get("skill", ""))
	if skill == null or skill.defend.is_empty() or not actor.is_alive():
		return false
	if actor.ki < skill.cost:
		cmd["skill"] = "attack"
		return false
	actor.ki = mini(actor.ki - skill.cost + int(skill.defend.get("ki", 0)), actor.max_ki)
	var kind: String = str(skill.defend.get("kind", "guard"))
	if kind == "ward":
		# 岩の守り: 味方全員の受けるダメージを減らす（受け流し・構え・もっと強い守りはそのまま）
		var mult := float(skill.defend.get("mult", 0.6))
		for m in alive(party):
			var cur: Dictionary = _defending.get(m.uid, {})
			if cur.is_empty():
				_defending[m.uid] = {"skill": skill.id, "kind": "ward", "mult": mult, "nullify": false, "dodge": false, "counter": ""}
			elif not cur.get("nullify", false) and not cur.get("dodge", false) and float(cur.get("mult", 1.0)) > mult:
				cur["mult"] = mult
	elif kind == "smoke":
		smoke[actor.uid] = {
			"turns": int(skill.defend.get("turns", 3)),
			"hide": float(skill.defend.get("hide", 0.8)),
			"evade": float(skill.defend.get("evade", 0.4)),
		}
	else:
		_defending[actor.uid] = {
			"skill": skill.id, "kind": kind,
			"mult": float(skill.defend.get("mult", 1.0)),
			"nullify": bool(skill.defend.get("nullify", false)),
			"cover": kind == "cover",
			"dodge": bool(skill.defend.get("dodge", false)),
			"counter": str(skill.defend.get("counter", "")),
		}
		if skill.defend.has("ambush"):
			ambush[actor.uid] = {"turn": turn + 1, "mult": float(skill.defend["ambush"])}
	progress.add_use(actor.def_id, skill.id)
	_actions_used[actor.uid] = int(_actions_used.get(actor.uid, 0)) + 1
	events.append({
		"type": "defend", "kind": kind,
		"actor": actor.uid, "actor_name": actor.name,
		"skill": skill.id, "skill_name": skill.name,
		"ki": actor.ki, "turns": int(smoke[actor.uid]["turns"]) if kind == "smoke" else 0,
	})
	return true


## 画面に出す技の名前。「攻撃」は武器の系統ごとに呼び名を変える（battle_rules.json の attack_names）
func skill_name(actor, skill) -> String:
	if skill.id == "attack":
		var names: Dictionary = _data.rules.get("attack_names", {})
		if names.has(actor.weapon_family):
			return str(names[actor.weapon_family])
	return skill.name


## 味方がいまこの技を使えるか（気力が足りるか）
func can_use(member, skill_id: String) -> bool:
	var skill = _data.skills.get(skill_id)
	return skill != null and member.ki >= skill.cost


## 自動対戦用。味方それぞれが手持ちの技からランダムに選び、ランダムな敵を狙う。
## 回復の技は、HPが半分を切った味方がいるときだけ使う。
## HPが3割を切った味方がいて傷薬があれば、半分の確率で傷薬を使う
func auto_party_commands() -> Array:
	var result: Array = []
	var items_left: Dictionary = progress.items.duplicate()
	var plan := _auto_counters()
	for m in party:
		if not m.is_alive() or m.skills.is_empty():
			continue
		if plan["by"].has(m.uid):
			result.append(plan["by"][m.uid])
			continue
		var hurt = _heal_target(m, null)
		var hurt_ratio: float = float(hurt.hp) / hurt.max_hp if hurt != null else 1.0
		if hurt_ratio < 0.3 and int(items_left.get("salve", 0)) > 0 and _rng.randf() < 0.5:
			items_left["salve"] = int(items_left["salve"]) - 1
			result.append({"actor": m, "item": "salve", "target": hurt})
			continue
		# 大技の予告が出ていたら、たいてい守る（全体なら全員、1人なら狙われた者だけ。守りの技が使えればそれを）
		var aimed := false
		for e_uid in telegraph:
			var aim_uid: String = str(telegraph[e_uid].get("target", ""))
			if (aim_uid == "" or aim_uid == m.uid) and not plan["safe"].has(e_uid):
				aimed = true
		# 落盤の予告も、全員に来る大技と同じに扱う
		if hazard_next().get("kind", "") == "rockfall":
			aimed = true
		if aimed and _rng.randf() < 0.8:
			# 岩の守りが使えれば、全員を守る
			var wards: Array = m.skills.filter(func(s): return can_use(m, s) and _data.skills[s].defend.get("kind", "") == "ward")
			if not wards.is_empty():
				result.append({"actor": m, "skill": wards[0], "target": null})
				continue
			var own: Array = m.skills.filter(func(s): return can_use(m, s) and s != "guard" and _data.skills[s].defend.get("kind", "") in ["parry", "stance", "veil"])
			var only_one := false
			for e_uid in telegraph:
				if str(telegraph[e_uid].get("target", "")) == m.uid:
					only_one = true
			result.append({"actor": m, "skill": own[0] if (only_one and not own.is_empty()) else "guard", "target": null})
			continue
		# 敵がみな地中に潜るターンは、攻撃が当たらないので、たいてい守って気力をためる
		var foes: Array = alive(enemies).filter(func(e): return not e.is_prop())
		if not foes.is_empty() and foes.all(func(e): return _burrow_on(e, turn + 1)) and _rng.randf() < 0.8:
			result.append({"actor": m, "skill": "guard", "target": null})
			continue
		# 出てきたばかりで無防備な敵には、いちばん強い技を当てる
		var open_foes: Array = exposed_next()
		if not open_foes.is_empty() and _rng.randf() < 0.8:
			var strong: Array = m.skills.filter(func(s): return can_use(m, s) and _data.skills[s].defend.is_empty() and _data.skills[s].target == "single")
			if not strong.is_empty():
				strong.sort_custom(func(a, b): return _data.skills[a].power > _data.skills[b].power)
				result.append({"actor": m, "skill": strong[0], "target": open_foes[0]})
				continue
		# 霧のターンは、半分くらい守りに回す
		if not fogged_next().is_empty() and _rng.randf() < 0.5:
			result.append({"actor": m, "skill": "guard", "target": null})
			continue
		# 守りの技は、自分のHPが4割を切ったときに半分の確率で使う（煙幕は誰かが弱っているとき）
		var own_ratio: float = float(m.hp) / m.max_hp
		var defenses: Array = m.skills.filter(func(s): return can_use(m, s) and not _data.skills[s].defend.is_empty())
		if not defenses.is_empty() and minf(own_ratio, hurt_ratio) < 0.4 and _rng.randf() < 0.5:
			var pick: String = defenses[_rng.randi_range(0, defenses.size() - 1)]
			# かばうのは、自分に余裕があって仲間が弱っているとき。自分が弱っていれば防御
			if _data.skills[pick].defend.get("kind", "") == "cover":
				result.append({"actor": m, "skill": "guard" if own_ratio < 0.4 else pick, "target": null})
				continue
			if (_data.skills[pick].defend.get("kind", "") == "smoke" and not smoke.has(m.uid)) or own_ratio < 0.4:
				result.append({"actor": m, "skill": pick, "target": null})
				continue
		# 味方全員の回復・状態を消す術: 2人以上が弱っているか、状態にかかった味方がいるとき
		var party_heals: Array = m.skills.filter(func(s): return can_use(m, s) and _data.skills[s].target == "party" and (_data.skills[s].heal > 0 or _data.skills[s].cleanse))
		if not party_heals.is_empty():
			var weak_count: int = alive(party).filter(func(u): return float(u.hp) / u.max_hp < 0.55).size()
			var afflicted: bool = not status.is_empty() and party_heals.any(func(s): return _data.skills[s].cleanse)
			if weak_count >= 2 or (afflicted and _rng.randf() < 0.6):
				result.append({"actor": m, "skill": party_heals[party_heals.size() - 1], "target": null})
				continue
		# 補助の術（追い風・鷹の目）: かかっていなければ、ときどき使う
		var helps: Array = m.skills.filter(func(s): return can_use(m, s) and not _data.skills[s].buff.is_empty())
		if not helps.is_empty() and buffs.is_empty() and _rng.randf() < 0.45:
			result.append({"actor": m, "skill": helps[_rng.randi_range(0, helps.size() - 1)], "target": null})
			continue
		var usable: Array = m.skills.filter(func(s): return can_use(m, s) and _data.skills[s].defend.is_empty() and _data.skills[s].target != "party" and (_data.skills[s].target != "ally" or hurt_ratio < 0.5))
		if usable.is_empty():
			usable = ["attack"]
		var skill_id: String = usable[_rng.randi_range(0, usable.size() - 1)]
		var target = hurt if _data.skills[skill_id].target == "ally" else _random_alive(enemies)
		# 属性の術は、弱点の敵がいればそれを狙う
		var el: String = _data.skills[skill_id].element
		if el != "" and _data.skills[skill_id].target == "single":
			var weak_foes: Array = alive(enemies).filter(func(e): return e.weak.has(el))
			if not weak_foes.is_empty():
				target = weak_foes[_rng.randi_range(0, weak_foes.size() - 1)]
		result.append({"actor": m, "skill": skill_id, "target": target})
	return result


## 自動対戦用。予告された大技を、影縫いで止めるか、かばって受けるかを先に決める。
## "by": 味方の uid -> コマンド、"safe": 任せたのでほかの味方が守らなくてよい敵の uid
func _auto_counters() -> Dictionary:
	var by: Dictionary = {}
	var safe: Dictionary = {}
	for m in alive(party):
		for skill_id in m.skills:
			var skill = _data.skills[skill_id]
			var covers: bool = skill.defend.get("kind", "") == "cover"
			if not (skill.pin or covers) or not can_use(m, skill_id) or by.has(m.uid):
				continue
			for e in alive(enemies):
				if not telegraph.has(e.uid) or safe.has(e.uid):
					continue
				var aim_uid: String = str(telegraph[e.uid].get("target", ""))
				if skill.pin and (telegraph[e.uid].get("wary", false) or not _telegraph_ready(e)):
					continue
				if covers and (aim_uid == "" or aim_uid == m.uid or float(m.hp) / m.max_hp < 0.4):
					continue
				if _rng.randf() < 0.8:
					by[m.uid] = {"actor": m, "skill": skill_id, "target": e if skill.pin else null}
					safe[e.uid] = true
					break
	return {"by": by, "safe": safe}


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
	b.size = unit_def.size
	b.actions = unit_def.actions
	b.target_rule = unit_def.target_rule
	b.color = unit_def.color
	b.skills.assign(unit_def.skills)
	b.ai = unit_def.ai
	b.gimmick = unit_def.gimmick
	b.weak = unit_def.weak
	b.resist = unit_def.resist
	return b


func _execute(cmd: Dictionary, events: Array) -> void:
	var actor = cmd["actor"]
	# 影縫いで大技を止められた: 雑魚はそのターン動けず、ボスはいつもの行動を1回だけする
	if cmd.get("telegraphed", false):
		_big_move.erase(actor.uid)
		if _pinned.has(actor.uid):
			if _is_charge(actor):
				return
			cmd = _choose_enemy_command(actor)
	# 木箱投げのように木箱が要る大技は、木箱が全部壊れていたら使えない。いつもの行動にする
	if cmd.get("telegraphed", false) and not _telegraph_ready(actor):
		events.append({"type": "telegraph_fail", "actor": actor.uid, "actor_name": actor.name,
			"target": cmd["target"].uid if cmd.get("target") != null else "",
			"text": str(actor.gimmick["telegraph"].get("fail", ""))})
		cmd = _choose_enemy_command(actor)
	# 雑魚の構え: 狙った味方がもう倒れていたら空振り（予告していない味方には当てない）
	if _charging.has(actor.uid):
		var aimed_uid: String = _charging[actor.uid]
		_charging.erase(actor.uid)
		var aimed = _find_member(aimed_uid)
		# 全員に当たる大技（狙いが ""）は、空振りしない
		if aimed_uid != "" and (aimed == null or not aimed.is_alive()):
			_charge_failed(actor, aimed_uid, "lost", events)
			return
	if cmd.has("item"):
		if _use_item(actor, str(cmd["item"]), cmd.get("target"), events):
			return
		# 道具が切れていたら、いつもの攻撃にする
		cmd = {"actor": actor, "skill": "attack", "target": null}
	var skill = _data.skills.get(cmd["skill"])
	if skill == null:
		push_error("技がありません: %s" % cmd["skill"])
		return

	# 気力を払う。足りなければ気力を使わない「攻撃」に切り替える
	if actor.side == Battler.SIDE_PARTY:
		if actor.ki < skill.cost:
			skill = _data.skills.get("attack")
		actor.ki -= skill.cost
		# 攻撃は気力を使わず、逆に気力をためる（強い技へつなぐため）
		if skill.id == "attack" and not _blizzard_now() and not _has_status(actor, "chill"):
			actor.ki = mini(actor.ki + int(_data.rules.get("ki_gain_on_attack", 1)), actor.max_ki)

	# 回復の技
	if skill.target == "ally":
		_use_heal_skill(actor, skill, cmd.get("target"), events)
		return
	# 味方全員への術（回復・状態を消す・補助）
	if skill.target == "party":
		_use_party_skill(actor, skill, events)
		return

	# 狙った相手がもう倒れていたら（または味方を指していたら）、生きている相手に狙いを移す
	var target = cmd.get("target")
	if target == null or not target.is_alive() or target.side == actor.side:
		target = _random_alive(_opponents_of(actor))
		if target == null:
			return
	# 木箱に隠れた敵は狙えない。代わりに木箱に当たる（影縫いは影に届く）
	if actor.side == Battler.SIDE_PARTY and skill.target != "all" and not skill.pin:
		var cover = _cover_of(target)
		if cover != null:
			events.append({"type": "blocked", "target": target.uid, "target_name": target.name, "cover": cover.uid, "cover_name": cover.name})
			target = cover

	# 開眼: 味方が技を使うとき、派生した新しい技を閃くことがある
	if actor.side == Battler.SIDE_PARTY and not practice and not _awakened.has(actor.uid):
		var new_id: String = Awakening.try_awaken(actor, skill.id, target, _data.derivations, progress, _rng, _data.rules, dungeon_id)
		var new_skill = _data.skills.get(new_id) if new_id != "" else null
		if new_skill != null:
			_awakened[actor.uid] = true
			progress.learn(actor.def_id, new_id)
			actor.skills.append(new_id)
			events.append({
				"type": "awaken",
				"actor": actor.uid, "actor_name": actor.name,
				"from_name": skill_name(actor, skill),
				"skill": new_skill.id, "skill_name": new_skill.name,
			})
			skill = new_skill

	if actor.side == Battler.SIDE_PARTY:
		progress.add_use(actor.def_id, skill.id)
		_actions_used[actor.uid] = int(_actions_used.get(actor.uid, 0)) + 1

	if storm_on and actor.side == Battler.SIDE_PARTY and skill.target == "single":
		if skill.element != "":
			_spell_power[skill.element] = skill.power * skill.hits
		if _makes_storm(skill):
			_fire_storm(actor, skill, events)
			return

	# 全体に当たる技
	if skill.target == "all":
		var targets: Array = alive(_opponents_of(actor)).filter(func(t): return _cover_of(t) == null)
		events.append({
			"type": "action",
			"actor": actor.uid, "actor_name": actor.name,
			"skill": skill.id, "skill_name": skill_name(actor, skill),
			"target": "all", "target_name": "味方全員" if actor.side == Battler.SIDE_ENEMY else "敵全員",
			"ki": actor.ki,
		})
		_update_chain(actor, skill, null, events)
		for t in targets:
			_hit(actor, skill, t, skill.power, false, events)
		# はじけ飛ぶ技: 使った者は、そこで倒れる
		if skill.self_down and actor.is_alive():
			actor.hp = 0
			events.append({"type": "down", "target": actor.uid, "target_name": actor.name})
		return

	events.append({
		"type": "action",
		"actor": actor.uid, "actor_name": actor.name,
		"skill": skill.id, "skill_name": skill_name(actor, skill),
		"target": target.uid, "target_name": target.name,
		"ki": actor.ki,
	})

	var linked := _update_chain(actor, skill, target, events)
	var power: float = skill.power
	if linked:
		power *= float(_data.rules.get("resonance_power", 1.2))
		# 属性を帯びた共鳴なら、属性のない技にもその属性が乗る
		_chain_element = _chain.element
	# 影潜みの次のターンは、不意打ちで威力が上がる
	if actor.side == Battler.SIDE_PARTY and _ambush_ready(actor):
		power *= float(ambush[actor.uid]["mult"])
	var landed := false
	# 連撃（hits）は、同じ相手に続けて当てる。守りは1回ごとに効く
	for n in skill.hits:
		if not target.is_alive() or not actor.is_alive():
			break
		# 仲間がかばっていれば、代わりにその仲間に当たる
		var struck = _cover_for(actor, target)
		if struck != target and n == 0:
			events.append({"type": "cover", "actor": struck.uid, "actor_name": struck.name, "target": target.uid, "target_name": target.name})
		var before := events.size()
		_hit(actor, skill, struck, roundi(power), linked, events)
		# 連撃は何回目の当たりかを付ける（画面で「1回目」「2回目」と分けて見せる）
		if skill.hits > 1:
			for k in range(before, events.size()):
				if events[k]["type"] == "damage" and events[k]["target"] == struck.uid:
					events[k]["hit_no"] = n + 1
					events[k]["hit_total"] = skill.hits
					break
		if skill.pin:
			landed = landed or events[before]["type"] == "damage"
	_chain_element = ""
	if landed and target.is_alive():
		_pin(target, skill, events)


## この味方が、いま影縫い（素早さに関係なく最初に動く技）を使うところか。気力が足りなければ通常攻撃になるので違う
func _uses_pin(m, commands: Dictionary) -> bool:
	if not commands.has(m.uid) or commands[m.uid].is_empty():
		return false
	var skill = _data.skills.get(commands[m.uid][0].get("skill", ""))
	return skill != null and skill.pin and m.ki >= skill.cost


## 影縫いが当たった: その敵がこのターンに出そうとしている大技を止める。
## 雑魚の構えは必ず止まる。ボスは一度止めると警戒し、次に予告する大技は止められない
func _pin(target, skill, events: Array) -> void:
	if _charging.has(target.uid):
		_pinned[target.uid] = true
		_charge_failed(target, _charging[target.uid], "stop", events)
		events[-1]["pinned"] = true
		_charging.erase(target.uid)
		return
	if not _big_move.has(target.uid) or not _telegraph_ready(target):
		return
	var planned: Dictionary = _big_move[target.uid]
	if planned.get("wary", false):
		events.append({"type": "pin_resist", "actor": target.uid, "actor_name": target.name,
			"text": "%sは警戒していて、%sでは止まらない" % [target.name, skill.name]})
		return
	_pinned[target.uid] = true
	_big_move.erase(target.uid)
	_wary[target.uid] = true
	events.append({"type": "telegraph_fail", "pinned": true, "actor": target.uid, "actor_name": target.name,
		"target": str(planned.get("target", "")),
		"text": "%sで、%sの%sが止まった" % [skill.name, target.name, _data.skills[planned["skill"]].name]})


## 敵の1人狙いの攻撃を、代わりに受ける味方（かばう）。いなければ target のまま。
## 狙われた味方が自分でよける・受け流すなら、任せる
func _cover_for(actor, target):
	if actor.side != Battler.SIDE_ENEMY or target.side != Battler.SIDE_PARTY:
		return target
	var own: Dictionary = _defending.get(target.uid, {})
	if own.get("nullify", false) or own.get("dodge", false) or own.get("cover", false):
		return target
	for m in alive(party):
		if m != target and _defending.get(m.uid, {}).get("cover", false):
			return m
	return target


## 影潜みの次のターンか（不意打ちができる）
func _ambush_ready(actor) -> bool:
	return int(ambush.get(actor.uid, {}).get("turn", -1)) == turn


## この技で火の嵐になるか: いま続いている共鳴に、火と風のもう片方が入っている
func _makes_storm(skill) -> bool:
	return storm_on and skill.target == "single" and _chain.count > 0 \
		and STORM_PAIR.has(skill.element) and _chain.elements.has(STORM_PAIR[skill.element])


## 火の嵐: 火と風を合わせた威力で、敵全員に当たる。共鳴はここで締めくくる
func _fire_storm(actor, skill, events: Array) -> void:
	var targets: Array = alive(enemies).filter(func(t): return _cover_of(t) == null)
	events.append({
		"type": "action", "storm": true,
		"actor": actor.uid, "actor_name": actor.name,
		"skill": skill.id, "skill_name": skill_name(actor, skill),
		"target": "all", "target_name": "敵全員",
		"ki": actor.ki,
	})
	_add_link(actor, skill, "all", events)
	events[-1]["storm"] = true
	var both: float = float(_spell_power.get("fire", 0)) + float(_spell_power.get("wind", 0))
	var power := roundi(both * float(_data.rules.get("storm_power", 0.7)))
	_storming = true
	for t in targets:
		var before := events.size()
		_hit(actor, skill, t, power, true, events)
		for k in range(before, events.size()):
			events[k]["storm"] = true
	_storming = false
	_chain.reset()


## 回復の技。狙った味方が倒れていたら、HPの割合が一番低い味方を回復する
func _use_heal_skill(actor, skill, target, events: Array) -> void:
	target = _heal_target(actor, target)
	if actor.side == Battler.SIDE_PARTY:
		progress.add_use(actor.def_id, skill.id)
		_actions_used[actor.uid] = int(_actions_used.get(actor.uid, 0)) + 1
	events.append({
		"type": "action", "support": true,
		"actor": actor.uid, "actor_name": actor.name,
		"skill": skill.id, "skill_name": skill_name(actor, skill),
		"target": target.uid, "target_name": target.name,
		"ki": actor.ki,
	})
	# 回復は共鳴をそこで途切れさせる
	_update_chain(actor, skill, null, events)
	_heal(target, heal_amount(actor, skill, target), events)


## 道具を使う。持っていなければ false を返す
func _use_item(actor, item_id: String, target, events: Array) -> bool:
	var item = _data.items.get(item_id)
	if item == null or progress.item_count(item_id) <= 0:
		return false
	progress.items[item_id] = progress.item_count(item_id) - 1
	target = _heal_target(actor, target)
	events.append({
		"type": "action", "support": true, "item": item_id,
		"actor": actor.uid, "actor_name": actor.name,
		"skill": "", "skill_name": item.name,
		"target": target.uid, "target_name": target.name,
		"ki": actor.ki,
	})
	_update_chain(actor, null, null, events)
	_heal(target, item.heal + roundi(item.heal_ratio * target.max_hp), events)
	return true


## 回復する相手。狙った味方が生きていればその味方、いなければHPの割合が一番低い味方
func _heal_target(actor, target):
	if target != null and target.is_alive() and target.side == actor.side:
		return target
	var side_units: Array = party if actor.side == Battler.SIDE_PARTY else enemies
	var best = null
	for u in alive(side_units):
		if best == null or float(u.hp) / u.max_hp < float(best.hp) / best.max_hp:
			best = u
	return best


## 回復の技の回復量の目安（乱数の前）。決まった量＋相手の最大HPの割合＋使い慣れたぶん
func heal_amount(actor, skill, target) -> int:
	var mastery_bonus: int = 0
	if actor.side == Battler.SIDE_PARTY:
		mastery_bonus = mini(progress.get_mastery(actor.def_id, skill.id) * int(_data.rules.get("heal_per_mastery", 1)),
			int(_data.rules.get("heal_mastery_max", 20)))
	return skill.heal + roundi(skill.heal_ratio * target.max_hp) + mastery_bonus


func _heal(target, base: int, events: Array) -> void:
	var spread: float = float(_data.rules.get("heal_spread", 0.1))
	var amount: int = maxi(1, roundi(base * _rng.randf_range(1.0 - spread, 1.0 + spread)))
	amount = mini(amount, target.max_hp - target.hp)
	target.hp += amount
	events.append({"type": "heal", "target": target.uid, "target_name": target.name, "amount": amount, "hp": target.hp})


## 1体にダメージを与え、出来事を足す
func _hit(actor, skill, target, power: int, linked: bool, events: Array) -> void:
	var guarded := ""
	# 霧に隠れた敵には、こちらの攻撃が外れやすい
	if actor.side == Battler.SIDE_PARTY and _fog_on(target, turn) and not _has_sight(actor) and _rng.randf() < float(target.gimmick["fog"].get("miss", 0.5)):
		events.append({"type": "miss", "target": target.uid, "target_name": target.name, "attacker": actor.uid, "fog": true})
		return
	# 地中に潜った敵には、こちらの攻撃が当たらない
	if actor.side == Battler.SIDE_PARTY and _burrow_on(target, turn):
		events.append({"type": "miss", "target": target.uid, "target_name": target.name, "attacker": actor.uid, "burrow": true})
		return
	# 煙幕に隠れた味方には、敵の攻撃が外れやすい（全体攻撃も1人ずつ）
	if actor.side == Battler.SIDE_ENEMY and smoke.has(target.uid) and _rng.randf() < float(smoke[target.uid]["evade"]):
		events.append({"type": "miss", "target": target.uid, "target_name": target.name, "attacker": actor.uid})
		return
	var amount: int = Damage.calc(power, actor, target, _rng, _data.rules, linked)
	var exposed := false
	var shielded := false
	var weak := false
	var resist := false
	var carried := ""
	var hit_element := ""
	if target.side == Battler.SIDE_ENEMY:
		# 属性: 弱点は1.5倍、耐性は0.5倍。鷹の目の味方の攻撃は少し強い
		var element: String = skill.element if skill != null else ""
		if element == "" and linked:
			element = _chain_element
			carried = element
		if _storming:
			for e in STORM_PAIR:
				if target.weak.has(e):
					element = e
		hit_element = element
		if element != "" and target.weak.has(element):
			amount = roundi(amount * float(_data.rules.get("element_weak", 1.5)))
			weak = true
		elif element != "" and target.resist.has(element):
			amount = maxi(1, roundi(amount * float(_data.rules.get("element_resist", 0.5))))
			resist = true
		if _has_sight(actor):
			amount = roundi(amount * float(_data.rules.get("sight_power", 1.15)))
		# 出てきたばかりの敵は無防備（受けるダメージが増える）
		if _exposed(target, turn):
			amount = roundi(amount * float(target.gimmick["burrow"].get("exposed", 1.5)))
			exposed = true
		# 結晶に守られた敵は、受けるダメージが減る
		if target.gimmick.has("shield") and _alive_prop(str(target.gimmick["shield"].get("prop", ""))) != null:
			amount = maxi(1, roundi(amount * float(target.gimmick["shield"].get("mult", 0.4))))
			shielded = true
	if target.side == Battler.SIDE_PARTY and actor.side == Battler.SIDE_ENEMY:
		var guard: Dictionary = _defending.get(target.uid, {})
		if guard.get("nullify", false):
			# 受け流し: 無傷
			_hits_taken[target.uid] = int(_hits_taken.get(target.uid, 0)) + 1
			events.append({"type": "parry", "kind": "parry", "target": target.uid, "target_name": target.name, "attacker": actor.uid})
			return
		if guard.get("dodge", false):
			# 構え: よけて、代わりに打ち返す
			_hits_taken[target.uid] = int(_hits_taken.get(target.uid, 0)) + 1
			events.append({"type": "parry", "kind": str(guard["kind"]), "target": target.uid, "target_name": target.name, "attacker": actor.uid})
			var counter = _data.skills.get(guard["counter"])
			if counter != null and actor.is_alive() and target.is_alive() and actor != _hazard_actor:
				events.append({
					"type": "action", "counter": true,
					"actor": target.uid, "actor_name": target.name,
					"skill": counter.id, "skill_name": counter.name,
					"target": actor.uid, "target_name": actor.name,
					"ki": target.ki,
				})
				_hit(target, counter, actor, counter.power, false, events)
			return
		if not guard.is_empty() and float(guard["mult"]) < 1.0:
			amount = maxi(1, roundi(amount * float(guard["mult"])))
			guarded = str(guard["kind"])
	var was_half_up: bool = target.hp * 2 >= target.max_hp
	target.hp = maxi(0, target.hp - amount)
	if target.side == Battler.SIDE_PARTY:
		_hits_taken[target.uid] = int(_hits_taken.get(target.uid, 0)) + 1
	else:
		_last_attacker[target.uid] = actor
	var ev := {"type": "damage", "target": target.uid, "target_name": target.name, "amount": amount, "hp": target.hp, "max_hp": target.max_hp, "power": power, "linked": linked}
	if guarded != "":
		ev["guarded"] = guarded
	if exposed:
		ev["exposed"] = true
	if shielded:
		ev["shielded"] = true
	if weak:
		ev["weak"] = true
	if resist:
		ev["resist"] = true
	if carried != "":
		ev["chain_element"] = carried
	if weak or resist:
		# どの属性で弱点・耐性を突いたか（画面で、その敵の弱点・耐性を見つけたことにする）
		ev["element"] = hit_element
		ev["target_def"] = target.def_id
	events.append(ev)
	# 状態をかける技（毒・凍え）
	if target.side == Battler.SIDE_PARTY and target.is_alive() and skill != null and not skill.inflict.is_empty():
		if _rng.randf() < float(skill.inflict.get("chance", 0.5)):
			_add_status(target, str(skill.inflict.get("kind", "")), int(skill.inflict.get("turns", 2)), events)
	# ボスのHPが半分を切った: 狙い方が変わる
	_check_half(target, was_half_up, events)
	if not target.is_alive():
		events.append({"type": "down", "target": target.uid, "target_name": target.name})
		# 大技を構えていた雑魚を先に倒した
		if _charging.has(target.uid):
			_charge_failed(target, _charging[target.uid], "stop", events)
			_charging.erase(target.uid)
		# 守りの結晶が全部壊れたら、守っていた敵に知らせる
		if target.is_prop() and _alive_prop(target.def_id) == null:
			for e in enemies:
				if e.is_alive() and e.gimmick.has("shield") and str(e.gimmick["shield"].get("prop", "")) == target.def_id:
					events.append({"type": "shield_break", "actor": e.uid, "actor_name": e.name, "text": str(e.gimmick["shield"].get("break_text", ""))})
		if target.gimmick.has("arm_skill"):
			_arm_broken(target, events)


## ボスのHPが半分を切ったところなら、狙い方が変わったことを知らせる（壊れた腕を組み直すボスは、ターンの終わりに組み直す）
func _check_half(target, was_half_up: bool, events: Array) -> void:
	if target.is_alive() and was_half_up and target.hp * 2 < target.max_hp and target.gimmick.has("half_target_rule"):
		events.append({"type": "enrage", "actor": target.uid, "actor_name": target.name, "text": str(target.gimmick.get("half_text", ""))})
		if target.gimmick.has("rebuild"):
			_rebuilding.append(target)


## ボスの腕が壊れた: その腕の技が止まったことを知らせる。全部なくなったら、体の動き方が変わる
func _arm_broken(arm, events: Array) -> void:
	var stopped: String = arm_skill_name(arm)
	var ev := {"type": "part_break", "actor": arm.uid, "actor_name": arm.name, "skill_name": stopped,
		"text": "%sが壊れた。%sが止まった" % [arm.name, stopped]}
	events.append(ev)
	for e in enemies:
		if not e.is_alive() or not e.gimmick.get("arms", []).has(arm.def_id):
			continue
		# 腕がもげた勢いで、体も傷つく
		var shock: int = roundi(e.max_hp * float(e.gimmick.get("arm_shock", 0.0)))
		if shock > 0:
			var was_half_up: bool = e.hp * 2 >= e.max_hp
			e.hp = maxi(0, e.hp - shock)
			ev.merge({"boss": e.uid, "boss_name": e.name, "amount": shock, "hp": e.hp})
			_check_half(e, was_half_up, events)
			if not e.is_alive():
				events.append({"type": "down", "target": e.uid, "target_name": e.name})
				continue
		if arms_of(e).is_empty():
			events.append({"type": "parts_gone", "actor": e.uid, "actor_name": e.name, "text": str(e.gimmick.get("armless_text", ""))})


## 壊れた腕を組み直す（rebuild）。HPが半分を切ったターンの終わりに一度だけ。戻る腕のHPは最大の ratio
func _rebuild_arms(events: Array) -> void:
	for boss in _rebuilding:
		if not boss.is_alive():
			continue
		var ids: Array = boss.gimmick.get("arms", [])
		var back: Array = []
		for e in enemies:
			if ids.has(e.def_id) and not e.is_alive():
				e.hp = maxi(1, roundi(e.max_hp * float(boss.gimmick["rebuild"].get("ratio", 1.0))))
				# 戻った次のターンは構えず、ふつうに動く
				_charge_due[e.uid] = turn + 1
				back.append({"uid": e.uid, "hp": e.hp})
		if not back.is_empty():
			events.append({"type": "rebuild", "actor": boss.uid, "actor_name": boss.name, "arms": back,
				"text": str(boss.gimmick["rebuild"].get("text", ""))})
	_rebuilding.clear()


## そのボスの、まだ壊れていない腕
func arms_of(boss) -> Array:
	var ids: Array = boss.gimmick.get("arms", [])
	return enemies.filter(func(e): return e.is_alive() and ids.has(e.def_id))


## 腕を壊すと止まる技の名前（腕でなければ空）
func arm_skill_name(unit) -> String:
	var skill = _data.skills.get(str(unit.gimmick.get("arm_skill", ""))) if unit != null else null
	return skill.name if skill != null else ""


## 成長の計算（growth.gd）が読む、この戦闘での行動回数と受けた攻撃の回数
func actions_used_by(member) -> int:
	return int(_actions_used.get(member.uid, 0))


func hits_taken_by(member) -> int:
	return int(_hits_taken.get(member.uid, 0))


## この味方のコマンドが共鳴に加われる形なら {"unit", "skill", "target"} を、加われなければ {} を返す。
## 気力不足（通常攻撃に替わる）、道具、回復、全体の技、守り、狙った敵がもういないときは加われない
func _link_entry(unit, commands: Dictionary) -> Dictionary:
	if unit.side != Battler.SIDE_PARTY or not unit.is_alive() or not commands.has(unit.uid):
		return {}
	var cmd: Dictionary = commands[unit.uid][0]
	if cmd.has("item"):
		return {}
	var skill = _data.skills.get(cmd.get("skill", ""))
	if skill == null or skill.target != "single" or skill.chain == "none" or unit.ki < skill.cost:
		return {}
	var target = cmd.get("target")
	if target == null or not target.is_alive() or target.side == Battler.SIDE_PARTY:
		return {}
	# 木箱に隠れた敵を狙った技は、その木箱に当たる
	var cover = _cover_of(target)
	return {"unit": unit, "skill": skill, "target": cover if cover != null and not skill.pin else target}


## a のすぐあとに b がつながる型で、このターンにまだ判定に外れていないか
func _may_link(a: Dictionary, b: Dictionary) -> bool:
	return a["target"] == b["target"] and Resonance.OPENS.has(a["skill"].chain) and Resonance.FOLLOWS.has(b["skill"].chain) \
		and _rolls.get(a["unit"].uid + ">" + b["unit"].uid, true)


## first から始めて pool の味方をつなげる並べ方のうち、いちばん長いもの（同じ長さなら pool で先の者を優先）
func _longest_line(first: Dictionary, pool: Array) -> Array:
	var best: Array = [first]
	for next in pool:
		if next == first or not _may_link(first, next):
			continue
		var line: Array = [first] + _longest_line(next, pool.filter(func(x): return x != first and x != next))
		if line.size() > best.size():
			best = line
	return best


## 2人の技がつながるかの判定。同じ2人の判定は1ターンに1回だけで、結果を覚えておく
func _roll_link(from_uid: String, from_skill: String, unit, skill_id: String) -> bool:
	var key: String = from_uid + ">" + unit.uid
	if not _rolls.has(key):
		_rolls[key] = _rng.randf() < Resonance.rate(progress.get_combo(from_skill, skill_id), _data.rules) or sure_link
	return _rolls[key]


## つながる順に技を出す。actor の番が来たとき、同じ敵を狙うまだ動いていない味方とつながる並べ方があれば、
## その1人目を先に動かす（いちばん速い人の番に、つながる順でまとめて動く）。
## 3人つながる並べ方を優先し、同じ人数なら素早さの順に近いものを選ぶ。
## 1人目と2人目の判定はここで済ませ、外れたら次の並べ方を試す。どれも外れたら素早さの順のまま動く。
## 1人目になる味方を返す（並べ替えが要らなければ actor のまま）。
func _pick_opener(actor, order: Array, commands: Dictionary):
	var me := _link_entry(actor, commands)
	if me.is_empty():
		return actor
	var pool: Array = [me]
	var elements := {}
	for unit in order:
		var entry := _link_entry(unit, commands)
		if not entry.is_empty() and entry["target"] == me["target"]:
			pool.append(entry)
	# 火の嵐になる組は、順番に関係なく必ず起きるので並べ替えない
	if storm_on:
		for unit in [actor] + order:
			var entry := _link_entry(unit, commands)
			if not entry.is_empty():
				elements[entry["skill"].element] = true
		if elements.has("fire") and elements.has("wind"):
			return actor
	while true:
		var best: Array = []
		for first in pool:
			var others: Array = pool.filter(func(x): return x != first)
			var line := _longest_line(first, others)
			if line.size() == 2 and first != me and _may_link(first, me):
				line = [first, me]
			if line.size() >= 2 and line.has(me) and line.size() > best.size():
				best = line
		if best.is_empty() or best[0] == me:
			return actor
		var opener = best[0]["unit"]
		if _roll_link(opener.uid, best[0]["skill"].id, best[1]["unit"], best[1]["skill"].id):
			return opener
	return actor


## 共鳴が続けざまの連続攻撃になるよう、つながる味方を前へ引き寄せる。
## まだ動いていない味方のうち、同じ敵を狙い、技の型がつながる者がいれば、ここで共鳴の判定をする。
## 何人もいれば、いちばん長くつながる者を選ぶ（同じなら素早さの順）。
## つながったら、間にいる敵より先に、すぐ続けて行動させる（素早さの順を飛ばして畳みかける）。
## 引き寄せたら true を返す。判定の結果は _rolls に残り、その味方が動くときの _update_chain も同じ結果を使う。
func _pull_resonance_partner(order: Array, commands: Dictionary) -> bool:
	if _chain.count <= 0:
		return false
	var storm_mate = null
	var pool: Array = []
	for unit in order:
		var entry := _link_entry(unit, commands)
		if entry.is_empty():
			continue
		if _makes_storm(entry["skill"]):
			# 火の嵐は締めなので、先につながる味方がいればそちらを先に動かす
			if storm_mate == null:
				storm_mate = unit
			continue
		if entry["target"].uid == _chain.target_uid:
			pool.append(entry)
	var best: Array = []
	for entry in pool:
		if not Resonance.can_link(_chain, entry["unit"], entry["skill"], entry["target"]) \
				or not _rolls.get(_chain.actor_uids[-1] + ">" + entry["unit"].uid, true):
			continue
		var line := _longest_line(entry, pool.filter(func(x): return x != entry))
		if line.size() > best.size():
			best = line
	if not best.is_empty() and _roll_link(_chain.actor_uids[-1], _chain.last_skill_id, best[0]["unit"], best[0]["skill"].id):
		order.erase(best[0]["unit"])
		order.push_front(best[0]["unit"])
		return true
	if best.is_empty() and storm_mate != null:
		order.erase(storm_mate)
		order.push_front(storm_mate)
		return true
	return false


## 共鳴の判定。この行動が直前の味方の技につながったら true を返す
func _update_chain(actor, skill, target, events: Array) -> bool:
	if actor.side != Battler.SIDE_PARTY:
		if _data.rules.get("resonance_break_on_enemy", false):
			_chain.reset()
		return false

	if target == null:
		_chain.reset()
		return false
	if skill.chain == "none":
		# 通常攻撃は共鳴に加わらない。間に入っても、技どうしのつながりは切らない
		return false
	if Resonance.can_link(_chain, actor, skill, target):
		if _roll_link(_chain.actor_uids[-1], _chain.last_skill_id, actor, skill.id):
			_add_link(actor, skill, target.uid, events)
			return true

	# つながらなかったら、この行動から新しく始める
	_chain.start(actor, skill, target, skill_name(actor, skill))
	return false


## 続いている共鳴に、この行動を加える
func _add_link(actor, skill, target_uid: String, events: Array) -> void:
	# 決めた組み合わせが育つ（3人なら隣どうしの2つ）。節目に来たら、ターンの終わりに知らせる
	var before: int = progress.get_combo(_chain.last_skill_id, skill.id)
	var stage := Resonance.combo_stage(progress.add_combo(_chain.last_skill_id, skill.id), _data.rules)
	if stage != Resonance.combo_stage(before, _data.rules) and not sure_link:
		_combo_news.append({"type": "combo_up", "stage": stage, "skill_names": [_chain.skill_names[-1], skill_name(actor, skill)]})
	_chain.count += 1
	_chain.last_type = skill.chain
	_chain.last_def_id = actor.def_id
	_chain.last_skill_id = skill.id
	_chain.actor_uids.append(actor.uid)
	_chain.actor_names.append(actor.name)
	_chain.skill_names.append(skill_name(actor, skill))
	_chain.take_element(skill)
	events.append({
		"type": "resonance",
		"count": _chain.count,
		"actor_uids": _chain.actor_uids.duplicate(),
		"actor_names": _chain.actor_names.duplicate(),
		"skill_names": _chain.skill_names.duplicate(),
		"elements": _chain.elements.duplicate(),
		"element": _chain.element,
		"target": target_uid,
	})


## 敵の行動を重み付きの乱数で選ぶ
func _choose_enemy_command(e) -> Dictionary:
	var skill_id := "attack"
	var total := 0.0
	# 仲間を直す技は、傷ついた仲間がいるときだけ選ぶ
	var choices: Array = e.ai.filter(func(a): return _data.skills[a["skill"]].target != "ally" or _needs_mending())
	for a in choices:
		total += float(a.get("weight", 1))
	if total > 0.0:
		var roll := _rng.randf() * total
		for a in choices:
			roll -= float(a.get("weight", 1))
			if roll <= 0.0:
				skill_id = str(a["skill"])
				break
	return {"actor": e, "skill": skill_id, "target": _enemy_target(e)}


## HPが8割を切った敵がいるか（敵どうしで直し合うとき）
func _needs_mending() -> bool:
	return alive(enemies).any(func(u): return not u.is_prop() and u.hp * 10 < u.max_hp * 8)


## 敵の狙い方に合わせて、狙う味方を選ぶ
## rule を渡すと、いつもの狙い方の代わりにそれを使う
func _enemy_target(e, rule_override: String = ""):
	var candidates := alive(party)
	if candidates.is_empty():
		return null
	# 煙幕に隠れた味方は、見つかりにくい（ほかに狙える味方がいれば、たいてい外す）
	var visible: Array = candidates.filter(func(m): return not smoke.has(m.uid) or _rng.randf() >= float(smoke[m.uid]["hide"]))
	if not visible.is_empty():
		candidates = visible
	var rule: String = e.target_rule
	if e.gimmick.has("half_target_rule") and e.hp * 2 < e.max_hp:
		rule = str(e.gimmick["half_target_rule"])
	if rule_override != "":
		rule = rule_override
	match rule:
		"weakest":
			# HPが一番少ない味方（弱った者から狙う）
			var weakest = candidates[0]
			for m in candidates:
				if m.hp < weakest.hp:
					weakest = m
			return weakest
		"revenge":
			# 最後に自分を攻撃した味方を狙い返す
			var last = _last_attacker.get(e.uid)
			if last != null and candidates.has(last):
				return last
	return candidates[_rng.randi_range(0, candidates.size() - 1)]


## この敵を隠している物（生きている木箱など）。隠れていなければ null
func _cover_of(target):
	if target == null or target.side != Battler.SIDE_ENEMY or not target.gimmick.has("cover"):
		return null
	var cover_id: String = str(target.gimmick["cover"])
	for e in enemies:
		if e != target and e.is_alive() and e.def_id == cover_id:
			return e
	return null


## 結晶に守られているか（画面の説明に使う）
func is_shielded(target) -> bool:
	return target != null and target.gimmick.has("shield") and _alive_prop(str(target.gimmick["shield"].get("prop", ""))) != null


## いま隠れているか（画面の説明に使う）
func is_covered(target) -> bool:
	return _cover_of(target) != null


## ターンの終わりに、次のターンの大技を予告する（first ターン目の終わりから every ターンごと）
func _plan_telegraphs(events: Array) -> void:
	for e in enemies:
		if not e.is_alive() or not e.gimmick.has("telegraph") or _is_charge(e):
			continue
		var t: Dictionary = e.gimmick["telegraph"]
		var first: int = int(t.get("first", 1))
		var every: int = maxi(int(t.get("every", 3)), 1)
		if turn < first or (turn - first) % every != 0:
			continue
		# 木箱や結晶が要る大技は、それが全部壊れたらもう予告しない
		if not _telegraph_ready(e):
			continue
		var skill = _data.skills.get(str(t.get("skill", "")))
		if skill == null:
			continue
		# 1人を狙う大技は、ここで狙う味方を決めて知らせる
		var aim = null
		if bool(t.get("single", false)):
			aim = _enemy_target(e)
			if aim == null:
				continue
		_announce(e, skill, aim, events)


## 大技を予告する。aim は狙う味方（全体なら null）
func _announce(e, skill, aim, events: Array) -> void:
	var aim_uid: String = aim.uid if aim != null else ""
	telegraph[e.uid] = {"skill": skill.id, "target": aim_uid, "wary": _wary.has(e.uid)}
	_wary.erase(e.uid)
	events.append({"type": "telegraph", "actor": e.uid, "actor_name": e.name,
		"skill": skill.id, "skill_name": skill.name, "target": aim_uid,
		"text": _telegraph_text(e, "warn", aim)})


## 敵の telegraph にある文。{name} は敵の名前、{target} は狙う味方の名前になる
func _telegraph_text(e, key: String, aim) -> String:
	return str(e.gimmick.get("telegraph", {}).get(key, "")).replace("{name}", e.name).replace("{target}", aim.name if aim != null else "")


# --- 雑魚の構え（telegraph の charge） --------------------------------------
# 雑魚も大技を予告する。ボスと違うのは、構えたターンは最後に動くこと、先に倒せば出ないこと、
# 狙った味方が先に倒れたら空振りすること。大技が重ならないよう、次のターンに
# ほかの大技か落盤が来るときは、1ターン待ってから構える。

func _is_charge(e) -> bool:
	return bool(e.gimmick.get("telegraph", {}).get("charge", false))


func _plan_charges(events: Array) -> void:
	for e in enemies:
		if not e.is_alive() or not _is_charge(e):
			continue
		var t: Dictionary = e.gimmick["telegraph"]
		if turn < int(_charge_due.get(e.uid, int(t.get("first", 1)))):
			continue
		if not telegraph.is_empty() or (hazard.get("kind", "") == "rockfall" and _hazard_on(turn + 1)):
			continue
		var skill = _data.skills.get(str(t.get("skill", "")))
		if skill == null:
			continue
		# 全員に当たる大技なら、狙う味方は決めない
		var aim = _enemy_target(e, str(t.get("target_rule", ""))) if skill.target != "all" else null
		if aim == null and skill.target != "all":
			continue
		_charge_due[e.uid] = turn + maxi(int(t.get("every", 3)), 1)
		_announce(e, skill, aim, events)


## 構えた大技が出なかった。key は stop（先に倒した）か lost（狙った味方が倒れていた）
func _charge_failed(e, aim_uid: String, key: String, events: Array) -> void:
	events.append({"type": "telegraph_fail", "actor": e.uid, "actor_name": e.name, "target": aim_uid,
		"text": _telegraph_text(e, key, _find_member(aim_uid))})


## 予告の説明（技を選ぶ画面に出す）。[{"actor", "skill", "target", "hint"}]
func telegraph_notes() -> Array:
	var notes: Array = []
	for e in enemies:
		if not e.is_alive() or not telegraph.has(e.uid):
			continue
		var planned: Dictionary = telegraph[e.uid]
		var aim = _find_member(str(planned.get("target", "")))
		notes.append({"actor": e, "skill": _data.skills.get(planned["skill"]), "target": aim,
			"hint": _with_counters(_telegraph_text(e, "hint", aim), planned, aim)})
	return notes


## 予告の説明に、出撃している仲間のかばう・影縫いを足す。長くなりすぎないよう、リオとガルドの手の説明（技のボタンにもある）は代わりに省く
func _with_counters(hint: String, planned: Dictionary, aim) -> String:
	var text := ""
	for m in alive(party):
		for skill_id in m.skills:
			var skill = _data.skills[skill_id]
			if skill.pin:
				text += "。警戒していて%sでは止まらない" % skill.name if planned.get("wary", false) else "。%sの%sで止まる" % [m.name, skill.name]
			elif skill.defend.get("kind", "") == "cover" and aim != null and aim != m:
				text += "。%sがかばえる" % m.name
	if text == "":
		return hint
	return "。".join(Array(hint.split("。")).filter(func(s): return not ["リオなら", "リオは", "ガルドなら", "ガルドは"].any(func(w): return s.contains(w)))) + text


## その敵が、そのターンに霧に隠れているか
func _fog_on(e, at_turn: int) -> bool:
	if not e.is_alive() or not e.gimmick.has("fog"):
		return false
	var f: Dictionary = e.gimmick["fog"]
	var first: int = int(f.get("first", 2))
	var every: int = maxi(int(f.get("every", 3)), 1)
	return at_turn >= first and (at_turn - first) % every == 0


## 次のターン（いま選んでいるターン）に霧に隠れる敵
func fogged_next() -> Array:
	return enemies.filter(func(e): return _fog_on(e, turn + 1))


## ターンの終わりに、霧が晴れたことと、次のターンの霧を知らせる
func _plan_fog(events: Array) -> void:
	for e in enemies:
		if not e.gimmick.has("fog"):
			continue
		if _fog_on(e, turn):
			events.append({"type": "fog_end", "actor": e.uid, "text": str(e.gimmick["fog"].get("end", ""))})
		if _fog_on(e, turn + 1):
			events.append({"type": "fog_warn", "actor": e.uid, "text": str(e.gimmick["fog"].get("warn", ""))})


## 予告の大技に要る物（木箱・結晶）が残っているか。要らない大技なら true
func _telegraph_ready(e) -> bool:
	if not e.gimmick.has("telegraph"):
		return true
	var t: Dictionary = e.gimmick["telegraph"]
	if bool(t.get("needs_cover", false)) and _cover_of(e) == null:
		return false
	if t.has("needs") and _alive_prop(str(t["needs"])) == null:
		return false
	return true


## その種類の置き物で、生きているもの（なければ null）
func _alive_prop(def_id: String):
	for e in enemies:
		if e.is_alive() and e.def_id == def_id:
			return e
	return null


# --- 地中に潜る敵（burrow） ------------------------------------------------

## その敵が、そのターンに地中に潜っているか（fog と同じく first ターン目から every ターンごと）
func _burrow_on(e, at_turn: int) -> bool:
	if not e.is_alive() or not e.gimmick.has("burrow"):
		return false
	var b: Dictionary = e.gimmick["burrow"]
	var first: int = int(b.get("first", 2))
	var every: int = maxi(int(b.get("every", 3)), 1)
	return at_turn >= first and (at_turn - first) % every == 0


## 地中から出てきたばかり（前のターンに潜っていた）で、無防備か
func _exposed(e, at_turn: int) -> bool:
	return e.gimmick.has("burrow") and at_turn > 1 and e.is_alive() and _burrow_on(e, at_turn - 1)


## 次のターン（いま選んでいるターン）に地中にいる敵と、出てきて無防備な敵
func burrowed_next() -> Array:
	return enemies.filter(func(e): return _burrow_on(e, turn + 1))


func exposed_next() -> Array:
	return enemies.filter(func(e): return _exposed(e, turn + 1))


func _plan_burrow(events: Array) -> void:
	for e in enemies:
		if not e.is_alive() or not e.gimmick.has("burrow"):
			continue
		if _burrow_on(e, turn):
			events.append({"type": "burrow_end", "actor": e.uid, "text": str(e.gimmick["burrow"].get("end", ""))})
		elif _burrow_on(e, turn + 1):
			events.append({"type": "burrow_warn", "actor": e.uid, "text": str(e.gimmick["burrow"].get("warn", ""))})


# --- ダンジョンの仕掛け（hazard） ------------------------------------------

## そのターンに仕掛けが起きるか（first ターン目から every ターンごと）
func _hazard_on(at_turn: int) -> bool:
	if hazard.is_empty():
		return false
	var first: int = int(hazard.get("first", 2))
	var every: int = maxi(int(hazard.get("every", 3)), 1)
	return at_turn >= first and (at_turn - first) % every == 0


## いまのターンが吹雪か
func _blizzard_now() -> bool:
	return hazard.get("kind", "") == "blizzard" and _hazard_on(turn)


## 次のターン（いま選んでいるターン）に起きる仕掛け。なければ空
func hazard_next() -> Dictionary:
	return hazard if _hazard_on(turn + 1) else {}


func _run_hazard(events: Array) -> void:
	if not _hazard_on(turn):
		return
	var kind: String = str(hazard.get("kind", ""))
	var skill = _data.skills.get(str(hazard.get("skill", "")))
	events.append({"type": "hazard", "kind": kind, "skill": skill.id if skill != null else "",
		"skill_name": skill.name if skill != null else str(hazard.get("name", "")), "text": str(hazard.get("text", ""))})
	if kind == "rockfall" and skill != null and _hazard_actor != null:
		for m in alive(party):
			_hit(_hazard_actor, skill, m, skill.power, false, events)
		_update_outcome()
		if outcome != Outcome.ONGOING:
			return


func _plan_hazard(events: Array) -> void:
	if hazard.is_empty():
		return
	if hazard.get("kind", "") == "blizzard" and _hazard_on(turn):
		events.append({"type": "hazard_end", "kind": "blizzard", "text": str(hazard.get("end", ""))})
	if _hazard_on(turn + 1):
		events.append({"type": "hazard_warn", "kind": str(hazard.get("kind", "")), "text": str(hazard.get("warn", ""))})


func _find_member(uid: String):
	for m in party:
		if m.uid == uid:
			return m
	return null


func _opponents_of(actor) -> Array:
	return enemies if actor.side == Battler.SIDE_PARTY else party


func _random_alive(units: Array):
	var candidates := alive(units)
	if candidates.is_empty():
		return null
	return candidates[_rng.randi_range(0, candidates.size() - 1)]


func _update_outcome() -> void:
	# 木箱のような置き物は、残っていても勝ち
	if alive(enemies).filter(func(e): return not e.is_prop()).is_empty():
		outcome = Outcome.WIN
	elif alive(party).is_empty():
		outcome = Outcome.LOSE


# --- 状態（毒・凍え）と補助 ---------------------------------------------------

func _has_status(m, kind: String) -> bool:
	return int(status.get(m.uid, {}).get(kind, 0)) > 0


func _has_sight(actor) -> bool:
	return actor != null and actor.side == Battler.SIDE_PARTY and bool(buffs.get(actor.uid, {}).get("sight", false))


func _add_status(m, kind: String, turns: int, events: Array) -> void:
	if not STATUS_NAMES.has(kind):
		return
	if not status.has(m.uid):
		status[m.uid] = {}
	var fresh: bool = int(status[m.uid].get(kind, 0)) <= 0
	status[m.uid][kind] = maxi(int(status[m.uid].get(kind, 0)), turns)
	if fresh:
		events.append({"type": "status_add", "target": m.uid, "target_name": m.name, "kind": kind, "name": STATUS_NAMES[kind], "turns": turns})


## ターンの終わり: 毒でHPが減り（1は残る）、状態の残りを減らす
func _tick_status(events: Array) -> void:
	for m in party:
		if not status.has(m.uid):
			continue
		if not m.is_alive():
			status.erase(m.uid)
			continue
		if _has_status(m, "poison"):
			var loss: int = mini(maxi(1, roundi(m.max_hp * float(_data.rules.get("poison_ratio", 0.06)))), m.hp - 1)
			if loss > 0:
				m.hp -= loss
				events.append({"type": "damage", "target": m.uid, "target_name": m.name, "amount": loss, "hp": m.hp, "max_hp": m.max_hp, "power": 6, "linked": false, "poison": true})
		for kind in status[m.uid].keys():
			status[m.uid][kind] = int(status[m.uid][kind]) - 1
			if int(status[m.uid][kind]) <= 0:
				status[m.uid].erase(kind)
				events.append({"type": "status_end", "target": m.uid, "target_name": m.name, "kind": kind, "name": STATUS_NAMES.get(kind, kind)})


func _tick_buffs(events: Array) -> void:
	for uid in buffs.keys():
		var m = _find_member(uid)
		buffs[uid]["turns"] = int(buffs[uid]["turns"]) - 1
		if int(buffs[uid]["turns"]) <= 0 or m == null or not m.is_alive():
			if m != null:
				m.agility -= int(buffs[uid].get("agility", 0))
			buffs.erase(uid)


## 味方全員への術: 回復（heal / heal_ratio）、状態を消す（cleanse）、補助（buff）
func _use_party_skill(actor, skill, events: Array) -> void:
	progress.add_use(actor.def_id, skill.id)
	_actions_used[actor.uid] = int(_actions_used.get(actor.uid, 0)) + 1
	events.append({
		"type": "action", "support": true,
		"actor": actor.uid, "actor_name": actor.name,
		"skill": skill.id, "skill_name": skill_name(actor, skill),
		"target": actor.uid, "target_name": "味方全員",
		"ki": actor.ki,
	})
	_update_chain(actor, skill, null, events)
	for m in alive(party):
		if (skill.heal > 0 or skill.heal_ratio > 0.0) and m.hp < m.max_hp:
			_heal(m, heal_amount(actor, skill, m), events)
		if skill.cleanse and status.has(m.uid):
			for kind in status[m.uid].keys():
				events.append({"type": "status_end", "target": m.uid, "target_name": m.name, "kind": kind, "name": STATUS_NAMES.get(kind, kind)})
			status.erase(m.uid)
	if not skill.buff.is_empty():
		var add_agi: int = int(skill.buff.get("agility", 0))
		for m in alive(party):
			var cur: Dictionary = buffs.get(m.uid, {"agility": 0, "sight": false, "turns": 0})
			if add_agi > 0 and int(cur.get("agility", 0)) == 0:
				m.agility += add_agi
				cur["agility"] = add_agi
			if skill.buff.get("sight", false):
				cur["sight"] = true
			cur["turns"] = maxi(int(cur.get("turns", 0)), int(skill.buff.get("turns", 3)))
			buffs[m.uid] = cur
		events.append({"type": "buff", "actor": actor.uid, "actor_name": actor.name, "skill_name": skill.name, "text": str(skill.buff.get("text", ""))})


## 画面の印に使う、その味方の状態と補助の短い文字（例: "毒 追風"）
func status_text(m) -> String:
	var parts: Array[String] = []
	for kind in status.get(m.uid, {}):
		parts.append(STATUS_NAMES.get(kind, kind))
	var b: Dictionary = buffs.get(m.uid, {})
	if int(b.get("agility", 0)) > 0:
		parts.append("追風")
	if b.get("sight", false):
		parts.append("鷹目")
	if int(ambush.get(m.uid, {}).get("turn", -1)) == turn + 1:
		parts.append("不意打ち")
	return " ".join(PackedStringArray(parts))
