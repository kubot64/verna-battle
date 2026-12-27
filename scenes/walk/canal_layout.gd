extends "res://scenes/walk/walk_layout.gd"
## 沈んだ運河通りの間取り。
## 緑の水に沈んだ商店街を、屋上から屋上へ、小舟の橋や板の橋で渡っていく。
## 荷揚げ場（下）→ 小舟をつないだ橋 → 赤い屋上 → 石段 → 茶色の屋上 → 板の橋 → 広い屋上 → 水門 → 大市場の前の石の広場（上）。
## 広場の奥に、門の大きく開いた大市場がそびえ、大顎の主が水から上がってくる。

## 水の底（沈んだ通りの石畳）
const BED := -4.3
## 大市場の前の広場の中心と半径
const PLAZA := Vector2(15.0, 17.0)
const PLAZA_R := 5.7
const OUT := Vector2(0.70711, 0.70711)
## 大市場の正面の、門のまんなか
const HALL := PLAZA - OUT * 9.6
## 水から高く立つ建物: x0, z0, x1, z1, 高さ, 色の番号
const HOUSES := [
	[24.0, 55.0, 32.4, 66.0, 12.6, 0], [23.0, 46.4, 31.0, 54.4, 9.2, 1], [15.0, 50.0, 22.4, 63.0, 15.0, 2],
	[38.0, 16.0, 47.0, 24.4, 11.6, 3], [28.6, 15.6, 37.2, 23.4, 7.4, 1], [48.0, 15.0, 56.0, 26.0, 8.6, 0],
]
## 屋根だけが水の上に出ている建物: x, z, 幅, 奥行き, 棟の高さ
const ROOFS := [
	[50.6, 60.0, 5.6, 7.0, 0.9], [51.0, 50.0, 6.0, 7.4, 1.5], [50.0, 39.6, 5.0, 6.4, 0.7], [49.6, 31.0, 6.0, 5.6, 1.3],
	[25.0, 40.6, 7.0, 4.2, 0.6], [14.4, 41.0, 6.6, 6.0, 1.4], [8.6, 31.4, 5.4, 8.0, 1.0], [31.4, 69.6, 7.0, 4.6, 0.8],
]


func _init() -> void:
	_setup(54, 70)
	water_y = -0.95
	height_scale = 8.0
	tall_map = true
	boss_near = 4.7
	start = Vector2(41.6, 62.0)
	gate = Vector2(18.0, 25.4)
	homes = [Vector2(40.0, 57.4), Vector2(39.2, 46.2), Vector2(38.0, 31.4), Vector2(23.0, 31.2), PLAZA - OUT * 4.3]
	roam = [1.2, 1.6, 1.6, 1.8, 0.0]
	look = {
		"ambient": Vector3(0.175, 0.275, 0.265), "back": Color(0.03, 0.075, 0.065),
		"fog": Vector3(0.085, 0.175, 0.150), "fog_power": 0.38, "sea": false, "pond": true, "song": "canal",
		"lurker": [
			[Vector2(33.6, 67.0), Vector2(33.8, 55.0), Vector2(36.6, 52.6), Vector2(45.6, 52.8), Vector2(47.0, 58.0), Vector2(47.0, 66.5)],
			[Vector2(46.4, 39.0), Vector2(46.6, 50.0), Vector2(44.0, 52.8), Vector2(35.0, 52.6), Vector2(32.6, 49.0), Vector2(32.6, 39.6)],
			[Vector2(31.6, 38.0), Vector2(31.7, 27.0), Vector2(29.0, 25.2), Vector2(22.6, 24.8), Vector2(22.4, 20.0)],
		],
	}
	for i in kind.size():
		kind[i] = WATER
	# 荷揚げ場
	_deck(36, 55, 45, 64, 0.0, [[36, 55], [45, 55], [36, 64], [45, 64]])
	# 小舟の橋
	_span(39, 51, 41, 54, 0.0)
	# 赤い屋上
	_deck(34, 42, 44, 50, 0.0, [[34, 50], [44, 42]])
	# 石段
	_deck(38, 37, 40, 41, 0.0)
	# 茶色の屋上
	_deck(34, 27, 42, 36, 0.75, [[42, 27]])
	# 板の橋
	_span(30, 30, 33, 32, 0.75)
	# 広い屋上
	_deck(17, 28, 29, 35, 0.75, [[17, 35], [29, 35], [29, 28]])
	# 水門と、広場へ下りる石段
	_deck(17, 22, 19, 27, 0.75)
	for z in range(10, 23):
		for x in range(8, 22):
			if z <= 22 and Vector2(x, z).distance_to(PLAZA) <= PLAZA_R and level_at(x, z) == 0.0:
				_floor_cell(x, z, 0.0)
	ramps = [
		{"rect": Rect2(37.5, 36.5, 3, 4.1), "axis": "z", "from": 0.75, "to": 0.0},
		{"rect": Rect2(16.5, 21.5, 3, 3.0), "axis": "z", "from": 0.0, "to": 0.75},
	]
	for x in range(38, 41):
		level[37 * W + x] = 0.75
	for x in range(17, 20):
		level[22 * W + x] = 0.0
	_furnish()


