extends "res://scenes/walk/walk_layout.gd"
## 凍てつく峠道の間取り。
## 霧の沈む深い谷のふちを、つり橋と雪の踏み跡で登っていく。
## 見張り小屋の前（下）→ つり橋 → 松の棚 → 石段 → 石積みの曲がり角 → つり橋 → 山賊の野営地 → 石段 → 風の広場 → 門 → 凍った滝つぼ（上）。
## 滝つぼの奥に、谷を閉じるほど大きな、凍った滝がかかる。

const PLAZA := Vector2(16.0, 17.0)
const PLAZA_R := 5.8
const OUT := Vector2(0.70711, 0.70711)
## 凍った滝の根もと
const TOWER := PLAZA - OUT * 9.4
const LAMP := Color(1.0, 0.60, 0.27)
const ICE := Color(0.36, 0.72, 1.0)
## 雪の踏み跡。続けて結ぶ点
const TRAIL := [Vector2(44.4, 57.0), Vector2(44.0, 50.0), Vector2(44.0, 40.0), Vector2(44.0, 33.0), Vector2(43.0, 29.5), Vector2(38.0, 30.0), Vector2(30.0, 30.4), Vector2(24.0, 31.0), Vector2(18.4, 30.6), Vector2(18.0, 25.0), Vector2(17.0, 20.0)]


func _init() -> void:
	_setup(62, 64)
	water_y = -4.5  # 遠い滝は、これより低い岩の手前に描く
	height_scale = 8.0
	tall_map = true
	boss_near = 4.9
	start = Vector2(44.4, 55.4)
	gate = Vector2(18.0, 25.4)
	view_min = 20.0
	tower = {"at": TOWER, "r": 6.0, "near": 25.0, "mid": 33.0, "far": 58.0, "scale": [0.52, 0.34], "side": [1.6, -3.4], "up": [7.2, 6.4], "tall": 32.0, "melt": Vector2(-1.0, 9.0)}
	homes = [Vector2(44.2, 39.4), Vector2(43.2, 27.8), Vector2(29.4, 30.4), Vector2(18.2, 31.2), PLAZA - OUT * 2.2]
	roam = [1.4, 1.5, 1.1, 1.5, 0.0]
	look = {
		"ambient": Vector3(0.150, 0.215, 0.325), "back": Color(0.115, 0.170, 0.250),
		"fog": Vector3(0.118, 0.146, 0.186), "fog_power": 0.55, "abyss": 10.0, "sea": false, "dry": true, "song": "pass",
		"motes": {"n": 420, "size": 0.075, "tint": Vector3(0.34, 0.40, 0.50), "flow": Vector3(-0.35, -1.15, 0.55), "gust": Vector3(-6.4, -3.4, 5.2), "streak": Vector2(-0.30, -0.11), "warm": 0.35, "amount": 0.6},
		"stir": "blizzard", "rubble": Color(0.72, 0.80, 0.90, 0),
	}
	# 見張り小屋の前
	_blob(Vector2(44.6, 54.6), Vector2(5.6, 4.7), 0.0)
	# つり橋
	_span(43, 45, 45, 49, 0.0)
	for x in range(43, 46):
		_cell(x, 44, 0.0)
		_cell(x, 50, 0.0)
	# 松の棚
	_blob(Vector2(44.0, 39.8), Vector2(4.8, 4.5), 0.0)
	# 石段と、曲がり角
	_strip(43, 32, 45, 36, 0.0)
	_blob(Vector2(43.4, 28.0), Vector2(4.9, 4.5), 0.75)
	for z in range(24, 33):
		for x in range(38, 49):
			if walkable(x, z):
				level[z * W + x] = 0.75
	# 2本目のつり橋と、野営地
	_span(35, 29, 38, 31, 0.75)
	for z in range(29, 32):
		_cell(39, z, 0.75)
		_cell(34, z, 0.75)
	_blob(Vector2(29.8, 30.0), Vector2(4.8, 4.6), 0.75)
	# 石段と、風の広場
	_strip(22, 30, 26, 32, 0.75)
	for z in range(26, 37):
		for x in range(12, 23):
			var d := Vector2((x - 18.2) / 5.2, (z - 31.2) / 4.4)
			if d.length() <= 1.0 + 0.06 * sin(d.angle() * 4.0):
				_cell(x, z, 1.5)
	# 門と、凍った滝つぼ
	for z in range(22, 29):
		for x in range(17, 20):
			_cell(x, z, 1.5)
	for z in range(10, 23):
		for x in range(9, 23):
			if Vector2(x, z).distance_to(PLAZA) <= PLAZA_R:
				_cell(x, z, 1.5)
	ramps = [
		{"rect": Rect2(42.5, 32.5, 3, 3), "axis": "z", "from": 0.75, "to": 0.0},
		{"rect": Rect2(22.5, 29.5, 3, 3), "axis": "x", "from": 1.5, "to": 0.75},
	]
	_furnish()


