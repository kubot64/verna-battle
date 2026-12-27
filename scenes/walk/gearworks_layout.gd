extends "res://scenes/walk/walk_layout.gd"
## 止まらない歯車工場の間取り。
## だれもいないのに動きつづける工場を、動くベルトに乗り、大歯車のあいだを抜けて、奥の大炉まで進む。
## 搬入口（右下）→ 組み立て場 → 大歯車のあいだの上りのベルト → 炉の間 → 鉄の渡り → 歯車の間 → ベルト → 炉前 → 門 → 大炉の前の組み立て台（左奥）。

const PLAZA := Vector2(14.0, 17.0)
const PLAZA_R := 6.0
const OUT := Vector2(0.70711, 0.70711)
## 大炉のまんなか
const TOWER := PLAZA - OUT * 9.6
const FIRE := Color(1.0, 0.44, 0.14)
const LAMP := Color(1.0, 0.62, 0.28)
## 大歯車の歯1つぶんの半径（歯の数に掛けると、かみ合う半径になる）
const TOOTH := 0.17


func _init() -> void:
	_setup(66, 58)
	water_y = -3.4
	height_scale = 10.0
	tall_map = true
	boss_near = 5.2
	start = Vector2(56.4, 47.2)
	gate = Vector2(22.4, 18.0)
	gate_a = PI / 2
	view_min = 20.0
	tower = {"at": TOWER, "r": 6.0, "near": 25.0, "mid": 33.0, "far": 58.0, "scale": [0.56, 0.38], "side": [-1.8, -2.6], "up": [7.0, 6.4], "tall": 34.0, "melt": Vector2(-3.0, 2.4)}
	homes = [Vector2(41.4, 46.4), Vector2(41.6, 30.6), Vector2(42.6, 18.2), Vector2(28.4, 19.0), PLAZA - OUT * 2.2]
	roam = [1.4, 1.5, 1.4, 1.3, 0.0]
	look = {
		"ambient": Vector3(0.250, 0.185, 0.185), "back": Color(0.155, 0.068, 0.050),
		"fog": Vector3(0.185, 0.066, 0.036), "fog_power": 0.45, "abyss": 12.0, "sea": false, "dry": true, "song": "factory",
		"motes": {"n": 200, "size": 0.055, "tint": Vector3(0.95, 0.34, 0.08), "flow": Vector3(0.10, 0.85, -0.06), "warm": 0.2, "amount": 1.0, "twinkle": 1.0},
		"rubble": Color(0.30, 0.22, 0.18, 0),
	}
	# 床
	_strip(51, 42, 59, 50, 0.0)
	_strip(37, 41, 45, 50, 0.0)
	_strip(37, 27, 47, 34, 1.2)
	_strip(38, 15, 46, 21, 1.2)
	_strip(25, 14, 32, 23, 2.0)
	_strip(18, 17, 24, 19, 2.0)
	for z in range(10, 25):
		for x in range(7, 22):
			if Vector2(x, z).distance_to(PLAZA) <= PLAZA_R and at(x, z) == VOID:
				_cell(x, z, 2.0)
	# 動くベルトと、鉄の渡り
	_span(46, 45, 50, 47, 0.0)
	_span(41, 35, 43, 40, 0.6)
	_span(33, 17, 37, 19, 1.6)
	_span(41, 22, 43, 26, 1.2)
	ramps = [
		{"rect": Rect2(40.5, 34.5, 3, 6), "axis": "z", "from": 1.2, "to": 0.0},
		{"rect": Rect2(32.5, 16.5, 5, 3), "axis": "x", "from": 2.0, "to": 1.2},
	]
	# rect は動く面、dir は流れる向き。乗っていると、そちらへ運ばれる
	look["belts"] = [
		{"rect": Rect2(45.5, 44.5, 5, 3), "dir": Vector2(-1, 0)},
		{"rect": Rect2(40.5, 34.5, 3, 6), "dir": Vector2(0, -1)},
		{"rect": Rect2(32.5, 16.5, 5, 3), "dir": Vector2(-1, 0)},
	]
	look["belt_speed"] = 1.5
	# 飾りの搬送ベルト: from から to へ、荷が流れつづける
	look["lines"] = [
		{"from": Vector3(35.7, 0.7, 51.4), "to": Vector3(35.7, 0.7, 40.4)},
		{"from": Vector3(48.4, 4.3, 40.0), "to": Vector3(62.4, 4.3, 40.0)},
		{"from": Vector3(27.0, 2.9, 12.2), "to": Vector3(38.0, 2.9, 12.2)},
	]
	_turns()
	_furnish()