func _floor_cell(x: int, z: int, y: float, k: int = FLOOR) -> void:
	kind[z * W + x] = k
	level[z * W + x] = y


func _deck(x0: int, z0: int, x1: int, z1: int, y: float, cut: Array = []) -> void:
	for z in range(z0, z1 + 1):
		for x in range(x0, x1 + 1):
			if not cut.has([x, z]):
				_floor_cell(x, z, y)


func _span(x0: int, z0: int, x1: int, z1: int, y: float) -> void:
	for z in range(z0, z1 + 1):
		for x in range(x0, x1 + 1):
			_floor_cell(x, z, y, BRIDGE)


func _floor_height(px: float, pz: float) -> float:
	return ground(Vector2(px, pz)) if walkable(roundi(px), roundi(pz)) else BED


## 広場に近づくほど引いて、大市場の正面を画面に入れる
func view(p: Vector2) -> Variant:
	var t := 1.0 - smoothstep(4.5, 13.0, p.distance_to(PLAZA))
	return Vector2(1.25, 0.34).lerp(Vector2(1.56, 0.20), t)


## 豆電球のように小さな灯りを並べた綱
func _string(a: Vector2, b: Vector2) -> void:
	_put("string", a.x, a.y, 0.0, {"bx": b.x, "bz": b.y})
	for p in [a, b]:
		_solid(p.x, p.y, 0.1, 0.1, 0.3)


