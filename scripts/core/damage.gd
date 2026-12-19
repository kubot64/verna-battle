extends RefCounted
## ダメージ = 技の威力 × (能力値 + 武器の攻撃力) / 16 − 敵の防御力 × defense_factor
## 最後に ±damage_spread の乱数をかける。最低でも1。
## 共鳴の2つ目以降は ignore_defense = true で呼ぶ（4週目）。


static func calc(power: int, attacker, defender, rng: RandomNumberGenerator, rules: Dictionary, ignore_defense: bool = false) -> int:
	var value: float = power * (attacker.strength + attacker.weapon_atk) / 16.0
	if not ignore_defense:
		value -= defender.defense * float(rules.get("defense_factor", 0.5))
	var spread: float = float(rules.get("damage_spread", 0.1))
	value *= rng.randf_range(1.0 - spread, 1.0 + spread)
	return maxi(1, roundi(value))
