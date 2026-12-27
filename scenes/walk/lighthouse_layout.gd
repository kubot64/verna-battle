extends "res://scenes/walk/walk_layout.gd"
## 霧の灯台の間取り。
## 岬の先（下）→ 草の広場 → 灯台守の小屋 → 海をまたぐ橋 → 霧の鐘の広場 → 灯台の扉。
## 扉を入ると塔の上の張り出しに出て、嵐の灯守りが待つ。塔は本当に高く、床の高さ TOP に張り出しがある。
## 塔のある所（xz）はそのまま上の床なので、足もとは塔の内側へは入れない。遠くからの塔の見せ方は walk_scene.gd の _step_tower。

## 塔の中心と、扉の向き（画面の手前）
const TOWER := Vector2(18.0, 10.0)
const OUT := Vector2(0.70711, 0.70711)
## 塔の根もと・首・張り出しの半径と、張り出しの床の高さ
const FOOT_R := 6.4
const NECK_R := 4.1
const TOWER_R := 6.5
const TOP := 28.0
## 扉のひさしの前の面（中心からの距離）
const PORCH := 7.5
const LENS := TOWER - OUT * 5.0
const LENS_Y := TOP + 2.0

## 踏みならされた道（土の色にする）
const TRACK: Array[Vector2] = [Vector2(38.5, 53.5), Vector2(37.5, 48), Vector2(36, 43), Vector2(36.6, 37), Vector2(36, 30), Vector2(34.6, 25), Vector2(34.6, 20)]


func _init() -> void:
	_setup(46, 60)
	water_y = -1.35
	height_scale = 8.0
	start = Vector2(38.4, 52.4)
	gate = TOWER + OUT * (PORCH - 0.25)
	gate_a = PI / 4
	door = {"in": TOWER + OUT * (PORCH + 1.15), "up": TOWER + OUT * 4.0, "out": TOWER + OUT * 5.3, "down": TOWER + OUT * (PORCH + 2.6)}
	view_min = 21.0
	tower = {"at": TOWER, "r": FOOT_R, "near": 23.5, "mid": 32.0, "far": 47.0, "scale": [0.49, 0.42], "side": [-3.4, -0.5], "up": [5.2, 5.2], "tall": 38.5}
	homes = [Vector2(36.6, 46.4), Vector2(37.2, 36.6), Vector2(35.6, 25.4), Vector2(26.4, 18.8), TOWER - OUT * 1.5]
	roam = [1.2, 1.7, 1.6, 1.6, 0.0]
	look = {
		"ambient": Vector3(0.125, 0.185, 0.245), "back": Color(0.10, 0.15, 0.19),
		"fog": Vector3(0.20, 0.285, 0.335), "fog_power": 1.0, "sea": true, "song": "lighthouse",
		"beam": Vector3(LENS.x, LENS_Y, LENS.y),
	}
	_blob(Vector2(38, 50), Vector2(4.7, 4.9), 0.0)
	_strip(35, 41, 37, 46, 0.0)
	_blob(Vector2(37.5, 37), Vector2(5.3, 5.0), 0.75)
	_strip(35, 28, 37, 33, 0.75)
	_blob(Vector2(36.4, 24.5), Vector2(5.8, 5.2), 1.5)
	_strip(30, 19, 35, 21, 1.5)
	for z in range(19, 22):
		for x in range(30, 34):
			kind[z * W + x] = BRIDGE
	# 鐘の広場。塔の丸みの分だけ欠ける
	for z in range(11, 23):
		for x in range(18, 30):
			var d := Vector2(x, z).distance_to(TOWER)
			if d > FOOT_R + 0.9 and not (x > 27 and z < 12) and not (x < 20 and z > 21):
				_cell(x, z, 1.5)
	# 塔の上の張り出し
	for z in range(0, 20):
		for x in range(8, 29):
			var d := Vector2(x, z).distance_to(TOWER)
			if d <= TOWER_R - 0.8:
				_cell(x, z, TOP)
			elif d <= TOWER_R:
				level[z * W + x] = TOP
	ramps = [
		{"rect": Rect2(34.5, 41.5, 3, 4.0), "axis": "z", "from": 0.75, "to": 0.0},
		{"rect": Rect2(34.5, 28.5, 3, 4.5), "axis": "z", "from": 1.5, "to": 0.75},
	]
	# 坂の上と下のマスの高さをそろえる
	for x in range(33, 40):
		for z in range(38, 43):
			if walkable(x, z):
				level[z * W + x] = 0.75
		for z in range(26, 30):
			if walkable(x, z):
				level[z * W + x] = 1.5
	_furnish()


## 塔の上なら 1、下なら 0
func zone(p: Vector2) -> int:
	return 1 if p.distance_to(TOWER) <= TOWER_R else 0