## まわりつづける歯車: at（中心）、axis（軸）、n（歯の数）、t（歯の大きさ）、speed（1秒に回る角度）、phase（歯の合わせ）
func _turns() -> void:
	var list: Array = []
	var w := 0.42
	var put := func(p: Vector3, axis: Vector3, n: int, t: float, speed: float, phase: float = 0.0, wide: float = 0.5, tall_one: bool = false) -> void:
		list.append({"at": p, "axis": axis, "n": n, "t": t, "speed": speed, "phase": phase, "wide": wide, "tower": tall_one})
	# 上りのベルトの両わき
	put.call(Vector3(38.7, 0.3, 37.5), Vector3.RIGHT, 15, TOOTH, w)
	put.call(Vector3(45.4, -0.5, 37.5), Vector3.RIGHT, 16, TOOTH, w)
	# 搬入口の向こうの、いちばん大きな歯車とその相手
	_pair(put, Vector3(55.0, -3.4, 33.6), Vector3.BACK, 38, 19, 0.45, w * 0.42, 0.8)
	# 左の谷の歯車
	_pair(put, Vector3(30.4, -3.8, 33.0), Vector3.RIGHT, 36, 18, -2.75, w * 0.45, 0.8)
	# 歯車の間の壁
	_pair(put, Vector3(40.4, 3.6, 14.56), Vector3.BACK, 11, 8, 0.25, -w * 1.3, 0.34)
	var last: Dictionary = list.back()
	var q: Vector3 = last["at"] + Vector3(cos(-0.75), sin(-0.75), 0) * (8 + 7) * TOOTH
	put.call(q, Vector3.BACK, 7, TOOTH, -last["speed"] * 8.0 / 7.0, _mesh_phase(8, last["phase"], 7, -0.75), 0.34)
	# 組み立て台をとりまく歯の輪
	put.call(Vector3(PLAZA.x, 1.42, PLAZA.y), Vector3.UP, 44, TOOTH, 0.11, 0.0, 0.5)
	list.back()["ring"] = true
	# 大炉の正面
	var face := Vector3(OUT.x, 0, OUT.y)
	var c := Vector3(TOWER.x, 17.4, TOWER.y) + face * 4.6
	var big := {"n": 26, "speed": 0.30, "phase": 0.0}
	put.call(c, face, big["n"], TOOTH, big["speed"], 0.0, 0.9, true)
	for d in [-1, 1]:
		var n: int = 15 if d < 0 else 12
		var a := PI - 0.62 if d < 0 else 0.80
		var side := Vector3(OUT.y, 0, -OUT.x)
		var p: Vector3 = c + (side * cos(a) + Vector3.UP * sin(a)) * (big["n"] + n) * TOOTH
		put.call(p, face, n, TOOTH, -big["speed"] * big["n"] / n, _mesh_phase(big["n"], 0.0, n, a), 0.8, true)
	look["turns"] = list


## かみ合う2つの歯車。a は1つめから見た2つめの向き（軸の手前から見て、右が0、上が PI/2）
func _pair(put: Callable, p: Vector3, axis: Vector3, n: int, m: int, a: float, speed: float, wide: float) -> void:
	put.call(p, axis, n, TOOTH, speed, 0.0, wide)
	var side := Vector3.UP.cross(axis)
	put.call(p + (side * cos(a) + Vector3.UP * sin(a)) * (n + m) * TOOTH, axis, m, TOOTH, -speed * n / m, _mesh_phase(n, 0.0, m, a), wide)


## 相手の歯のあいだに、こちらの歯が入る角度
func _mesh_phase(n: int, phase: float, m: int, a: float) -> float:
	# 1つめの歯の並びの、a の向きでのずれ（歯いくつぶんか）
	var k := fposmod((a - phase) * n / TAU, 1.0)
	return a + PI + (k + 0.5) * TAU / m


func turf(_x: int, _z: int) -> float:
	return 0.35


func _floor_height(px: float, pz: float) -> float:
	return ground(Vector2(px, pz)) if walkable(roundi(px), roundi(pz)) else -3.0


