extends "res://scenes/walk/walk_layout.gd"
## 崩れかけの坑道の間取り。
## 底の見えない大きな縦穴のふちを、線路に沿って渡っていく。
## 坑口（右下）→ 木の足場の橋 → 選り分け場 → 石段 → 荷車だまり → 足場の橋 → 崩れた広間 → 門 → 巻き上げ塔の前の広場（上）。
## 広場の奥に、大きな車輪をのせた巻き上げ塔がそびえる。

const PLAZA := Vector2(16.0, 17.0)
const PLAZA_R := 5.7
const OUT := Vector2(0.70711, 0.70711)
## 巻き上げ塔のまんなか
const TOWER := PLAZA - OUT * 12.0
## 大きな車輪のまんなか（塔の少し手前、少し右）
const HUB := TOWER + OUT * 2.7 + Vector2(OUT.y, -OUT.x) * 1.6
const LAMP := Color(1.0, 0.58, 0.24)
## 線路。続けて結ぶ点
const TRACKS := [
	[Vector2(59.0, 31.4), Vector2(59.0, 34.6), Vector2(57.6, 36.0), Vector2(33.0, 36.0)],
]


func _init() -> void:
	_setup(66, 46)
	water_y = -4.5  # 遠い巻き上げ塔は、これより低い岩の手前に描く
	height_scale = 8.0
	tall_map = true
	boss_near = 4.8
	start = Vector2(59.0, 34.0)
	gate = Vector2(18.0, 25.4)
	view_min = 20.0
	tower = {"at": TOWER, "r": 5.0, "near": 26.0, "mid": 34.0, "far": 56.0, "scale": [0.60, 0.44], "side": [4.0, 1.4], "up": [6.4, 5.6], "tall": 31.0, "melt": Vector2(-1.0, 8.0)}
	homes = [Vector2(54.6, 36.6), Vector2(42.6, 36.2), Vector2(30.6, 34.4), Vector2(18.6, 31.4), PLAZA - OUT * 2.4]
	roam = [1.1, 1.7, 1.4, 1.6, 0.0]
	look = {
		"ambient": Vector3(0.235, 0.225, 0.275), "back": Color(0.085, 0.080, 0.105),
		"fog": Vector3(0.096, 0.092, 0.106), "fog_power": 0.45, "abyss": 11.0, "sea": false, "dry": true, "song": "mine",
		"motes": {"n": 260, "size": 0.05, "tint": Vector3(0.10, 0.085, 0.065), "flow": Vector3(0.18, -0.30, 0.1), "warm": 0.45, "amount": 1.0},
		"spin": Vector3(HUB.x, 21.6, HUB.y), "stir": "rockfall",
	}
	# 坑口の前
	_blob(Vector2(57.6, 36.0), Vector2(4.9, 4.7), 0.0)
	_strip(57, 31, 61, 34, 0.0)
	# 足場の橋
	_span(48, 35, 52, 37, 0.0)
	for z in range(35, 38):
		_cell(53, z, 0.0)
		_cell(47, z, 0.0)
	# 選り分け場
	_blob(Vector2(43.0, 36.0), Vector2(4.9, 4.8), 0.0)
	# 石段と、荷車だまり
	_strip(35, 35, 38, 37, 0.0)
	_blob(Vector2(31.0, 34.4), Vector2(4.8, 4.6), 0.75)
	# 短い橋と、崩れた広間
	_span(24, 31, 26, 33, 0.75)
	for z in range(31, 34):
		_cell(23, z, 0.75)
		_cell(27, z, 0.75)
	_blob(Vector2(18.6, 31.4), Vector2(5.4, 4.3), 0.75)
	# 門と、広場
	for z in range(22, 29):
		for x in range(17, 20):
			_cell(x, z, 0.75)
	for z in range(10, 23):
		for x in range(9, 23):
			if Vector2(x, z).distance_to(PLAZA) <= PLAZA_R:
				_cell(x, z, 0.0)
	ramps = [
		{"rect": Rect2(35.5, 34.5, 3, 3), "axis": "x", "from": 0.75, "to": 0.0},
		{"rect": Rect2(16.5, 21.5, 3, 3), "axis": "z", "from": 0.0, "to": 0.75},
	]
	for z in range(33, 40):
		for x in range(34, 37):
			if walkable(x, z):
				level[z * W + x] = 0.75
	for x in range(17, 20):
		level[22 * W + x] = 0.0
	_furnish()


func turf(_x: int, _z: int) -> float:
	return 1.0


func _floor_height(px: float, pz: float) -> float:
	return ground(Vector2(px, pz)) if walkable(roundi(px), roundi(pz)) else -3.0


func view(p: Vector2) -> Variant:
	var t := 1.0 - smoothstep(6.0, 18.0, p.distance_to(PLAZA))
	return Vector2(1.25, 0.31).lerp(Vector2(1.62, 0.17), t)


func _lamp(x: float, z: float, a: float, i: float = 2.5, r: float = 8.5) -> void:
	_put("post", x, z, a)
	_solid(x, z, 0.16, 0.16, 0.6)
	var tip := Vector2(sin(a), cos(a)) * 0.5
	lamps.append({"x": x + tip.x, "y": ground(Vector2(x, z)) + 1.75, "z": z + tip.y, "col": LAMP, "i": i, "r": r})


func _rock(x: float, z: float, s: float) -> void:
	_put("boulder", x, z, x * 7.0 + z, {"s": s})
	_solid(x, z, s * 0.85, s * 0.85, s * 0.9)