## 見せ方: 画面に入る広さの倍率と、仲間の足もとの高さ（画面の下から）。塔に近づくほど引いて、見上げるように塔を入れる
func view(p: Vector2) -> Variant:
	if zone(p) == 1:
		return Vector2(1.36, 0.40)
	var d := p.distance_to(door["in"])
	return Vector2(1.25, 0.31).lerp(Vector2(1.62, 0.15), 1.0 - smoothstep(2.0, 11.0, d))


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
func turf(x: int, z: int) -> float:
	return 1.0 if x > 33 or z > 22 else 0.0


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
	_put("jetty", 39.0, 55.4)
	_path_lamp(40.3, 51.4, -1.2)
	_path_lamp(34.6, 48.2, 1.2, 2.2, 7.0)
	_put("sign", 39.6, 48.0, 0.5)
	_solid(39.6, 48.0, 0.2, 0.2, 0.4)
	_rock(41.6, 49.4, 0.7)
	_rock(34.4, 52.2, 0.6)
	_rock(35.2, 53.3, 0.4)
	_put("rope", 40.6, 52.8, 0.3)
	_crates(41.0, 47.4, 1, 0.3)
	_barrel(40.6, 46.5)
	# --- 草の広場。崩れた石垣と、古い錨
	_path_lamp(41.9, 39.6, -2.2)
	_path_lamp(33.6, 37.2, 0.9, 2.2, 7.5)
	_path_lamp(39.3, 33.4, -0.5, 2.3, 8.0)
	_put("ruin", 41.0, 34.4, 0.75, {"len": 3.0, "h": 1.1})
	_solid(40.5, 34.0, 0.7, 0.5, 0.9)
	_solid(41.6, 35.1, 0.6, 0.6, 0.9)
	_put("anchor", 34.4, 39.6, 0.95)
	_solid(34.3, 40.0, 0.5, 0.5, 0.6)
	_rock(42.4, 37.0, 0.6)
	_rock(33.0, 35.4, 0.5)
	_crates(34.0, 33.9, 1, 0.2)
	_put("cart", 40.4, 38.9, -0.8)
	_solid(40.4, 38.9, 0.6, 0.6, 0.6)
	# --- 灯台守の小屋
	_put("cottage", 38.7, 22.6, 0.0)
	_solid(38.7, 22.6, 1.95, 1.35, 2.3)
	lamps.append({"x": 39.2, "y": 3.45, "z": 24.5, "col": Color(1.0, 0.60, 0.26), "i": 2.2, "r": 6.5, "hidden": true})
	lamps.append({"x": 41.2, "y": 3.45, "z": 22.6, "col": Color(1.0, 0.60, 0.26), "i": 1.6, "r": 5.0, "hidden": true})
	_path_lamp(32.4, 24.6, 1.2, 2.2, 7.5)
	_path_lamp(40.6, 27.4, -1.6, 2.1, 7.0)
	_barrel(41.2, 24.6)
	_put("woodpile", 41.4, 26.0, PI / 2)
	_solid(41.4, 26.0, 0.45, 0.8, 0.8)
	_put("net", 38.9, 28.6, 0.0, {"frame": true})
	_solid(38.9, 28.7, 1.0, 0.15, 1.2)
	_put("rope", 33.2, 27.0, 0.0)
	_rock(32.0, 26.6, 0.4)
	_crates(33.4, 28.0, 1, -0.1)
	# --- 橋
	_path_lamp(35.4, 18.9, 0.2, 2.1, 7.0)
	_path_lamp(29.2, 22.2, PI, 2.1, 7.0)
	# --- 灯台の足もと。霧の鐘と、灯りの油の樽
	_path_lamp(20.4, 19.4, 0.9, 2.5, 8.5)
	_path_lamp(27.2, 12.2, -0.4, 2.5, 8.5)
	_put("bell", 28.4, 15.2, -0.2)
	_solid(28.4, 15.2, 0.75, 0.5, 1.0)
	for q in [[18.2, 18.2], [18.2, 19.1], [19.0, 20.2], [25.6, 11.1]]:
		_barrel(q[0], q[1])
	_barrel(20.2, 21.4, true, 0.2)
	_crates(26.4, 11.2, 2, 0.05)
	_crates(21.6, 22.0, 1, 0.1)
	_crates(20.7, 22.1, 2, -0.06)
	_put("cog", 24.0, 21.4, 0.4)
	_solid(24.0, 21.4, 0.5, 0.5, 0.25)
	_put("rope", 27.6, 21.8, 0.0)
	# 扉のひさし
	var side := Vector2(OUT.y, -OUT.x)
	for d in [-1, 1]:
		var q: Vector2 = TOWER + OUT * (PORCH - 0.4) + side * d * 1.75
		_solid(q.x, q.y, 0.5, 0.5, 3.5)
		lamps.append({"x": q.x + 0.75, "y": 3.9, "z": q.y + 0.75, "col": LANTERN_COL, "i": 2.6, "r": 9.0, "wall": true, "foot": true})
	var g := TOWER + OUT * (PORCH - 0.5)
	_solid(g.x, g.y, 0.5, 0.5, 3.5)
	# --- 塔の上。灯室の大きなレンズ
	_solid(LENS.x, LENS.y, 1.9, 1.9, 0.6)
	lamps.append({"x": LENS.x + 1.5, "y": LENS_Y + 0.4, "z": LENS.y + 1.5, "col": Color(1.0, 0.86, 0.60), "i": 6.5, "r": 14.0, "hidden": true, "glow": 11.0, "tower": true, "at": Vector3(LENS.x, LENS_Y + 0.2, LENS.y)})
	for d in [-1, 1]:
		var q: Vector2 = TOWER + side * d * 5.3 + OUT * 0.8
		lamps.append({"x": q.x, "y": TOP + 1.5, "z": q.y, "col": LANTERN_COL, "i": 2.0, "r": 7.0, "tower": true})
		_solid(q.x, q.y, 0.16, 0.16, 0.3)