func turf(_x: int, _z: int) -> float:
	return 1.0


func _floor_height(px: float, pz: float) -> float:
	return ground(Vector2(px, pz)) if walkable(roundi(px), roundi(pz)) else -3.0


func view(p: Vector2) -> Variant:
	var t := 1.0 - smoothstep(6.0, 18.0, p.distance_to(PLAZA))
	return Vector2(1.25, 0.31).lerp(Vector2(1.62, 0.17), t)


func _lamp(x: float, z: float, a: float, i: float = 2.4, r: float = 8.0) -> void:
	_put("post", x, z, a)
	_solid(x, z, 0.16, 0.16, 0.6)
	var tip := Vector2(sin(a), cos(a)) * 0.5
	lamps.append({"x": x + tip.x, "y": ground(Vector2(x, z)) + 1.75, "z": z + tip.y, "col": LAMP, "i": i, "r": r})


func _rock(x: float, z: float, s: float) -> void:
	_put("boulder", x, z, x * 7.0 + z, {"s": s})
	_solid(x, z, s * 0.85, s * 0.85, s * 0.9)


func _pine(x: float, z: float, s: float) -> void:
	_put("pine", x, z, x * 3.0 + z, {"s": s})
	_solid(x, z, 0.3, 0.3, 1.6)


func _flag(x: float, z: float, k: int) -> void:
	_put("flag", x, z, 0.0, {"k": k})
	_solid(x, z, 0.12, 0.12, 0.5)


func _cairn(x: float, z: float, s: float = 1.0) -> void:
	_put("cairn", x, z, x + z, {"s": s})
	_solid(x, z, 0.42 * s, 0.42 * s, 0.9 * s)


