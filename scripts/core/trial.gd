extends RefCounted
## お試し戦「火の嵐」。進み具合に関係なく、いつでも同じ条件で始められる1戦。
## 火の術と風の術を同じターンに使うと「火の嵐」になり、敵全体に当たる（battle_state.gd の storm_on）。
## 本編では storm_on は切ってあり、火の嵐は起きない。
## 成長・閃き・道具・記録は、ここだけの使い捨て（RunState もセーブも触らない）。

const PartyProgress = preload("res://scripts/core/party_progress.gd")

const NAME := "お試し戦"
const LINEUP := ["fire_dancer", "wind_scholar", "courier"]
## 術は、敵1体に向ける火と風だけにする（全体の術や補助を混ぜると、火の嵐の出し方があいまいになる）
const SKILLS := {
	"fire_dancer": ["attack", "guard", "ember", "flame_dance", "crimson"],
	"wind_scholar": ["attack", "guard", "wind_cut", "gale"],
}
const ENEMY := "sewer_rat"
const ENEMY_COUNT := 4
## 弱い術どうしの嵐なら3回、中くらいの術どうしなら2回で全滅するくらい
const ENEMY_HP := 135
const ENEMY_STRENGTH := 13


## お試し戦だけの成長の入れ物（出撃する3人だけ決めてある）
static func make_progress() -> PartyProgress:
	var p := PartyProgress.new()
	p.lineup.assign(LINEUP)
	return p


## battle（BattleState）を、お試し戦の味方と敵で始められるようにする
static func prepare(battle, data) -> void:
	battle.storm_on = true
	battle.practice = true
	battle.setup("")
	battle.encounter_name = data.enemies[ENEMY].name + "の群れ"
	for m in battle.party:
		if SKILLS.has(m.def_id):
			m.skills.assign(SKILLS[m.def_id])
	for i in ENEMY_COUNT:
		var def = data.enemies[ENEMY]
		var e = battle._make_battler(def, "e%d" % i, 1, def.name + String.chr(65 + i))
		e.max_hp = ENEMY_HP
		e.hp = ENEMY_HP
		e.strength = ENEMY_STRENGTH
		battle.enemies.append(e)
