extends "res://scenes/walk/walk_layout.gd"
## 封じられた古い採掘場の間取り。
## すり鉢のように掘り下げた切り羽の段を、結晶の光をたよりに底へ下りていく。
## 封じの縄の前（右、いちばん高い）→ 石切り場 → 結晶の段 → 石工の作業場 → 底の広場 → 門 → 封印の大扉の前（左奥、いちばん低い）。

const PLAZA := Vector2(14.0, 17.0)
const PLAZA_R := 6.0
const OUT := Vector2(0.70711, 0.70711)
## 封印の大扉のまんなか
const TOWER := PLAZA - OUT * 8.6
## 扉の円い封印の高さと半径
const SEAL_Y := 13.0
const LAMP := Color(1.0, 0.60, 0.28)
const GLOW := Color(0.34, 0.78, 1.0)
const TINT := Vector3(0.16, 0.52, 0.80)


func _init() -> void:
	_setup(66, 58)
	water_y = -3.4  # 遠い大扉は、これより低い石の手前に描く
	height_scale = 10.0
	tall_map = true
	boss_near = 5.2
	start = Vector2(55.4, 46.4)
	gate = Vector2(22.4, 18.0)
	gate_a = PI / 2
	view_min = 20.0
	tower = {"at": TOWER, "r": 6.0, "near": 25.0, "mid": 33.0, "far": 58.0, "scale": [0.56, 0.38], "side": [-1.8, -2.6], "up": [7.0, 6.4], "tall": 30.0, "melt": Vector2(-1.0, 8.0)}
	homes = [Vector2(43.2, 45.6), Vector2(42.0, 34.0), Vector2(41.8, 22.4), Vector2(28.8, 19.4), PLAZA - OUT * 2.0]
	roam = [1.4, 1.4, 1.5, 1.3, 0.0]
	look = {
		"ambient": Vector3(0.215, 0.190, 0.330), "back": Color(0.098, 0.088, 0.165),
		"fog": Vector3(0.104, 0.098, 0.138), "fog_power": 0.45, "abyss": 11.0, "sea": false, "dry": true, "song": "quarry",
		"motes": {"n": 240, "size": 0.06, "tint": Vector3(0.16, 0.42, 0.62), "flow": Vector3(0.06, 0.22, -0.05), "warm": 0.1, "amount": 1.0, "twinkle": 1.0},
		"spin": Vector3(TOWER.x + OUT.x * 1.9, SEAL_Y, TOWER.y + OUT.y * 1.9), "rubble": Color(0.36, 0.345, 0.46, 0),
	}
	# 封じの縄の前
	_blob(Vector2(54.6, 46.0), Vector2(4.8, 4.6), 3.0)
	# 下り、石切り場
	_strip(47, 45, 50, 47, 2.25)
	_lay(Vector2(43.0, 45.6), Vector2(4.9, 4.4), 2.25)
	_strip(41, 37, 43, 42, 1.5)
	# 結晶の段
	_lay(Vector2(42.0, 34.0), Vector2(5.0, 4.3), 1.5)
	_strip(41, 25, 43, 30, 0.75)
	# 石工の作業場
	_lay(Vector2(42.0, 22.0), Vector2(5.0, 4.4), 0.75)
	_strip(32, 18, 38, 20, 0.0)
	# 底の広場と、門
	_lay(Vector2(28.8, 19.0), Vector2(4.9, 4.4), 0.0)
	_strip(18, 17, 26, 19, 0.0)
	for z in range(10, 25):
		for x in range(7, 22):
			if Vector2(x, z).distance_to(PLAZA) <= PLAZA_R and at(x, z) == VOID:
				_cell(x, z, 0.0)
	ramps = [
		{"rect": Rect2(47.5, 44.5, 3, 3), "axis": "x", "from": 2.25, "to": 3.0},
		{"rect": Rect2(40.5, 38.5, 3, 3), "axis": "z", "from": 1.5, "to": 2.25},
		{"rect": Rect2(40.5, 26.5, 3, 3), "axis": "z", "from": 0.75, "to": 1.5},
		{"rect": Rect2(34.5, 17.5, 3, 3), "axis": "x", "from": 0.0, "to": 0.75},
	]
	for x in range(37, 39):
		for z in range(18, 21):
			level[z * W + x] = 0.75
	for x in range(41, 44):
		level[42 * W + x] = 2.25
		level[41 * W + x] = 2.25
		level[30 * W + x] = 1.5
		level[29 * W + x] = 1.5
	for z in range(45, 48):
		level[z * W + 50] = 3.0
	_furnish()


## 先に置いた坂道の上にも、段の床を敷く
func _lay(c: Vector2, r: Vector2, y: float) -> void:
	for z in range(int(c.y - r.y) - 1, int(c.y + r.y) + 2):
		for x in range(int(c.x - r.x) - 1, int(c.x + r.x) + 2):
			var d := Vector2((x - c.x) / r.x, (z - c.y) / r.y)
			# 切り出したあとの、角ばった縁
			if maxf(absf(d.x), absf(d.y)) * 0.55 + d.length() * 0.5 <= 1.0:
				_cell(x, z, y)


func turf(_x: int, _z: int) -> float:
	return 0.55


func _floor_height(px: float, pz: float) -> float:
	return ground(Vector2(px, pz)) if walkable(roundi(px), roundi(pz)) else -3.0


func view(p: Vector2) -> Variant:
	var t := 1.0 - smoothstep(7.0, 18.0, p.distance_to(PLAZA))
	return Vector2(1.25, 0.31).lerp(Vector2(1.62, 0.17), t)