func _furnish() -> void:
	# --- 見張り小屋の前
	_put("hut", 48.4, 53.4, -0.12)
	_solid(48.4, 53.4, 1.4, 1.25, 2.4)
	lamps.append({"x": 47.2, "y": 1.5, "z": 55.6, "col": LAMP, "i": 3.0, "r": 8.0, "hidden": true})
	_lamp(41.6, 51.4, 0.5)
	_lamp(46.6, 57.6, -2.2, 2.2, 7.5)
	_put("logs", 41.2, 57.0, 0.5)
	_solid(41.2, 57.0, 0.9, 0.6, 0.7)
	_put("sled", 44.8, 58.2, 1.35)
	_solid(44.8, 58.2, 0.9, 0.5, 0.5)
	_flag(42.2, 50.4, 0)
	_flag(46.0, 50.4, 1)
	_pine(40.0, 53.8, 1.0)
	_barrel(46.4, 52.0)
	# --- 松の棚
	_flag(42.2, 44.0, 2)
	_flag(46.0, 44.0, 0)
	_lamp(41.2, 37.4, 0.6)
	_lamp(47.4, 42.0, -1.9, 2.2, 7.5)
	_pine(40.4, 40.4, 1.15)
	_pine(47.6, 38.0, 1.25)
	_pine(41.6, 42.8, 0.8)
	_rock(47.6, 40.0, 0.5)
	_rock(40.6, 38.8, 0.45)
	_cairn(46.4, 36.4, 0.8)
	# --- 石積みの曲がり角
	_cairn(45.8, 25.6, 1.35)
	_flag(46.9, 26.6, 1)
	_lamp(40.4, 25.8, 0.3)
	_lamp(47.4, 30.2, -1.8, 2.2, 7.5)
	_rock(42.4, 24.6, 0.55)
	_pine(47.4, 28.0, 1.0)
	_put("bones", 41.0, 32.0, 0.6)
	_solid(41.0, 31.9, 0.7, 0.35, 0.4)
	# --- 山賊の野営地。たき火と天幕
	_put("fire", 31.6, 28.6)
	_solid(31.6, 28.6, 0.42, 0.42, 0.4)
	lamps.append({"x": 31.6, "y": 1.55, "z": 28.6, "col": Color(1.0, 0.50, 0.18), "i": 4.2, "r": 10.0, "glow": 4.0})
	_put("tent", 28.6, 26.9, 0.45, {"col": Color(0.30, 0.20, 0.33, 0)})
	_solid(28.6, 26.9, 1.0, 1.0, 1.4)
	_put("tent", 32.4, 33.0, 0.95, {"col": Color(0.34, 0.24, 0.17, 0)})
	_solid(32.6, 32.9, 0.9, 0.9, 1.3)
	_crates(26.4, 28.6, 2, 0.1)
	_crates(26.6, 27.6, 1, -0.2)
	_barrel(29.6, 34.0)
	_lamp(27.4, 33.4, 1.6, 2.1, 7.0)
	_flag(33.8, 28.4, 2)
	# --- 風の広場
	_lamp(21.8, 28.2, -0.4)
	_lamp(14.4, 28.8, 0.8)
	_lamp(16.2, 34.8, 2.0, 2.2, 7.5)
	_cairn(14.2, 31.6, 1.1)
	_flag(20.6, 34.6, 0)
	_flag(13.6, 33.2, 1)
	_rock(21.4, 33.6, 0.6)
	_put("shards", 16.0, 27.6, 0.4, {"s": 0.8})
	_solid(16.0, 27.6, 0.4, 0.4, 0.7)
	# --- 門
	_put("gate", gate.x, gate.y)
	for d in [-1, 1]:
		_solid(gate.x + d * 1.45, gate.y + 0.75, 0.3, 0.3, 2.6)
	# --- 凍った滝つぼ
	var side := Vector2(OUT.y, -OUT.x)
	for d in [-1, 1]:
		var q: Vector2 = PLAZA + side * d * 4.8 + OUT * 0.5
		_put("brazier", q.x, q.y)
		_solid(q.x, q.y, 0.35, 0.35, 0.6)
		lamps.append({"x": q.x, "y": ground(q) + 1.45, "z": q.y, "col": Color(1.0, 0.56, 0.22), "i": 3.0, "r": 8.5, "glow": 4.0})
	for q in [[20.6, 19.6, 0.9], [11.6, 20.0, 1.0], [20.0, 13.4, 1.2], [12.6, 21.4, 0.6]]:
		_put("shards", q[0], q[1], q[0] * 3.0, {"s": q[2]})
		_solid(q[0], q[1], q[2] * 0.5, q[2] * 0.5, q[2])
	# --- 滝の冷たい光
	for q in [[0.0, 3.0, 4.6, 6.0, 15.0], [-3.4, 9.0, 4.0, 4.0, 13.0], [3.0, 14.0, 3.4, 4.0, 13.0], [0.0, 22.0, 3.0, 5.0, 14.0]]:
		var w: Vector2 = TOWER + side * q[0] + OUT * q[2]
		lamps.append({"x": w.x, "y": q[1] + 1.5, "z": w.y, "col": ICE, "i": q[3], "r": q[4], "hidden": true})
