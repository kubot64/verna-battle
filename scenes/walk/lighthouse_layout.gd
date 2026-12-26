extends "res://scenes/walk/walk_layout.gd"
## 霧の灯台の間取り。
## 岬の先（下）→ 草の広場 → 海をまたぐ橋 → 灯台守の小屋 → 灯台の足もとの石畳 → 大階段 → 灯室（上）。
## 奥へ進むほど高くなり、いちばん上の灯室で嵐の灯守りが待つ。

## 灯台の塔。上の面がボスのいる灯室
const TOWER := Vector2(14.0, 9.0)
const TOWER_R := 5.6
const TOP := 4.0
const LENS := Vector2(14.0, 5.7)
const LENS_Y := 5.75

## 踏みならされた道（土の色にする）
const TRACK: Array[Vector2] = [Vector2(33.5, 59.5), Vector2(32.6, 54), Vector2(30.5, 49), Vector2(28, 43), Vector2(24, 40), Vector2(16, 40), Vector2(12.6, 37), Vector2(12.6, 27)]


func _init() -> void:
	_setup(44, 66)
	water_y = -1.35
	height_scale = 8.0
	start = Vector2(33.4, 58.4)
	gate = Vector2(14.0, 17.9)
	homes = [Vector2(31.8, 52.6), Vector2(27.2, 42.0), Vector2(12.8, 37.6), Vector2(14.0, 22.8), Vector2(14.0, 8.8)]
	roam = [1.2, 1.7, 1.6, 1.8, 0.0]
	look = {
		"ambient": Vector3(0.125, 0.185, 0.245), "back": Color(0.10, 0.15, 0.19),
		"fog": Vector3(0.20, 0.285, 0.335), "fog_power": 1.0, "sea": true, "song": "lighthouse",
		"beam": Vector3(LENS.x, LENS_Y, LENS.y),
	}
	_blob(Vector2(33, 56), Vector2(4.7, 4.9), 0.0)
	_strip(30, 47, 32, 51, 0.0)
	_blob(Vector2(28, 42.4), Vector2(5.3, 5.0), 0.75)
	_strip(17, 39, 23, 41, 0.75)
	for z in range(39, 42):
		for x in range(19, 22):
			kind[z * W + x] = BRIDGE
	_blob(Vector2(12, 38), Vector2(5.4, 5.0), 0.75)
	_strip(11, 27, 13, 33, 0.75)
	_strip(7, 19, 21, 26, 1.5)
	# 灯室
	for z in range(0, 19):
		for x in range(6, 23):
			if Vector2(x, z).distance_to(TOWER) <= TOWER_R - 0.75:
				_cell(x, z, TOP)
	_strip(13, 14, 15, 14, TOP)
	_strip(13, 15, 15, 18, 1.5)
	ramps = [
		{"rect": Rect2(29.5, 46.5, 3, 4.0), "axis": "z", "from": 0.75, "to": 0.0},
		{"rect": Rect2(10.5, 26.5, 3, 5.0), "axis": "z", "from": 1.5, "to": 0.75},
		{"rect": Rect2(12.5, 14.5, 3, 4.0), "axis": "z", "from": TOP, "to": 1.5},
	]
	# 坂の上と下のマスの高さをそろえる
	for z in range(44, 51):
		for x in range(29, 34):
			if walkable(x, z) and z < 47:
				level[z * W + x] = 0.75
	_furnish()


func _cell(x: int, z: int, y: float, k: int = FLOOR) -> void:
	kind[z * W + x] = k
	level[z * W + x] = y


func _strip(x0: int, z0: int, x1: int, z1: int, y: float) -> void:
	for z in range(z0, z1 + 1):
		for x in range(x0, x1 + 1):
			if at(x, z) == VOID:
				_cell(x, z, y)


func _blob(c: Vector2, r: Vector2, y: float) -> void:
	for z in range(int(c.y - r.y) - 1, int(c.y + r.y) + 2):
		for x in range(int(c.x - r.x) - 1, int(c.x + r.x) + 2):
			var d := Vector2((x - c.x) / r.x, (z - c.y) / r.y)
			var a := d.angle()
			if d.length() <= 1.0 + 0.07 * sin(a * 3.0 + c.x) + 0.05 * sin(a * 5.0 + c.y) and at(x, z) == VOID:
				_cell(x, z, y)


## 石畳なら 0、草と土なら 1
func turf(_x: int, z: int) -> float:
	return 0.0 if z <= 26 else 1.0


func _floor_height(px: float, pz: float) -> float:
	if Vector2(px, pz).distance_to(TOWER) <= TOWER_R:
		return TOP
	return super(px, pz)


## 鉄の柱に吊るしたランタン
func _path_lamp(x: float, z: float, a: float, i: float = 2.3, r: float = 7.5) -> void:
	_put("hook", x, z, a)
	_solid(x, z, 0.14, 0.14, 0.3)
	var tip := Vector2(sin(a), cos(a)) * 0.42
	lamps.append({"x": x + tip.x, "y": ground(Vector2(x, z)) + 1.62, "z": z + tip.y, "col": LANTERN_COL, "i": i, "r": r})


func _rock(x: float, z: float, s: float) -> void:
	_put("boulder", x, z, x * 7.0 + z, {"s": s})
	_solid(x, z, s * 0.8, s * 0.8, s * 0.9)