func _furnish() -> void:
	# --- 坑口の前
	_put("mouth", 59.0, 31.0)
	for d in [-1, 1]:
		_solid(59.0 + d * 1.9, 31.4, 0.35, 0.5, 3.0)
	lamps.append({"x": 59.0, "y": 2.55, "z": 32.4, "col": LAMP, "i": 2.8, "r": 8.5})
	_lamp(54.6, 33.0, 0.7)
	_lamp(60.8, 38.0, -2.3, 2.3, 7.5)
	_put("ore_cart", 61.2, 35.6, 1.2, {"tip": false})
	_solid(61.2, 35.6, 0.6, 0.7, 0.9)
	_rock(54.6, 39.4, 0.6)
	_rock(61.4, 33.6, 0.5)
	_crates(56.0, 40.0, 1, 0.2)
	_crates(57.0, 40.1, 2, -0.08)
	_barrel(58.1, 40.2)
	_put("timbers", 60.0, 39.4, 0.7)
	_solid(60.0, 39.4, 0.8, 0.5, 0.5)
	# --- 選り分け場。鉱石のふるいと、折れた柱
	_lamp(46.2, 32.9, 0.2)
	_lamp(40.0, 39.6, 2.4, 2.4, 8.0)
	_lamp(46.6, 39.2, -2.6, 2.1, 7.0)
	_put("sluice", 41.6, 32.4, PI / 2)
	_solid(41.6, 32.4, 1.4, 0.5, 1.2)
	_put("ore_pile", 44.2, 40.0, 0.0, {"s": 1.0})
	_solid(44.2, 40.0, 0.9, 0.6, 0.6)
	_put("ore_cart", 43.6, 38.6, 1.35, {"tip": true})
	_solid(43.6, 38.7, 0.7, 0.5, 0.7)
	_rock(39.2, 33.2, 0.6)
	_rock(47.2, 34.0, 0.4)
	_barrel(38.8, 38.6)
	# --- 荷車だまり
	_lamp(33.4, 31.4, -0.6)
	_lamp(27.6, 37.4, 1.4, 2.4, 8.0)
	_put("ore_cart", 32.4, 36.2, PI / 2, {"tip": false})
	_solid(32.4, 36.2, 0.8, 0.5, 0.9)
	_put("ore_cart", 30.6, 38.2, 0.5, {"tip": true})
	_solid(30.6, 38.2, 0.6, 0.6, 0.7)
	_crates(29.0, 30.6, 2, 0.05)
	_crates(30.0, 30.4, 1, -0.12)
	_barrel(28.2, 31.0)
	_rock(34.4, 33.0, 0.45)
	_rock(27.4, 34.6, 0.5)
	# --- 崩れた広間。落ちてきた大岩と、へし折れた支柱
	_lamp(22.2, 28.8, -0.4)
	_lamp(14.4, 29.2, 0.8)
	_lamp(16.6, 34.8, 2.0, 2.2, 7.5)
	_put("fall", 21.4, 34.4, 0.4, {"s": 1.4})
	_solid(21.4, 34.4, 1.3, 0.9, 1.2)
	_put("prop", 15.4, 28.3, 0.3, {"lean": 0.35})
	_solid(15.4, 28.3, 0.25, 0.25, 1.0)
	_put("prop", 22.8, 30.2, 1.2, {"lean": -0.2})
	_solid(22.8, 30.2, 0.25, 0.25, 1.0)
	_put("ore_pile", 14.0, 32.0, 0.0, {"s": 0.9})
	_solid(14.0, 32.0, 0.6, 0.8, 0.5)
	_put("timbers", 18.6, 35.3, 0.05)
	_solid(18.6, 35.3, 1.1, 0.35, 0.5)
	# --- 門
	_put("gate", gate.x, gate.y)
	for d in [-1, 1]:
		_solid(gate.x + d * 1.45, gate.y + 0.75, 0.3, 0.3, 2.6)
	_lamp(20.0, 27.8, -2.4, 2.2, 7.0)
	# --- 巻き上げ塔の前の広場
	var side := Vector2(OUT.y, -OUT.x)
	for d in [-1, 1]:
		var q: Vector2 = PLAZA + side * d * 4.7 + OUT * 0.4
		_put("brazier", q.x, q.y)
		_solid(q.x, q.y, 0.35, 0.35, 0.6)
		lamps.append({"x": q.x, "y": 1.45, "z": q.y, "col": Color(1.0, 0.56, 0.22), "i": 3.6, "r": 10.5, "glow": 4.2})
	_rock(20.6, 19.4, 0.55)
	_rock(12.0, 20.4, 0.6)
	_put("ore_pile", 19.8, 13.6, 0.0, {"s": 1.0})
	_solid(19.8, 13.6, 0.8, 0.7, 0.6)
	# --- 巻き上げ塔の灯り
	for q in [[-4.6, 4.6, 4.2, 3.2, 10.0], [4.7, 7.6, 3.9, 3.0, 10.0], [-3.7, 11.8, 3.3, 2.6, 9.0], [3.4, 15.0, 2.9, 2.8, 9.0], [1.6, 21.6, 3.2, 6.0, 15.0], [-2.3, 23.6, 2.2, 3.0, 9.0], [10.2, 3.4, 4.4, 3.2, 9.0]]:
		var w: Vector2 = TOWER + side * q[0] + OUT * q[2]
		lamps.append({"x": w.x, "y": q[1], "z": w.y, "col": LAMP, "i": q[3], "r": q[4], "hidden": true, "glow": 3.4 if q[3] < 5.0 else 7.0, "tower": true})
	# 縦穴の底からもれる灯り
	var h := TOWER
	lamps.append({"x": h.x, "y": -4.0, "z": h.y, "col": Color(1.0, 0.36, 0.12), "i": 6.0, "r": 12.0, "hidden": true})
