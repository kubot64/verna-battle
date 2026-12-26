extends RefCounted
## 港の地下倉庫の間取り。床・水路・壁の高さ・置き物・ランタンの場所を決める。
## 形を変えたら tools/bake_warehouse.gd を実行して、立体と灯りを作り直す（assets/warehouse/ に入る）。
##
## 1マスは 1x1 で、中心が整数の座標。画面では -z が右上、-x が左上。
## 船着き場（下）→ 水路をまたぐ橋 → 荷置き場 → 見張り部屋 → 黒帆のねぐら（上）と、上へ進む一本道。

const W := 42
const H := 64
const VOID := 0
const FLOOR := 1
const WATER := 2
const BRIDGE := 3
## 奥の壁の高さ、手前の（向こうに床がある）低い壁の高さ、水面の高さ
const WALL := 3.0
const LOW := 0.5
const WATER_Y := -0.42
## 灯りの影と通れるかを調べる細かさ（1マスをいくつに分けるか）
const SUB := 4

const START := Vector2(33.0, 56.0)
const GATE := Vector2(12.0, 15.6)
## 敵の群れの居場所。ダンジョンの階の順（最後がボス）。そばを歩き回る範囲も
const HOMES: Array[Vector2] = [Vector2(29.4, 52.0), Vector2(30.6, 36.6), Vector2(12.2, 34.4), Vector2(12.2, 20.4), Vector2(12.0, 6.4)]
const ROAM: Array[float] = [1.2, 1.7, 1.9, 1.4, 0.0]
const LANTERN_COL := Color(1.0, 0.53, 0.22)

var kind := PackedByteArray()
var wall := PackedFloat32Array()
## 歩けないマスより細かい、置き物の足もと: [x, z, 半径x, 半径z, 高さ, 歩けないか]
var solids: Array = []
## 置き物: {"kind", "x", "z", "a"（向き）, ...}
var props: Array = []
## 灯り: {"x","y","z","col","i"（強さ）,"r"（届く距離）}
var lamps: Array = []


func _init() -> void:
	kind.resize(W * H)
	wall.resize(W * H)
	# 船着き場
	_rect(26, 50, 34, 59, FLOOR)
	_rect(35, 42, 37, 59, WATER)
	_rect(29, 46, 31, 49, FLOOR)
	# 水路をまたぐ部屋
	_rect(24, 42, 34, 45, FLOOR)
	_rect(24, 35, 37, 38, FLOOR)
	_rect(16, 39, 37, 41, WATER)
	_rect(27, 39, 29, 41, BRIDGE)
	_rect(20, 35, 23, 37, FLOOR)
	# 荷置き場
	_rect(8, 31, 19, 38, FLOOR)
	_rect(8, 39, 15, 42, FLOOR)
	_rect(11, 27, 13, 30, FLOOR)
	# 見張り部屋と門
	_rect(7, 17, 18, 26, FLOOR)
	_rect(11, 14, 13, 16, FLOOR)
	# 黒帆のねぐら
	_rect(5, 3, 19, 13, FLOOR)
	_walls()
	_furnish()


func _rect(x0: int, z0: int, x1: int, z1: int, k: int) -> void:
	for z in range(z0, z1 + 1):
		for x in range(x0, x1 + 1):
			kind[z * W + x] = k


func at(x: int, z: int) -> int:
	return kind[z * W + x] if x >= 0 and z >= 0 and x < W and z < H else VOID


func wall_at(x: int, z: int) -> float:
	return wall[z * W + x] if x >= 0 and z >= 0 and x < W and z < H else 0.0


func walkable(x: int, z: int) -> bool:
	var k := at(x, z)
	return k == FLOOR or k == BRIDGE


func _walls() -> void:
	for z in H:
		for x in W:
			if at(x, z) != VOID:
				continue
			var near := false
			for a in range(-1, 2):
				for b in range(-1, 2):
					near = near or at(x + a, z + b) != VOID
			if not near:
				continue
			# すぐ向こうに床があると、高い壁が床を隠す。そこは低くする
			var low := false
			for o in [[-1, 0], [0, -1], [-1, -1], [-2, -2], [-2, -1], [-1, -2]]:
				low = low or at(x + o[0], z + o[1]) != VOID
			wall[z * W + x] = LOW if low else WALL


func _put(k: String, x: float, z: float, a: float = 0.0, o: Dictionary = {}) -> void:
	var p := {"kind": k, "x": x, "z": z, "a": a}
	p.merge(o)
	props.append(p)