func _furnish() -> void:
	# --- 岬の先
	_put("jetty", 34.0, 61.4)
	_path_lamp(35.3, 57.4, -1.2)
	_path_lamp(29.6, 54.2, 1.2, 2.2, 7.0)
	_put("sign", 34.6, 54.0, 0.5)
	_solid(34.6, 54.0, 0.2, 0.2, 0.4)
	_rock(36.6, 55.4, 0.7)
	_rock(29.4, 58.2, 0.6)
	_rock(30.2, 59.3, 0.4)
	_put("rope", 35.6, 58.8, 0.3)
	_crates(36.0, 53.4, 1, 0.3)
	_barrel(35.6, 52.5)
	# --- 草の広場。崩れた石垣と、古い錨
	_path_lamp(32.6, 45.2, -2.2)
	_path_lamp(24.2, 42.6, 0.9, 2.2, 7.5)
	_path_lamp(28.4, 38.1, 0.5, 2.3, 8.0)
	_put("ruin", 31.2, 39.0, 0.75, {"len": 3.0, "h": 1.1})
	_solid(30.7, 38.6, 0.7, 0.5, 0.9)
	_solid(31.8, 39.7, 0.6, 0.6, 0.9)
	_put("anchor", 24.9, 44.6, 0.95)
	_solid(24.8, 45.2, 0.5, 0.5, 0.6)
	_rock(32.8, 42.2, 0.6)
	_rock(26.2, 38.6, 0.5)
	_rock(26.4, 45.8, 0.4)
	_crates(25.0, 39.6, 1, 0.2)
	_put("cart", 30.8, 44.2, -0.8)
	_solid(30.8, 44.2, 0.6, 0.6, 0.6)
	# --- 橋
	_path_lamp(22.6, 38.7, 0.2, 2.1, 7.0)
	_path_lamp(17.6, 41.4, PI, 2.1, 7.0)
	# --- 灯台守の小屋
	_put("cottage", 9.0, 34.8, 0.0)
	_solid(9.0, 34.8, 1.95, 1.35, 2.3)
	lamps.append({"x": 9.5, "y": 1.95, "z": 36.7, "col": Color(1.0, 0.60, 0.26), "i": 2.2, "r": 6.5, "hidden": true})
	lamps.append({"x": 11.5, "y": 1.95, "z": 34.8, "col": Color(1.0, 0.60, 0.26), "i": 1.6, "r": 5.0, "hidden": true})
	_path_lamp(14.9, 34.6, -0.6, 2.2, 7.5)
	_path_lamp(8.0, 40.4, 1.6, 2.1, 7.0)
	_barrel(11.4, 36.5)
	_barrel(7.0, 37.0)
	_put("woodpile", 7.8, 38.4, PI / 2)
	_solid(7.8, 38.4, 0.45, 0.8, 0.8)
	_put("net", 15.9, 37.0, 0.0, {"frame": true})
	_solid(15.9, 37.1, 1.0, 0.15, 1.2)
	_put("rope", 13.8, 41.8, 0.0)
	_rock(10.2, 42.0, 0.5)
	_rock(16.4, 34.8, 0.4)
	_crates(12.2, 42.0, 1, -0.1)
	# --- 灯台の足もと。霧の鐘と、灯りの油の樽
	_put("gate", 14.0, 17.9)
	_path_lamp(9.0, 19.4, 0.9, 2.5, 8.5)
	_path_lamp(19.4, 19.4, -0.7, 2.5, 8.5)
	_path_lamp(20.6, 25.4, -2.2, 2.2, 7.5)
	_put("bell", 18.6, 22.4, -0.4)
	_solid(18.6, 22.4, 0.75, 0.4, 1.0)
	for q in [[7.2, 19.2], [7.2, 20.1], [8.0, 19.0], [21.0, 20.0]]:
		_barrel(q[0], q[1])
	_barrel(7.3, 21.2, true, 0.2)
	_crates(21, 19, 2, 0.05)
	_crates(7, 25.6, 1, 0.1)
	_crates(7, 24.6, 2, -0.06)
	_crates(8, 26, 1, 0.2)
	_put("cog", 9.6, 25.2, 0.4)
	_solid(9.6, 25.2, 0.5, 0.5, 0.25)
	_put("rope", 17.8, 25.6, 0.0)
	# --- 階段のわき
	for d in [-1, 1]:
		_solid(14 + d * 1.75, 16.2, 0.2, 2.3, 0.5)
	# --- 灯室。大きなレンズと、割れた窓
	_put("lens", LENS.x, LENS.y)
	_solid(LENS.x, LENS.y, 1.15, 1.15, 0.7)
	lamps.append({"x": LENS.x, "y": LENS_Y, "z": LENS.y + 0.9, "col": Color(1.0, 0.86, 0.60), "i": 4.6, "r": 12.0, "hidden": true, "glow": 8.0})
	_barrel(10.2, 7.4)
	_barrel(10.0, 8.3)
	_crates(17.9, 7.0, 1, 0.3)
	_put("cog", 17.8, 11.0, -0.5)
	_solid(17.8, 11.0, 0.5, 0.5, 0.25)
	_put("tools", 10.4, 11.4, 0.7)
