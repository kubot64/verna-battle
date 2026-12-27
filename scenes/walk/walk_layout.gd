extends RefCounted
## 歩くダンジョンの間取りの土台。床・水・壁・高さ・置き物・灯りの置き場所と、道の網。
## ダンジョンごとの間取りはこれを継いで書く（warehouse_layout.gd、lighthouse_layout.gd）。
## 間取りを変えたら tools/bake_walk.gd を実行して、立体と灯りを作り直す。
##
## 1マスは 1x1 で、中心が整数の座標。画面では -z が右上、-x が左上。

const VOID := 0
const FLOOR := 1
const WATER := 2
const BRIDGE := 3
## 奥の壁の高さ、手前の（向こうに床がある）低い壁の高さ
const WALL := 3.0
const LOW := 0.5
## 灯りの影と通れるかを調べる細かさ（1マスをいくつに分けるか）
const SUB := 4
const LANTERN_COL := Color(1.0, 0.53, 0.22)

var W := 42
var H := 64
## 水面の高さ
var water_y := -0.42
## 影のもとの絵に入れられる、いちばん高い所
var height_scale := 4.0
## 影のもとの絵に、height_scale を超える高さや水の底（負の高さ）も入れるか
var tall_map := false
var start := Vector2.ZERO
## 門（ボスの部屋の入口）の場所
var gate := Vector2.ZERO
## 門の向き（0 なら手前 +z、PI/2 なら +x を向く）
var gate_a := 0.0
## 門が別の床へつながる扉のとき: in に近づくと up に出て、out に近づくと down に戻る（なければ空）
var door: Dictionary = {}
## 遠くからも見せる塔: at と r（根もと）。仲間からの距離が near より近ければ本当の場所。mid と far では、scale の大きさで、画面の side・up だけずれた所に見せる（tall は屋根までの高さ）
var tower: Dictionary = {}
## 画面の縦に入る広さの下限（倍率をかける前）
var view_min := 14.0
## 敵の群れの居場所。ダンジョンの階の順（最後がボス）。そばを歩き回る範囲も
var homes: Array[Vector2] = []
var roam: Array[float] = []
## ボスにこれだけ近づくと、触れなくても戦闘になる（あいだに壁や物がないとき）
var boss_near := 3.4
## マスごとの床の高さと、坂や階段: {"rect": Rect2, "axis": "x"か"z", "from", "to"（小さい座標の側と大きい座標の側の高さ）}
var level := PackedFloat32Array()
## 見た目: ambient（暗がりの色）、back（背景）、fog と fog_power（霧）、sea（まわりが海か）、beam（回る光の出どころ）、land（beam があるとき、光を向けない陸の向き）、song（曲）、pond（底まで透ける水に沈んだ町か）、lurker（水の下を泳ぐ影の道すじ）、dry（水面を作らない）、motes（空中を舞う粉）、spin（塔に付いて回る物のまんなか）、stir（戦闘の仕掛けの気配: "rockfall"、"blizzard"、"crystal"）
var look: Dictionary = {"ambient": Vector3(0.10, 0.145, 0.205), "back": Color.BLACK, "fog": Vector3.ZERO, "fog_power": 0.0, "sea": false, "song": "cellar"}
## 画面の下に何もない所を広く見せないための、いちばん手前の角（なければ null）
var corner = null
var ramps: Array = []

var kind := PackedByteArray()
var wall := PackedFloat32Array()
## 歩けないマスより細かい、置き物の足もと: [x, z, 半径x, 半径z, 高さ, 歩けないか]
var solids: Array = []
## 置き物: {"kind", "x", "z", "a"（向き）, ...}
var props: Array = []
## 灯り: {"x","y","z","col","i"（強さ）,"r"（届く距離）}
var lamps: Array = []




func _setup(w: int, h: int) -> void:
	W = w
	H = h
	kind.resize(W * H)
	wall.resize(W * H)
	level.resize(W * H)


## p の床の高さ。階段の上ではなめらかに変わる
func ground(p: Vector2) -> float:
	for r in ramps:
		var q: Rect2 = r["rect"]
		if q.has_point(p):
			var t := (p.x - q.position.x) / q.size.x if r["axis"] == "x" else (p.y - q.position.y) / q.size.y
			return lerpf(r["from"], r["to"], t)
	return level_at(roundi(p.x), roundi(p.y))


## 門の手前の向き
func gate_out() -> Vector2:
	return Vector2(sin(gate_a), cos(gate_a)).snappedf(0.001)


## 歩いて行き来できない床を分ける番号（塔の上など）
func zone(_p: Vector2) -> int:
	return 0


## 見せ方: x は画面に入る広さの倍率、y は仲間の足もとの高さ（画面の下から）。null なら決まった見せ方
func view(_p: Vector2) -> Variant:
	return null


