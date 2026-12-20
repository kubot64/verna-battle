extends RefCounted
## 戦闘後の成長（人間）。戦闘のあとで、能力値が確率で少しずつ伸びる。
## 負けた戦闘でも伸びるが、確率は growth_lose_scale 倍になる。
## 伸びたぶんは PartyProgress に積み上がり、次の戦闘から効く。
##
##   最大HP: growth_hp_chance の確率で growth_hp_min〜growth_hp_max
##   腕力  : 行動1回につき growth_strength_per_action（上限 growth_strength_max_chance）
##   素早さ: growth_agility_chance
##   守り  : 攻撃を受けた1回につき growth_defense_per_hit（上限 growth_defense_max_chance）
## 腕力・素早さ・守りは、敵が格上なら growth_factor_stronger 倍、格下なら growth_factor_weaker 倍。
## どれも growth_double_chance の確率で2上がる。倒れた味方も伸びる（戦ったぶんの経験として）。

const STAT_NAMES := {
	"max_hp": "最大HP",
	"strength": "腕力",
	"agility": "素早さ",
	"defense": "守り",
}


static func apply(battle, rules: Dictionary, won: bool = true) -> Array:
	var rng: RandomNumberGenerator = battle._rng
	var progress = battle.progress
	var lose_scale := 1.0 if won else float(rules.get("growth_lose_scale", 0.5))
	var factor := _rank_factor(battle, rules) * lose_scale
	var items: Array = []
	for m in battle.party:
		var actions: int = battle.actions_used_by(m)
		var hits: int = battle.hits_taken_by(m)

		if rng.randf() < float(rules.get("growth_hp_chance", 0.7)) * lose_scale:
			var hp_up := rng.randi_range(int(rules.get("growth_hp_min", 3)), int(rules.get("growth_hp_max", 6)))
			_add(items, progress, m, "max_hp", hp_up)

		var str_chance := minf(actions * float(rules.get("growth_strength_per_action", 0.15)),
			float(rules.get("growth_strength_max_chance", 0.8))) * factor
		if rng.randf() < str_chance:
			_add(items, progress, m, "strength", _amount(rng, rules))

		if rng.randf() < float(rules.get("growth_agility_chance", 0.35)) * factor:
			_add(items, progress, m, "agility", _amount(rng, rules))

		var def_chance := minf(hits * float(rules.get("growth_defense_per_hit", 0.1)),
			float(rules.get("growth_defense_max_chance", 0.6))) * factor
		if rng.randf() < def_chance:
			_add(items, progress, m, "defense", _amount(rng, rules))
	return items


static func _amount(rng: RandomNumberGenerator, rules: Dictionary) -> int:
	return 2 if rng.randf() < float(rules.get("growth_double_chance", 0.2)) else 1


static func _add(items: Array, progress, member, stat: String, amount: int) -> void:
	progress.add_bonus(member.def_id, stat, amount)
	items.append({
		"member": member.uid, "name": member.name,
		"stat": stat, "stat_name": STAT_NAMES.get(stat, stat), "amount": amount,
	})


## 戦った敵のうち一番格の高い敵と、味方の格を比べる
static func _rank_factor(battle, rules: Dictionary) -> float:
	var top := 0
	for e in battle.enemies:
		top = maxi(top, e.rank)
	var party_rank := int(rules.get("party_rank", 2))
	if top > party_rank:
		return float(rules.get("growth_factor_stronger", 1.5))
	if top < party_rank:
		return float(rules.get("growth_factor_weaker", 0.5))
	return 1.0