func view(p: Vector2) -> Variant:
	var t := 1.0 - smoothstep(7.0, 18.0, p.distance_to(PLAZA))
	return Vector2(1.25, 0.31).lerp(Vector2(1.62, 0.17), t)


func _lamp(x: float, z: float, a: float, i: float = 2.3, r: float = 7.5) -> void:
	_put("hook", x, z, a)
	_solid(x, z, 0.14, 0.14, 0.3)
	var tip := Vector2(sin(a), cos(a)) * 0.42
	lamps.append({"x": x + tip.x, "y": ground(Vector2(x, z)) + 1.62, "z": z + tip.y, "col": LAMP, "i": i, "r": r})


## 火の見える炉。north なら北の壁（+z を向く）、でなければ西の壁（+x を向く）
func _furnace(x: float, z: float, north: bool, y: float, s: float = 1.0, i: float = 2.9, r: float = 10.0) -> void:
	_put("furnace", x, z, 0.0 if north else PI / 2, {"y": y, "s": s})
	var o := Vector2(0, 1.25) if north else Vector2(1.25, 0)
	lamps.append({"x": x + o.x * s, "y": y + 0.95 * s, "z": z + o.y * s, "col": FIRE, "i": i, "r": r, "glow": 4.4 * s})


func _wall_panels(x0: float, x1: float, line: float, north: bool, y: float, h: float, kinds: String) -> void:
	var n := kinds.length()
	for k in n:
		if kinds[k] == ".":
			continue
		var t := lerpf(x0, x1, (k + 0.5) / n)
		_put("panel", t if north else line, line if north else t, 0.0 if north else PI / 2, {"y": y, "h": h, "w": (x1 - x0) / n, "look": kinds[k]})