func _furnish() -> void:
	for h in HOUSES:
		solids.append([(h[0] + h[2]) / 2.0, (h[1] + h[3]) / 2.0, (h[2] - h[0]) / 2.0, (h[3] - h[1]) / 2.0, h[4], false])
	for q in ROOFS:
		solids.append([q[0], q[1], q[2] / 2.0, q[3] / 2.0, 0.0, false])
	# --- 荷揚げ場。小舟で着いたところ
	_put("dinghy", 43.4, 65.9, 1.45)
	_put("pole", 41.6, 65.2)
	_put("pole", 45.8, 63.0)
	_path_lamp(44.2, 60.4, -1.9)
	_path_lamp(37.0, 58.4, 1.3)
	_crates(36.9, 63.2, 1, 0.2)
	_crates(37.0, 62.2, 2, -0.05)
	_barrel(38.0, 63.6)
	_put("rope", 43.4, 63.2, 0.0)
	_put("stall", 43.6, 57.0, -PI / 2 + PI, {"c": 0})
	_solid(43.6, 57.0, 0.7, 1.0, 1.6)
	_put("post_sign", 37.6, 55.4, 0.5, {"i": 0})
	_solid(37.6, 55.4, 0.14, 0.14, 0.3)
	# --- 小舟の橋
	_put("pole", 38.0, 53.0)
	_put("pole", 42.2, 51.8)
	# --- 赤い屋上。煙突と天窓、干した布
	_path_lamp(42.9, 49.2, -2.4)
	_path_lamp(35.0, 46.6, 1.2)
	_path_lamp(41.8, 42.6, -0.6)
	_put("chimney", 35.2, 43.2)
	_solid(35.2, 43.2, 0.5, 0.5, 1.6)
	_put("skylight", 42.6, 45.6, 0.0)
	_solid(42.6, 45.6, 0.65, 0.95, 0.5)
	_put("washing", 36.0, 49.2, 0.0)
	_solid(36.0, 49.2, 1.2, 0.12, 0.4)
	_barrel(43.6, 47.6)
	_crates(34.8, 48.4, 1, 0.1)
	# --- 茶色の屋上。植木と屋台
	_path_lamp(41.2, 35.2, -2.3)
	_path_lamp(35.0, 34.9, 0.8)
	_path_lamp(41.0, 28.0, -0.7)
	_put("stall", 36.0, 27.9, 0.0, {"c": 1})
	_solid(36.0, 27.9, 1.0, 0.7, 1.6)
	_put("skylight", 41.2, 31.6, 0.0)
	_solid(41.2, 31.6, 0.65, 0.95, 0.5)
	_put("pots", 34.6, 29.4, 0.0)
	_solid(34.6, 29.0, 0.35, 0.8, 0.6)
	_crates(41.6, 33.4, 1, 0.2)
	# --- 板の橋
	_put("pole", 31.4, 33.2)
	_put("pole", 32.6, 28.8)
	# --- 広い屋上。盗賊の荷と、大きな煙突
	_path_lamp(28.2, 33.6, -2.2)
	_path_lamp(27.2, 28.5, -0.5)
	_path_lamp(20.8, 28.6, 0.5)
	_path_lamp(18.6, 34.0, 1.8)
	_put("chimney", 25.0, 28.4)
	_solid(25.0, 28.4, 0.5, 0.5, 1.6)
	_put("chimney", 26.2, 28.4)
	_solid(26.2, 28.4, 0.5, 0.5, 1.6)
	_put("skylight", 21.0, 33.9, PI / 2)
	_solid(21.0, 33.9, 0.95, 0.65, 0.5)
	_crates(27.0, 34.7, 2, 0.05)
	_crates(26.0, 34.8, 1, -0.1)
	_barrel(25.0, 34.8)
	_put("chest", 24.0, 34.7, PI)
	_solid(24.0, 34.7, 0.45, 0.3, 0.5)
	_put("pots", 17.6, 31.4, 0.0)
	_solid(17.6, 31.0, 0.35, 0.8, 0.6)
	# --- 水門
	_put("gate", gate.x, gate.y)
	for d in [-1, 1]:
		_put("sluice", gate.x + d * 2.6, gate.y + 0.75, 0.0, {"d": d})
	# --- 大市場の前の広場。まんなかに枯れた噴水の跡、わきに倒れた柱
	var side := Vector2(OUT.y, -OUT.x)
	for d in [-1, 1]:
		var q: Vector2 = PLAZA + side * d * 4.6 + OUT * 0.6
		_put("brazier", q.x, q.y)
		_solid(q.x, q.y, 0.35, 0.35, 0.6)
		lamps.append({"x": q.x, "y": 1.45, "z": q.y, "col": Color(1.0, 0.56, 0.22), "i": 3.6, "r": 10.0, "glow": 4.2})
	_put("column", 19.0, 18.4, 0.5)
	_solid(19.0, 18.4, 0.4, 1.0, 0.5)
	_put("column", 11.6, 20.2, 1.9)
	_solid(11.6, 20.2, 0.9, 0.5, 0.5)
	# 門の奥と、丸い時計のうしろの、緑の灯り
	var h := HALL - OUT * 1.0
	# 正面の壁の足もと（水ぎわの線と、灯りの影のもと）
	for k in range(-22, 23):
		if absf(k * 0.5) > 4.7:
			var q: Vector2 = HALL + side * k * 0.5
			_solid(q.x, q.y, 0.3, 0.3, 14.0, false)
	for d in [-1, 1]:
		var q: Vector2 = HALL + OUT * 5.0 + side * d * 7.5
		lamps.append({"x": q.x, "y": 2.0, "z": q.y, "col": Color(0.78, 1.0, 0.72), "i": 7.0, "r": 20.0, "hidden": true, "dry": true})
	lamps.append({"x": h.x + 2.4, "y": 1.2, "z": h.y + 2.4, "col": Color(0.35, 1.0, 0.62), "i": 2.6, "r": 11.0, "hidden": true, "dry": true})
	# --- 綱に吊るした小さな灯り（歩ける所の縁）
	_string(Vector2(36.6, 56.4), Vector2(36.6, 60.6))
	_string(Vector2(45.3, 56.6), Vector2(45.3, 62.0))
	_string(Vector2(44.2, 43.6), Vector2(44.2, 49.4))
	_string(Vector2(34.2, 28.0), Vector2(34.2, 28.0 + 1.4))
	_string(Vector2(42.3, 28.6), Vector2(42.3, 35.6))
	_string(Vector2(19.2, 35.2), Vector2(24.2, 35.2))
	# --- 水に沈んだ街灯。いくつかは、まだ緑にともる
	for q in [[33.8, 62.0], [47.2, 61.0], [44.6, 52.8], [35.4, 52.8], [46.6, 45.0], [32.4, 44.4], [36.0, 39.4], [43.4, 38.6], [31.6, 35.6], [44.8, 31.4], [31.6, 26.6], [26.0, 25.8], [23.0, 38.6], [14.6, 31.0], [22.4, 21.4], [21.6, 14.0]]:
		_put("drowned_lamp", q[0], q[1])
		lamps.append({"x": q[0], "y": -1.95, "z": q[1], "col": Color(0.36, 1.0, 0.66), "i": 3.4, "r": 7.0, "hidden": true, "dry": true, "glow": 2.6, "green": true})
	# 窓あかり
	for q in [[33.4, 60.4, 1.6], [33.4, 57.0, 1.6], [32.0, 50.0, 1.4], [42.5, 25.4, 2.4], [39.6, 25.4, 2.2], [33.0, 24.4, 1.6]]:
		lamps.append({"x": q[0], "y": 1.6, "z": q[1], "col": Color(1.0, 0.62, 0.28), "i": q[2], "r": 6.5, "hidden": true})