func _solid(x: float, z: float, rx: float, rz: float, h: float, blocks: bool = true) -> void:
	solids.append([x, z, rx, rz, h, blocks])


## 木箱を n 段。a は少しずらした向き
func _crates(x: float, z: float, n: int, a: float = 0.0, mark: bool = false) -> void:
	_put("crates", x, z, a, {"n": n, "mark": mark})
	_solid(x, z, 0.46, 0.46, 0.86 * n)


func _barrel(x: float, z: float, lying: bool = false, a: float = 0.0) -> void:
	_put("barrel", x, z, a, {"lying": lying})
	_solid(x, z, 0.38, 0.38, 0.75 if lying else 0.95)


## 壁に掛けたランタン。north は北の壁（奥の右側）、でなければ西の壁（奥の左側）
func _wall_lamp(x: float, z: float, north: bool, i: float = 2.4, r: float = 8.0) -> void:
	_put("bracket", x, z, 0.0 if north else PI / 2, {"north": north})
	var p := Vector3(x, 1.95, z + 0.5) if north else Vector3(x + 0.5, 1.95, z)
	lamps.append({"x": p.x, "y": p.y, "z": p.z, "col": LANTERN_COL, "i": i, "r": r, "wall": true})


## 柱に吊るしたランタン
func _post_lamp(x: float, z: float, a: float, i: float = 2.2, r: float = 7.5) -> void:
	_put("post", x, z, a)
	_solid(x, z, 0.16, 0.16, 0.6)
	var tip := Vector2(sin(a), cos(a)) * 0.5
	lamps.append({"x": x + tip.x, "y": 1.75, "z": z + tip.y, "col": LANTERN_COL, "i": i, "r": r})