func _lamp(x: float, z: float, a: float, i: float = 2.4, r: float = 8.0) -> void:
	_put("post", x, z, a)
	_solid(x, z, 0.16, 0.16, 0.6)
	var tip := Vector2(sin(a), cos(a)) * 0.5
	lamps.append({"x": x + tip.x, "y": ground(Vector2(x, z)) + 1.75, "z": z + tip.y, "col": LAMP, "i": i, "r": r})


## 光る結晶
func _crystal(x: float, z: float, s: float, i: float = 2.6, r: float = 7.5) -> void:
	_put("crystals", x, z, x * 5.0 + z, {"s": s})
	_solid(x, z, 0.42 * s, 0.42 * s, 0.7 * s)
	lamps.append({"x": x, "y": ground(Vector2(x, z)) + 0.9 * s, "z": z, "col": GLOW, "i": i, "r": r, "glow": 2.6 * s, "tint": TINT})


## 切り出した石
func _slab(x: float, z: float, a: float, n: int = 1) -> void:
	_put("slab", x, z, a, {"n": n})
	_solid(x, z, 0.75, 0.6, 0.62 * n)


func _furnish() -> void:
	# --- 封じの縄の前
	for d in [-1, 1]:
		_put("ward", 51.6, 46.0 + d * 2.1, 0.0)
		_solid(51.6, 46.0 + d * 2.1, 0.3, 0.3, 1.8)
	_lamp(56.4, 42.4, 0.2)
	_lamp(53.0, 49.6, 1.2, 2.2, 7.5)
	_slab(57.6, 44.4, 0.3, 2)
	_crates(56.4, 49.2, 1, 0.2)
	_barrel(57.3, 48.6)
	_put("sign", 53.4, 42.8, 0.5)
	_solid(53.4, 42.8, 0.5, 0.2, 1.2)
	# --- 石切り場。起重機と、切り出しかけの石
	_put("crane", 40.0, 42.8, 0.5)
	_solid(40.0, 42.8, 0.6, 0.6, 2.4)
	_slab(45.6, 42.8, 0.05, 2)
	_slab(39.4, 46.8, 0.2, 1)
	_slab(45.4, 48.6, -0.1, 1)
	_crystal(39.2, 49.0, 0.9)
	_lamp(46.6, 43.8, -0.9, 2.1, 7.0)
	_put("wedges", 42.0, 48.8, 0.3)
	_solid(42.0, 48.8, 0.5, 0.3, 0.4)
	# --- 結晶の段
	_crystal(38.4, 31.4, 1.35, 3.2, 9.0)
	_crystal(46.0, 36.8, 1.1)
	_crystal(45.8, 31.2, 0.7, 2.0, 6.0)
	_crystal(38.2, 37.0, 0.8, 2.2, 6.5)
	_slab(46.0, 33.6, 1.4, 1)
	# --- 石工の作業場。彫りかけの石人形
	_put("statue", 39.0, 18.6, 0.5, {"cut": 0})
	_solid(39.0, 18.6, 0.6, 0.6, 1.8)
	_put("statue", 45.4, 19.0, -0.2, {"cut": 1})
	_solid(45.4, 19.0, 0.6, 0.6, 1.4)
	_slab(45.8, 24.6, 0.4, 2)
	_slab(38.4, 24.8, -0.2, 1)
	_lamp(43.4, 17.9, 0.1)
	_crystal(46.4, 21.8, 0.9)
	_put("wedges", 40.0, 25.4, -0.4)
	_solid(40.0, 25.4, 0.5, 0.3, 0.4)
	_crystal(37.6, 21.8, 0.7, 2.0, 6.0)
	# --- 底の広場
	_put("statue", 27.4, 15.4, 0.6, {"cut": 2})
	_solid(27.4, 15.4, 0.6, 0.6, 2.0)
	_crystal(31.6, 15.6, 1.0)
	_crystal(25.4, 22.4, 1.2, 3.0, 8.5)
	_slab(32.0, 22.4, 0.3, 1)
	_put("fallen", 29.4, 22.9, 0.1)
	_solid(29.4, 22.9, 1.2, 0.4, 0.6)
	# --- 門
	_put("gate", gate.x, gate.y, gate_a)
	for d in [-1, 1]:
		_solid(gate.x + 0.75, gate.y + d * 1.45, 0.3, 0.3, 2.6)
	_lamp(25.0, 15.9, 0.5, 2.2, 7.0)
	# --- 封印の大扉の前
	var side := Vector2(OUT.y, -OUT.x)
	for d in [-1, 1]:
		for k in 2:
			var q: Vector2 = PLAZA + side * d * (5.0 - k * 0.7) + OUT * (0.4 - k * 3.0)
			_put("pillar", q.x, q.y, PI / 4, {"h": 2.6 if (k + d) % 2 else 1.5})
			_solid(q.x, q.y, 0.5, 0.5, 2.4)
			if k == 0:
				lamps.append({"x": q.x, "y": 3.0 if (k + d) % 2 else 1.9, "z": q.y, "col": GLOW, "i": 3.4, "r": 9.5, "glow": 3.4, "tint": TINT})
	_crystal(17.6, 21.4, 0.8)
	_crystal(9.6, 20.0, 0.9)
	# --- 大扉の光
	for q in [[0.0, SEAL_Y, 4.6, 7.0, 15.0, 9.0], [-4.6, 3.0, 4.6, 3.4, 11.0, 4.0], [4.8, 4.4, 4.6, 3.4, 11.0, 4.0], [0.0, 22.6, 4.0, 3.0, 11.0, 0.0]]:
		var w: Vector2 = TOWER + side * q[0] + OUT * q[2]
		var l := {"x": w.x, "y": q[1], "z": w.y, "col": GLOW, "i": q[3], "r": q[4], "hidden": true}
		if q[5] > 0.0:
			l.merge({"glow": q[5], "tint": TINT, "tower": true})
		lamps.append(l)