func _furnish() -> void:
	# --- 搬入口。荷の扉と、積まれた箱
	_wall_panels(50.5, 59.5, 41.2, true, 0.0, 3.2, "pdDg")
	_lamp(52.0, 42.8, 0.3)
	_lamp(58.8, 43.2, -0.4, 2.2, 7.0)
	_crates(58.6, 45.0, 2, 0.1)
	_crates(58.7, 46.0, 1, -0.2)
	_crates(54.2, 49.6, 1, 0.3)
	_barrel(53.2, 49.8)
	_barrel(59.0, 49.0)
	_put("gearpile", 51.6, 49.4, 0.4)
	_solid(51.6, 49.4, 0.6, 0.5, 0.6)
	_put("cart", 55.6, 43.4, 0.5)
	_solid(55.6, 43.4, 0.6, 0.7, 0.7)
	# --- 組み立て場。作りかけの人形が並ぶ
	_wall_panels(36.5, 40.5, 40.2, true, 0.0, 2.7, "pg")
	_wall_panels(43.5, 45.5, 40.2, true, 0.0, 2.3, "p")
	for k in 3:
		_put("stand", 38.0, 42.6 + k * 2.4, 0.9 + k * 0.15, {"n": k})
		_solid(38.0, 42.6 + k * 2.4, 0.42, 0.42, 1.3)
	_put("bench", 44.6, 42.0, 0.0)
	_solid(44.6, 42.0, 0.9, 0.45, 0.8)
	_put("bench", 42.2, 49.7, 0.0, {"n": 1})
	_solid(42.2, 49.7, 1.0, 0.45, 0.8)
	_lamp(45.2, 49.4, 2.4)
	_lamp(39.6, 41.4, 0.4, 2.1, 7.0)
	_crates(45.2, 43.2, 1, 0.2)
	_put("gearpile", 37.8, 49.6, 1.0)
	_solid(37.8, 49.6, 0.5, 0.5, 0.6)
	# --- 炉の間
	_furnace(38.8, 26.0, true, 1.2, 1.15)
	_furnace(46.3, 26.0, true, 1.2, 1.0)
	_furnace(35.9, 31.0, false, 1.2, 1.2)
	_put("coal", 46.4, 29.0, 0.3)
	_solid(46.4, 29.0, 0.7, 0.7, 0.7)
	_put("coal", 38.0, 33.6, 1.2)
	_solid(38.0, 33.6, 0.6, 0.6, 0.6)
	_put("anvil", 45.2, 33.4, 0.6)
	_solid(45.2, 33.4, 0.45, 0.35, 0.7)
	_put("boiler", 47.0, 32.0, 0.0, {"h": 1.7})
	_solid(47.0, 32.0, 0.5, 0.5, 1.7)
	_barrel(38.2, 28.4)
	# --- 鉄の渡りの下を、溶けた鉄が流れる
	for q in [[40.0, 24.2, 6.0], [44.6, 24.2, 6.0]]:
		lamps.append({"x": q[0], "y": -3.2, "z": q[1], "col": FIRE, "i": 3.2, "r": q[2] + 3.0, "glow": 5.0})
	# --- 歯車の間
	_wall_panels(37.5, 46.5, 14.2, true, 1.2, 4.2, "GGGG")
	_put("press", 39.0, 20.6, 0.0)
	_solid(39.0, 20.6, 0.55, 0.45, 1.6)
	_put("boiler", 45.9, 15.9, 0.0, {"h": 2.1})
	_solid(45.9, 15.9, 0.5, 0.5, 2.1)
	_lamp(38.7, 15.7, 0.4, 2.3, 7.5)
	_lamp(46.0, 20.6, -0.8, 2.2, 7.0)
	_put("gearpile", 45.0, 21.0, 0.2)
	_solid(45.0, 21.0, 0.5, 0.4, 0.6)
	# --- 炉前
	_furnace(27.2, 13.0, true, 2.0, 1.1)
	_furnace(31.0, 13.0, true, 2.0, 0.9, 2.5, 9.0)
	_wall_panels(19.6, 23.4, 24.2, false, 2.0, 2.0, "p")
	_put("coal", 25.8, 21.9, 0.2)
	_solid(25.8, 21.9, 0.7, 0.7, 0.7)
	_put("boiler", 32.0, 22.6, 0.0, {"h": 1.5})
	_solid(32.0, 22.6, 0.5, 0.5, 1.5)
	_put("boiler", 30.8, 22.8, 0.0, {"h": 1.1})
	_solid(30.8, 22.8, 0.5, 0.5, 1.1)
	_put("anvil", 26.0, 15.6, -0.5)
	_solid(26.0, 15.6, 0.45, 0.35, 0.7)
	# --- 門
	_put("gate", gate.x, gate.y, gate_a)
	for d in [-1, 1]:
		_solid(gate.x + 0.75, gate.y + d * 1.45, 0.3, 0.3, 2.6)
	_lamp(25.4, 16.2, 0.9, 2.2, 7.0)
	# --- 大炉の前の組み立て台
	var side := Vector2(OUT.y, -OUT.x)
	for d in [-1, 1]:
		for k in 2:
			var q: Vector2 = PLAZA + side * d * (5.1 - k * 0.8) + OUT * (0.5 - k * 3.1)
			_put("brazier", q.x, q.y, PI / 4)
			_solid(q.x, q.y, 0.42, 0.42, 1.2)
			lamps.append({"x": q.x, "y": 3.55, "z": q.y, "col": FIRE, "i": 1.9, "r": 8.5, "glow": 2.4})
	# --- 谷の歯車とベルトを照らす、下からの火明かり
	for q in [[52.0, 1.0, 37.0, 6.0, 15.0], [47.6, 2.6, 38.0, 2.2, 7.0], [37.6, 3.4, 38.6, 2.0, 7.0], [34.0, 1.0, 37.0, 6.0, 15.0], [35.6, 2.8, 46.0, 2.2, 8.0], [54.0, 6.2, 41.6, 3.0, 9.0], [42.0, 4.6, 16.4, 2.4, 7.0]]:
		lamps.append({"x": q[0], "y": q[1], "z": q[2], "col": FIRE, "i": q[3], "r": q[4], "hidden": true})
	# --- 大炉の火
	for q in [[0.0, 5.2, 7.2, 4.6, 17.0, 12.0], [-7.6, 4.0, 5.0, 3.6, 11.0, 4.6], [7.6, 4.0, 5.0, 3.6, 11.0, 4.6], [0.0, 17.4, 7.6, 4.2, 12.0, 0.0], [-2.6, 34.6, 0.0, 3.0, 9.0, 7.0], [2.4, 31.8, 0.4, 3.0, 9.0, 5.0]]:
		var w: Vector2 = TOWER + side * q[0] + OUT * q[2]
		var l := {"x": w.x, "y": q[1], "z": w.y, "col": FIRE, "i": q[3], "r": q[4], "hidden": true}
		if q[5] > 0.0:
			l.merge({"glow": q[5], "tint": Vector3(1.0, 0.40, 0.11), "tower": true})
		lamps.append(l)