func _furnish() -> void:
	# --- 船着き場。小舟で着いたところから始まる
	_put("boat", 36.1, 55.6, 0.0, {"sail": false})
	_put("bollard", 34.3, 57.2)
	_solid(34.3, 57.2, 0.2, 0.2, 0.5)
	_put("bollard", 34.3, 53.6)
	_solid(34.3, 53.6, 0.2, 0.2, 0.5)
	_put("rope", 33.2, 58.6, 0.4)
	_wall_lamp(27.6, 49.5, true)
	_wall_lamp(33.3, 49.5, true, 2.6, 8.5)
	_wall_lamp(25.5, 54.6, false)
	_put("net", 25.5, 57.2, PI / 2)
	_crates(26, 50, 2)
	_crates(27, 50, 1, 0.12)
	_crates(26, 51, 1, -0.1)
	_barrel(26, 58.9)
	_barrel(27, 59)
	_barrel(26, 58)
	_crates(33, 50, 1, 0.08)
	_crates(34, 50.0, 2, -0.05)
	_put("sacks", 29.4, 59.0, 0.2)
	_solid(29.4, 59.0, 0.7, 0.4, 0.5)
	_put("hoist", 34.0, 51.8, PI / 2)
	_solid(34.0, 51.8, 0.3, 0.3, 2.6)
	_put("planks", 30.6, 57.6, 0.5)
	_put("coil", 28.0, 55.2)
	_put("cart", 31.6, 58.7, 1.2)
	_solid(31.6, 58.7, 0.8, 0.42, 0.7)
	_crates(26, 53, 1, 0.16)
	# --- 通路
	_wall_lamp(28.5, 47.6, false, 1.9, 6.5)
	# --- 水路をまたぐ部屋
	_wall_lamp(23.5, 43.6, false)
	_crates(24, 45, 1, 0.1)
	_crates(24, 42, 2, 0.04)
	_barrel(25, 45)
	_barrel(34, 45, true, 0.3)
	_put("sacks", 33.6, 42.6, 1.3)
	_solid(33.6, 42.6, 0.45, 0.6, 0.5)
	_post_lamp(30.6, 42.1, PI)
	_post_lamp(26.2, 38.2, 0.6, 2.0, 7.0)
	_wall_lamp(27.2, 34.5, true)
	_wall_lamp(33.4, 34.5, true, 2.5, 8.0)
	_crates(35, 35, 2, 0.05)
	_crates(36, 35, 3, -0.04)
	_crates(37, 35, 2, 0.02)
	_crates(37, 36, 1, 0.14)
	_barrel(36, 36.1)
	_put("rope", 35.2, 37.6, 0)
	_put("net", 30.2, 34.5, 0.0)
	_put("planks", 32.8, 37.2, -0.3)
	_wall_lamp(21.4, 34.5, true, 1.9, 6.5)
	_barrel(24.2, 35.0)
	_barrel(25.1, 34.9)
	_crates(34, 38, 1, -0.08)
	_put("bollard", 31.8, 38.35)
	_solid(31.8, 38.35, 0.2, 0.2, 0.5)
	# --- 荷置き場。棚と、積み荷の島
	_put("shelf", 16.6, 31.0, 0.0)
	_solid(16.6, 31.0, 1.45, 0.4, 2.2)
	_wall_lamp(9.6, 30.5, true)
	_wall_lamp(14.6, 30.5, true, 2.5, 8.5)
	_wall_lamp(7.5, 36.4, false, 2.5, 8.5)
	_crates(19, 31, 2, 0.0)
	_crates(8, 31, 2, 0.06)
	_crates(8, 32, 1, -0.12)
	_crates(8, 38.6, 3, 0.03, true)
	_crates(8, 39.6, 2, -0.05)
	_crates(8, 40.6, 2, 0.08)
	_crates(9, 39.8, 1, 0.2, true)
	_barrel(8.1, 41.8)
	_barrel(9.0, 42.0)
	_crates(14.6, 36.6, 1, 0.06, true)
	_crates(15.6, 36.6, 1, -0.05)
	_crates(15.6, 37.6, 1, 0.1)
	_barrel(14.6, 37.6)
	_put("boat", 17.6, 40.4, PI / 2, {"sail": true})
	_post_lamp(15.1, 40.9, 1.2, 2.2, 7.5)
	_put("bollard", 16.1, 38.4)
	_solid(16.1, 38.4, 0.2, 0.2, 0.5)
	_put("rope", 12.6, 41.4, 0)
	_put("sacks", 10.6, 42.0, 0.1)
	_solid(10.6, 42.0, 0.7, 0.4, 0.5)
	_put("coil", 10.4, 36.2)
	_put("cart", 18.4, 34.0, 0.25)
	_solid(18.4, 34.0, 0.42, 0.8, 0.7)
	_barrel(18.7, 32.3)
	_barrel(8.0, 34.9)
	_crates(8, 35.8, 1, 0.05)
	_put("planks", 14.0, 41.6, 0.1)
	_put("flag", 7.5, 33.6, PI / 2)
	_wall_lamp(10.5, 28.8, false, 1.8, 6.0)
	# --- 見張り部屋。門の両わきに黒帆の旗
	_put("flag", 9.2, 16.5, 0.0)
	_put("flag", 14.9, 16.5, 0.0)
	_put("gate", 12.0, 15.6, 0.0)
	_wall_lamp(7.6, 16.5, true, 2.0, 7.0)
	_wall_lamp(16.7, 16.5, true, 2.3, 8.0)
	_wall_lamp(6.5, 22.6, false, 2.5, 8.5)
	# 門の格子が見えるように、手前をほのかに照らす
	lamps.append({"x": 12.4, "y": 2.0, "z": 18.4, "col": Color(1.0, 0.62, 0.34), "i": 1.3, "r": 5.5, "hidden": true})
	_crates(7, 17, 1, 0.1, true)
	_crates(7, 25.0, 2, 0.05)
	_crates(7, 26, 1, -0.1, true)
	_barrel(8, 26)
	_crates(18, 17, 3, 0.02)
	_crates(18, 18, 2, -0.06, true)
	_barrel(17, 17.2)
	_put("table", 16.4, 21.0, 0.3)
	_solid(16.4, 21.0, 0.62, 0.62, 0.7)
	lamps.append({"x": 16.4, "y": 1.05, "z": 21.0, "col": LANTERN_COL, "i": 1.5, "r": 5.0, "table": true})
	_barrel(17.6, 25.8, true, 1.2)
	_barrel(18.2, 24.8)
	_crates(18, 23.4, 1, 0.1)
	_barrel(9.0, 26.1)
	_put("rope", 9.4, 24.4)
	_put("planks", 15.0, 24.4, 0.9)
	_put("sacks", 16.0, 26.0, 0.0)
	_solid(16.0, 26.0, 0.7, 0.4, 0.5)
	_put("anchor", 6.5, 20.0, PI / 2)
	_solid(7.0, 20.0, 0.3, 0.5, 1.2)
	# --- 黒帆のねぐら。奥に大きな黒い帆
	_put("sail", 12.0, 2.5, 0.0)
	_wall_lamp(6.8, 2.5, true, 2.4, 8.5)
	_wall_lamp(17.4, 2.5, true, 2.4, 8.5)
	_wall_lamp(4.5, 7.0, false, 2.2, 8.0)
	_post_lamp(8.4, 11.2, 0.8, 2.0, 7.5)
	_post_lamp(16.0, 10.6, -0.8, 2.0, 7.5)
	_crates(5, 3, 3, 0.03, true)
	_crates(6, 3, 2, -0.05)
	_crates(5, 4, 2, 0.07, true)
	_crates(5, 11, 1, 0.1)
	_crates(5, 12, 2, 0.0, true)
	_crates(5, 13, 2, 0.05)
	_crates(6, 13, 1, -0.12)
	_crates(18, 3, 1, 0.05, true)
	_crates(19, 3, 2, 0.02)
	_crates(19, 4, 1, 0.12)
	_barrel(19, 5)
	_barrel(19, 13)
	_barrel(18, 13)
	_barrel(18.9, 11.9, true, 0.5)
	_put("chest", 16.6, 4.0, -0.25)
	_solid(16.6, 4.0, 0.5, 0.4, 0.6)
	_put("chest", 7.6, 4.0, 0.3)
	_solid(7.6, 4.0, 0.5, 0.4, 0.6)
	_put("rope", 17.4, 8.2, 0)
	_barrel(5.1, 9.4)
	_barrel(5.0, 10.2)
	_crates(5, 8.4, 1, 0.1, true)
	_crates(19, 7.6, 2, -0.04, true)
	_crates(19, 8.6, 1, 0.1)
	_put("sacks", 18.6, 10.0, 1.4)
	_solid(18.6, 10.0, 0.45, 0.6, 0.5)
	lamps.append({"x": 12.0, "y": 2.4, "z": 4.6, "col": Color(1.0, 0.62, 0.34), "i": 1.1, "r": 6.5, "hidden": true})
	_put("coil", 6.6, 9.4)


