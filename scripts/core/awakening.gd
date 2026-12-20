extends RefCounted
## 開眼（閃き）。技を使ったとき、派生表に沿って一定の確率で新しい技を覚える。
## 覚えた技はその場で出す（呼び出し側が使う技を差し替える）。
## 派生には閃けるダンジョンが決まっている（derivations.json の dungeons）。ダンジョンを変えると別の技を閃く。
##
## 確率 = 派生の base_rate × 格差の補正 × awaken_rate_scale
##   格差の補正: 格下の敵なら awaken_factor_weaker（0.2）、同格なら1、
##              格上なら 1 + 差 × awaken_factor_per_rank（上限 awaken_factor_max）


static func rank_factor(actor_rank: int, target_rank: int, rules: Dictionary) -> float:
	var diff := target_rank - actor_rank
	if diff < 0:
		return float(rules.get("awaken_factor_weaker", 0.2))
	if diff == 0:
		return 1.0
	var factor := 1.0 + diff * float(rules.get("awaken_factor_per_rank", 1.0))
	return minf(factor, float(rules.get("awaken_factor_max", 3.0)))


## この派生が、いまの場所で閃けるか。dungeon_id が空（ダンジョンの外）なら、どこでも閃ける
static func available_here(v, dungeon_id: String) -> bool:
	return v.dungeons.is_empty() or dungeon_id == "" or v.dungeons.has(dungeon_id)


## 閃いた技のIDを返す。閃かなければ空文字
static func try_awaken(actor, skill_id: String, target, derivations: Array, progress, rng: RandomNumberGenerator, rules: Dictionary, dungeon_id: String = "") -> String:
	var factor := rank_factor(actor.rank, target.rank, rules)
	var scale := float(rules.get("awaken_rate_scale", 1.0))
	for v in derivations:
		if v.from != skill_id:
			continue
		if v.family != "" and v.family != actor.weapon_family:
			continue
		if actor.skills.has(v.to):
			continue
		if not available_here(v, dungeon_id):
			continue
		if progress.get_mastery(actor.def_id, skill_id) < v.need_mastery:
			continue
		if rng.randf() < v.base_rate * factor * scale:
			return v.to
	return ""
