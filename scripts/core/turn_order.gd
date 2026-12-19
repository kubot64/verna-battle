extends RefCounted
## 行動順。素早さに 0〜spread の割合の乱数を足して、速い順に並べる。


static func order(battlers: Array, rng: RandomNumberGenerator, spread: float) -> Array:
	var keyed: Array = []
	for unit in battlers:
		if unit.is_alive():
			var speed: float = unit.agility * (1.0 + rng.randf_range(0.0, spread))
			keyed.append({"unit": unit, "speed": speed})
	keyed.sort_custom(func(x, y): return x["speed"] > y["speed"])

	var result: Array = []
	for k in keyed:
		result.append(k["unit"])
	return result