## 灯りの影のもとになる高さ（1マスを SUB x SUB に分けた点ごと）
func height_grid() -> PackedFloat32Array:
	var g := PackedFloat32Array()
	g.resize(W * SUB * H * SUB)
	for z in H * SUB:
		for x in W * SUB:
			var px := (x + 0.5) / SUB - 0.5
			var pz := (z + 0.5) / SUB - 0.5
			g[z * W * SUB + x] = wall_at(roundi(px), roundi(pz))
	for s in solids:
		_stamp(g, s[0], s[1], s[2], s[3], s[4])
	return g


func _stamp(g: PackedFloat32Array, x: float, z: float, rx: float, rz: float, v: float) -> void:
	for iz in range(int((z - rz + 0.5) * SUB), int(ceil((z + rz + 0.5) * SUB))):
		for ix in range(int((x - rx + 0.5) * SUB), int(ceil((x + rx + 0.5) * SUB))):
			if ix >= 0 and iz >= 0 and ix < W * SUB and iz < H * SUB:
				var i := iz * W * SUB + ix
				g[i] = maxf(g[i], v)


## 歩ける所。1マスを 2x2 に分けた道の網。pad は体の太さ
func nav(pad: float = 0.27) -> AStarGrid2D:
	var a := AStarGrid2D.new()
	a.region = Rect2i(0, 0, W * 2, H * 2)
	a.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	a.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	a.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	a.update()
	for z in H * 2:
		for x in W * 2:
			var p := nav_pos(Vector2i(x, z))
			var ok := true
			for o in [Vector2(-pad, -pad), Vector2(pad, -pad), Vector2(-pad, pad), Vector2(pad, pad)]:
				ok = ok and walkable(roundi(p.x + o.x), roundi(p.y + o.y))
			if ok:
				for s in solids:
					if s[5] and absf(p.x - s[0]) < s[2] + pad and absf(p.y - s[1]) < s[3] + pad:
						ok = false
						break
			if not ok:
				a.set_point_solid(Vector2i(x, z))
	return a


static func nav_pos(c: Vector2i) -> Vector2:
	return Vector2((c.x + 0.5) * 0.5 - 0.5, (c.y + 0.5) * 0.5 - 0.5)


static func nav_cell(p: Vector2) -> Vector2i:
	return Vector2i(clampi(floori((p.x + 0.5) * 2.0), 0, W * 2 - 1), clampi(floori((p.y + 0.5) * 2.0), 0, H * 2 - 1))