func on_ramp(p: Vector2) -> bool:
	for r in ramps:
		if r["rect"].has_point(p):
			return true
	return false


## 床が草や土なら 1、石畳なら 0
func turf(_x: int, _z: int) -> float:
	return 0.0


func level_at(x: int, z: int) -> float:
	return level[z * W + x] if x >= 0 and z >= 0 and x < W and z < H else 0.0


func _rect(x0: int, z0: int, x1: int, z1: int, k: int) -> void:
	for z in range(z0, z1 + 1):
		for x in range(x0, x1 + 1):
			kind[z * W + x] = k


func _cell(x: int, z: int, y: float, k: int = FLOOR) -> void:
	kind[z * W + x] = k
	level[z * W + x] = y


func _strip(x0: int, z0: int, x1: int, z1: int, y: float) -> void:
	for z in range(z0, z1 + 1):
		for x in range(x0, x1 + 1):
			if at(x, z) == VOID:
				_cell(x, z, y)


## 橋
func _span(x0: int, z0: int, x1: int, z1: int, y: float) -> void:
	for z in range(z0, z1 + 1):
		for x in range(x0, x1 + 1):
			_cell(x, z, y, BRIDGE)


## 縁のでこぼこした丸い床
func _blob(c: Vector2, r: Vector2, y: float) -> void:
	for z in range(int(c.y - r.y) - 1, int(c.y + r.y) + 2):
		for x in range(int(c.x - r.x) - 1, int(c.x + r.x) + 2):
			var d := Vector2((x - c.x) / r.x, (z - c.y) / r.y)
			var a := d.angle()
			if d.length() <= 1.0 + 0.07 * sin(a * 3.0 + c.x) + 0.05 * sin(a * 5.0 + c.y) and at(x, z) == VOID:
				_cell(x, z, y)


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


## 鉄の柱に吊るしたランタン
func _path_lamp(x: float, z: float, a: float, i: float = 2.3, r: float = 7.5) -> void:
	_put("hook", x, z, a)
	_solid(x, z, 0.14, 0.14, 0.3)
	var tip := Vector2(sin(a), cos(a)) * 0.42
	lamps.append({"x": x + tip.x, "y": ground(Vector2(x, z)) + 1.62, "z": z + tip.y, "col": LANTERN_COL, "i": i, "r": r})


## 灯りの影のもとになる高さ（1マスを SUB x SUB に分けた点ごと）
func height_grid() -> PackedFloat32Array:
	var g := PackedFloat32Array()
	g.resize(W * SUB * H * SUB)
	for z in H * SUB:
		for x in W * SUB:
			var px := (x + 0.5) / SUB - 0.5
			var pz := (z + 0.5) / SUB - 0.5
			g[z * W * SUB + x] = maxf(wall_at(roundi(px), roundi(pz)), _floor_height(px, pz))
	for s in solids:
		_stamp(g, s[0], s[1], s[2], s[3], s[4] + ground(Vector2(s[0], s[1])))
	return g


## 影のもとにする床の高さ。床のない所は 0
func _floor_height(px: float, pz: float) -> float:
	return ground(Vector2(px, pz)) if walkable(roundi(px), roundi(pz)) else 0.0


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
	# 置き物でふさがるマスを先に拾う
	var shut := PackedByteArray()
	shut.resize(W * H * 4)
	for s in solids:
		if not s[5]:
			continue
		var from := nav_cell(Vector2(s[0] - s[2] - pad, s[1] - s[3] - pad))
		var to := nav_cell(Vector2(s[0] + s[2] + pad, s[1] + s[3] + pad))
		for z in range(from.y, to.y + 1):
			for x in range(from.x, to.x + 1):
				var p := nav_pos(Vector2i(x, z))
				if absf(p.x - s[0]) < s[2] + pad and absf(p.y - s[1]) < s[3] + pad:
					shut[z * W * 2 + x] = 1
	for z in H * 2:
		for x in W * 2:
			if shut[z * W * 2 + x] == 1:
				a.set_point_solid(Vector2i(x, z))
				continue
			var p := nav_pos(Vector2i(x, z))
			var ok := true
			for o in [Vector2(-pad, -pad), Vector2(pad, -pad), Vector2(-pad, pad), Vector2(pad, pad)]:
				if not walkable(roundi(p.x + o.x), roundi(p.y + o.y)):
					ok = false
					break
			if not ok:
				a.set_point_solid(Vector2i(x, z))
	return a


func nav_pos(c: Vector2i) -> Vector2:
	return Vector2((c.x + 0.5) * 0.5 - 0.5, (c.y + 0.5) * 0.5 - 0.5)


func nav_cell(p: Vector2) -> Vector2i:
	return Vector2i(clampi(floori((p.x + 0.5) * 2.0), 0, W * 2 - 1), clampi(floori((p.y + 0.5) * 2.0), 0, H * 2 - 1))
