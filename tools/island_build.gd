extends RefCounted
## エルダ島の模型を組み立てる。形は scenes/map/island_shape.gd、立体の道具は歩くダンジョンと同じ geo.gd と shapes.gd。
## tools/bake_island.gd から使う。ゲームの中では動かさず、描いた絵だけを読み込む。
##
## 立体の1マスは地図の10px。地図の南北は、斜めに見下ろしたときに元の長さになるよう、奥行きを伸ばして置く（at()）。
## 建物はふつうの立体のまま置く。

const Shape = preload("res://scenes/map/island_shape.gd")
const Geo = preload("res://scenes/walk/geo.gd")
const Shapes = preload("res://scenes/walk/shapes.gd")
const STEP := 2.0
const COARSE := 4.0
const FAR := 999.0

const WOOD := Shapes.WOOD
const IRON := Shapes.IRON
const STONE := Color(0.42, 0.43, 0.46, 0)
const PLASTER := Color(0.56, 0.50, 0.42, 0)
const GRASS := Color(0.235, 0.275, 0.150, 0)
const DRY := Color(0.37, 0.325, 0.185, 0)
const SAND := Color(0.78, 0.56, 0.31, 0)
const ROCK := Color(0.375, 0.36, 0.355, 0)
const SNOW := Color(0.88, 0.89, 0.92, 0)
const LEAVES := [Color(0.13, 0.215, 0.10, 0), Color(0.165, 0.24, 0.10, 0), Color(0.20, 0.25, 0.10, 0), Color(0.11, 0.20, 0.13, 0)]
const PINE := [Color(0.085, 0.175, 0.135, 0), Color(0.11, 0.20, 0.14, 0)]
const WINDOW := Color(1.0, 0.64, 0.26, 0.85)
const WARM := Color(1.0, 0.56, 0.22)
const RED := Color(0.44, 0.15, 0.10, 0)
const BLUE := Color(0.17, 0.21, 0.285, 0)
const TILE := Color(0.46, 0.27, 0.14, 0)

var world: Dictionary
var size: Vector2
## 地面・水・置き物（木や建物。印の輪がうしろに隠れるもの）
var land: ArrayMesh
var water: ArrayMesh
var props := Geo.new()
var peaks := Geo.new()
## 灯り: pos（マス）、r、i、col、halo
var lamps: Array = []

var _w := 0
var _h := 0
var _cw := 0
var _ch := 0
var _coast := PackedVector2Array()
var _isle := PackedVector2Array()
var _river: PackedVector3Array
var _range := PackedVector2Array()
var _back := PackedVector2Array()
var _shore: Array = []
var _range_d: Array = []
var _road := PackedFloat32Array()
var _wet := PackedFloat32Array()
var _road_pts := PackedVector2Array()
var _roads: Array = []
var _n1 := FastNoiseLite.new()
var _n2 := FastNoiseLite.new()
var _nr := FastNoiseLite.new()
var rng := RandomNumberGenerator.new()


func _init(w: Dictionary) -> void:
	world = w
	size = Vector2(w["size"][0], w["size"][1])
	rng.seed = 20261227
	for q in [[_n1, 3, 0.016], [_n2, 9, 0.075], [_nr, 5, 0.021]]:
		q[0].seed = q[1]
		q[0].frequency = q[2]
		q[0].noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_nr.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	_nr.fractal_octaves = 3


func build() -> void:
	_lines()
	_fields()
	_ground()
	_mountains()
	_roads_etc()
	_farms()
	_woods()
	_verna()
	_dorum()
	_capital()
	_factory()
	_market()
	_ruins()
	_isle_town()
	_sea_things()


# --- 座標 --------------------------------------------------------------------

func px(v) -> Vector2:
	return Vector2(float(v[0]), float(v[1])) * size


func place(id: String) -> Vector2:
	for p in world["places"]:
		if p["id"] == id:
			return px(p["pos"])
	return Vector2.ZERO


## 地図の px → 立体の場所
static func flat(p: Vector2, y := 0.0) -> Vector3:
	return Vector3(p.x / Shape.UNIT, y, p.y / Shape.UNIT / sin(Shape.ELEV))


## 地面の上の場所
func at(p: Vector2, up := 0.0) -> Vector3:
	return flat(p, height(p) + up)


func on(p: Vector2, yaw := 0.0, up := 0.0) -> Transform3D:
	return Transform3D(Basis.from_euler(Vector3(0, yaw, 0)), at(p, up))


func r(a: float, b: float) -> float:
	return rng.randf_range(a, b)


# --- 距離の表 -----------------------------------------------------------------

func _lines() -> void:
	var pts: Array = []
	for c in Shape.COAST:
		pts.append(px(c))
	_coast = Shape.smooth(pts, 3)
	pts = []
	for d in Shape.ISLE:
		pts.append(place("far_isle") + Vector2(d[0], d[1]) * size.x)
	_isle = Shape.smooth(pts, 5)
	pts = []
	for c in Shape.RANGE:
		pts.append(px(c))
	_range = Shape.smooth(pts, 3, false)
	for c in [[0.24, 0.115], [0.30, 0.088], [0.36, 0.083], [0.44, 0.080], [0.52, 0.085]]:
		_back.append(px(c))
	for road in world["roads"]:
		var line := Shape.road_curve(place(road[0]), place(road[1]))
		_roads.append(line)
		_road_pts.append_array(line)


static func _dist(p: Vector2, line: PackedVector2Array, closed: bool) -> float:
	var best := INF
	var n := line.size()
	for i in (n if closed else n - 1):
		best = minf(best, p.distance_squared_to(Geometry2D.get_closest_point_to_segment(p, line[i], line[(i + 1) % n])))
	return sqrt(best)


func _coarse_row(y: int) -> void:
	var a := PackedFloat32Array()
	var b := PackedFloat32Array()
	for x in _cw:
		var p := Vector2(x, y) * COARSE
		var d := _dist(p, _coast, true) * (1.0 if Geometry2D.is_point_in_polygon(p, _coast) else -1.0)
		var e := _dist(p, _isle, true) * (1.0 if Geometry2D.is_point_in_polygon(p, _isle) else -1.0)
		a.append(maxf(d, e))
		b.append(minf(_dist(p, _range, false), _dist(p, _back, false) + 22.0))
	_shore[y] = a
	_range_d[y] = b


func _fields() -> void:
	_w = int(size.x / STEP) + 1
	_h = int(size.y / STEP) + 1
	_cw = int(size.x / COARSE) + 2
	_ch = int(size.y / COARSE) + 2
	_shore.resize(_ch)
	_range_d.resize(_ch)
	WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(_coarse_row, _ch))
	_road.resize(_w * _h)
	_road.fill(FAR)
	_wet.resize(_w * _h)
	_wet.fill(FAR)
	for line in _roads:
		for i in line.size() - 1:
			_stamp(_road, line[i], line[i + 1], 0.0, 0.0, 50.0)
	for spec in [[Shape.STREAMS[0], 0.2, 2.6], [Shape.STREAMS[1], 0.2, 2.6], [Shape.RIVER, 2.6, 7.0]]:
		var pts: Array = []
		for q in spec[0]:
			pts.append(px(q))
		var line := Shape.smooth(pts, 4, false)
		for i in line.size() - 1:
			var r0 := lerpf(spec[1], spec[2], float(i) / (line.size() - 1))
			var r1 := lerpf(spec[1], spec[2], float(i + 1) / (line.size() - 1))
			_stamp(_wet, line[i], line[i + 1], r0, r1, 40.0)
			if spec[2] > 6.0:
				_river.append(Vector3(line[i].x, line[i].y, r0))
	var lake := px(Shape.LAKE)
	var lr: float = float(Shape.LAKE[2]) * size.x
	for c in [[0.0, 0.0, 0.86], [-0.55, 0.12, 0.6], [0.55, -0.12, 0.64], [0.2, 0.4, 0.55]]:
		var q := lake + Vector2(c[0], c[1]) * lr
		_stamp(_wet, q, q, c[2] * lr, c[2] * lr, 40.0 + c[2] * lr)
	var o := px(Shape.OASIS)
	_stamp(_wet, o, o, 11.0, 11.0, 40.0)


## 線分までの距離（太さ r を引く）を、近くの升に書く
func _stamp(map: PackedFloat32Array, a: Vector2, b: Vector2, r0: float, r1: float, reach: float) -> void:
	var lo := (a.min(b) - Vector2(reach, reach)) / STEP
	var hi := (a.max(b) + Vector2(reach, reach)) / STEP
	var e := b - a
	var l2 := maxf(e.length_squared(), 0.001)
	for y in range(maxi(int(lo.y), 0), mini(int(hi.y) + 1, _h)):
		for x in range(maxi(int(lo.x), 0), mini(int(hi.x) + 1, _w)):
			var p := Vector2(x, y) * STEP
			var t := clampf((p - a).dot(e) / l2, 0.0, 1.0)
			var d := p.distance_to(a + e * t) - lerpf(r0, r1, t)
			if d < map[y * _w + x]:
				map[y * _w + x] = d


func _sample(rows: Array, p: Vector2) -> float:
	var q := (p / COARSE).clamp(Vector2.ZERO, Vector2(_cw - 1.001, _ch - 1.001))
	var x := int(q.x)
	var y := int(q.y)
	var fx := q.x - x
	var a: PackedFloat32Array = rows[y]
	var b: PackedFloat32Array = rows[y + 1]
	return lerpf(lerpf(a[x], a[x + 1], fx), lerpf(b[x], b[x + 1], fx), q.y - y)


func _cell(map: PackedFloat32Array, p: Vector2) -> float:
	var x := clampi(roundi(p.x / STEP), 0, _w - 1)
	var y := clampi(roundi(p.y / STEP), 0, _h - 1)
	return map[y * _w + x]


## 海岸までの距離（陸が正）。少しでこぼこさせる
func shore(p: Vector2) -> float:
	var q := p + Vector2(_n2.get_noise_2dv(p), _n2.get_noise_2dv(p + Vector2(300, 0))) * 7.0
	return _sample(_shore, q)


func road(p: Vector2) -> float:
	return _cell(_road, p)


func wet(p: Vector2) -> float:
	return _cell(_wet, p)


func near(p: Vector2) -> float:
	var best := FAR
	for q in world["places"]:
		best = minf(best, p.distance_to(px(q["pos"])))
	return best


func desert(p: Vector2) -> float:
	var e: float = 1.0 - ((p / size - Vector2(Shape.DESERT[0], Shape.DESERT[1])) / Vector2(Shape.DESERT[2], Shape.DESERT[3])).length()
	return smoothstep(-0.04, 0.16, e + _n1.get_noise_2dv(p) * 0.2)


const POND := Vector2(467, 1071)

## 沈んだ運河通りのくぼみ（1 で底）
func pond(p: Vector2) -> float:
	var d := ((p - POND) / Vector2(21, 15)).abs()
	return 1.0 - smoothstep(0.92, 1.0, maxf(d.x, d.y))


## 地面の高さ（マス）
func height(p: Vector2) -> float:
	var c := shore(p)
	if c < 0.0:
		return maxf(c * 0.045, -1.5)
	var cliff := smoothstep(-0.05, 0.25, _n1.get_noise_2dv(p * 0.8 + Vector2(500, 0)) + 0.18 * (1.0 - p.y / size.y))
	var w := wet(p)
	var free := minf(minf(smoothstep(4.0, 34.0, road(p)), smoothstep(40.0, 85.0, near(p))), minf(smoothstep(10.0, 45.0, c), smoothstep(2.0, 30.0, w)))
	var h: float = Shape.LAND * smoothstep(0.0, lerpf(17.0, 4.0, cliff), c)
	h += free * (0.55 + _n1.get_noise_2dv(p) * 0.9 + _n2.get_noise_2dv(p) * 0.16)
	var s := desert(p)
	if s > 0.0:
		var q := p.y + p.x * 0.45 + _n1.get_noise_2dv(p * 1.3) * 26.0
		var wave := fposmod(q / 17.0, 1.0)
		h += s * free * (wave / 0.7 if wave < 0.7 else (1.0 - wave) / 0.3) * 0.42
	if w < 5.0:
		h -= (1.0 - smoothstep(-1.5, 4.0, w)) * 0.55 * smoothstep(0.0, 8.0, c)
	return lerpf(h, -0.35, pond(p))


# --- 地面と水 -----------------------------------------------------------------

var _rows: Array = []

func _ground_row(y: int) -> void:
	var hs := PackedFloat32Array()
	var cs := PackedFloat32Array()
	var cols := PackedColorArray()
	for x in _w:
		var p := Vector2(x, y) * STEP
		var c := shore(p)
		hs.append(height(p))
		cs.append(c)
		var g := GRASS.lerp(DRY, smoothstep(-0.25, 0.4, _n1.get_noise_2dv(p * 0.9 + Vector2(90, 40))))
		# 北へ行くほど冷たく、山すそは岩
		g = g.lerp(Color(0.27, 0.32, 0.27, 0), 0.6 * (1.0 - smoothstep(0.1, 0.34, p.y / size.y)))
		g = g.lerp(ROCK, 0.85 * (1.0 - smoothstep(20.0, 62.0, _sample(_range_d, p) + _n2.get_noise_2dv(p) * 14.0)))
		g = g.lerp(SAND, desert(p))
		var beach := 1.0 - smoothstep(6.0, 12.0, c)
		g = g.lerp(SAND.darkened(0.12) if smoothstep(-0.05, 0.25, _n1.get_noise_2dv(p * 0.8 + Vector2(500, 0))) < 0.5 else ROCK.darkened(0.15), beach)
		g = g.lerp(SAND.darkened(0.25), 0.7 * (1.0 - smoothstep(0.0, 4.0, wet(p))))
		# 町の足もとは踏みならした土と石畳
		var t := near(p)
		if t < 60.0 and c > 0.0:
			g = g.lerp(Color(0.40, 0.355, 0.285, 0), 0.75 * (1.0 - smoothstep(20.0, 46.0, t + _n2.get_noise_2dv(p) * 9.0)))
		cols.append(g)
	_rows[y] = [hs, cs, cols]


func _ground() -> void:
	_rows.resize(_h)
	WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(_ground_row, _h))
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	var wv := PackedVector3Array()
	var wc := PackedColorArray()
	var wi := PackedInt32Array()
	for y in _h:
		var up: PackedFloat32Array = _rows[maxi(y - 1, 0)][0]
		var dn: PackedFloat32Array = _rows[mini(y + 1, _h - 1)][0]
		var hs: PackedFloat32Array = _rows[y][0]
		var cs: PackedFloat32Array = _rows[y][1]
		var cols: PackedColorArray = _rows[y][2]
		for x in _w:
			var p := Vector2(x, y) * STEP
			v.append(flat(p, hs[x]))
			n.append(Vector3(hs[maxi(x - 1, 0)] - hs[mini(x + 1, _w - 1)], STEP * 2.0 / Shape.UNIT, (up[x] - dn[x]) * sin(Shape.ELEV)).normalized())
			c.append(cols[x])
			var w := _wet[y * _w + x]
			uv.append(Vector2(minf(_road[y * _w + x], 50.0), w))
			# 水面: 海は 0、川と湖は岸より少し低く。河口で海へ下る。色は r=岸の近さ、g=川、b=沈んだ町
			var river := smoothstep(2.0, 26.0, cs[x])
			var pool := pond(p)
			wv.append(flat(p, maxf(river * (Shape.LAND - 0.22), pool * 0.42)))
			wc.append(Color(clampf(1.0 + cs[x] / 60.0, 0.0, 1.0), river, pool, clampf(-w / 12.0, 0.0, 1.0)))
	for y in _h - 1:
		var a: PackedFloat32Array = _rows[y][1]
		var b: PackedFloat32Array = _rows[y + 1][1]
		for x in _w - 1:
			var i := y * _w + x
			var hi := maxf(maxf(a[x], a[x + 1]), maxf(b[x], b[x + 1]))
			var lo := minf(minf(a[x], a[x + 1]), minf(b[x], b[x + 1]))
			if hi > -20.0:
				idx.append_array([i, i + 1, i + _w, i + 1, i + _w + 1, i + _w])
			if lo < 6.0 or minf(_wet[i], _wet[i + _w + 1]) < 4.0 or pond(Vector2(x, y) * STEP) > 0.0:
				wi.append_array([i, i + 1, i + _w, i + 1, i + _w + 1, i + _w])
	land = _mesh(v, n, c, idx, uv)
	# 地図のふちの外まで海を敷く
	var b0 := wv.size()
	for q in [Vector2(-300, -300), Vector2(size.x + 300, -300), Vector2(-300, size.y + 300), Vector2(size.x + 300, size.y + 300)]:
		wv.append(flat(q, -0.02))
		wc.append(Color(0, 0, 0, 0))
		uv.append(Vector2(50, FAR))
	wi.append_array([b0, b0 + 1, b0 + 2, b0 + 1, b0 + 3, b0 + 2])
	var wn := PackedVector3Array()
	wn.resize(wv.size())
	wn.fill(Vector3.UP)
	water = _mesh(wv, wn, wc, wi, uv)


static func _mesh(v: PackedVector3Array, n: PackedVector3Array, c: PackedColorArray, idx: PackedInt32Array, uv: PackedVector2Array) -> ArrayMesh:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = n
	a[Mesh.ARRAY_COLOR] = c
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m


# --- 山 ----------------------------------------------------------------------

func _peak(p: Vector2) -> float:
	var d := _sample(_range_d, p) + _n2.get_noise_2dv(p) * 8.0
	var core := 1.0 - smoothstep(4.0, 58.0, d)
	if core <= 0.0:
		return 0.0
	var ridge := _nr.get_noise_2dv(p) * 0.5 + 0.5
	# 帯の中でも高い峰と低い尾根がある
	var big := smoothstep(-0.35, 0.45, _n1.get_noise_2dv(p * 1.7 + Vector2(40, 700)))
	var h := pow(core, 1.5) * (1.8 + (2.8 + 4.8 * big) * ridge)
	h *= smoothstep(9.0, 44.0, road(p)) * smoothstep(5.0, 24.0, shore(p)) * smoothstep(6.0, 26.0, wet(p))
	var t := place("mine_village")
	h *= smoothstep(38.0, 66.0, p.distance_to(t))
	# 鉱山村の手前の山は、村を隠さない高さまで
	if p.y > t.y and absf(p.x - t.x) < 90.0:
		h = minf(h, maxf(p.y - t.y - 14.0, 0.0) / 7.4 * lerpf(0.8, 1.6, smoothstep(45.0, 90.0, absf(p.x - t.x))))
	return h


## 山は、ダンジョンの岩と同じ角ばった面で
func _mountains() -> void:
	var s := 8.0
	var nx := int(size.x / s) + 1
	var ny := int(size.y * 0.36 / (s * 0.75)) + 1
	var pts: Array = []
	var hs := PackedFloat32Array()
	for y in ny:
		for x in nx:
			var p := Vector2(x * s, y * s * 0.75) + Vector2(r(-0.32, 0.32), r(-0.24, 0.24)) * s
			var h := _peak(p)
			if h > 0.3:
				h *= r(0.86, 1.14)
			hs.append(h)
			pts.append(at(p, h - 0.12))
	for y in ny - 1:
		for x in nx - 1:
			var i := y * nx + x
			for t in ([[i, i + nx, i + 1], [i + 1, i + nx, i + nx + 1]] if (x + y) % 2 else [[i, i + nx, i + nx + 1], [i, i + nx + 1, i + 1]]):
				var top := maxf(maxf(hs[t[0]], hs[t[1]]), hs[t[2]])
				if top < 0.35:
					continue
				var a: Vector3 = pts[t[0]]
				var b: Vector3 = pts[t[1]]
				var c: Vector3 = pts[t[2]]
				var up := (b - a).cross(c - a).normalized().y
				var mid := (a.y + b.y + c.y) / 3.0
				var col := Geo.dim(ROCK, r(0.82, 1.12) * lerpf(0.85, 1.12, smoothstep(0.5, 6.0, mid)))
				if mid + up * 1.8 + r(-0.6, 0.6) > 5.1:
					col = Geo.dim(SNOW, r(0.90, 1.0))
				peaks.tri(a, b, c, col)


# --- 道・畑・木 ----------------------------------------------------------------

func lamp(p: Vector3, reach: float, power: float, halo := 1.6, col := WARM) -> void:
	lamps.append({"pos": p, "r": reach * 1.25, "i": power * 1.45, "halo": halo, "col": col})


## 道ばたの灯り
func post(p: Vector2, tall := 1.05, reach := 3.6, power := 1.0) -> void:
	var m := on(p)
	props.rod(m * Vector3(0, -0.1, 0), m * Vector3(0, tall, 0), 0.045, Geo.dim(WOOD, 0.7))
	props.box(m * Geo.at(0, tall + 0.08, 0, 0.78), Vector3(0.17, 0.2, 0.17), Color(1.0, 0.62, 0.26, 1.0))
	props.box(m * Geo.at(0, tall + 0.21, 0, 0.78), Vector3(0.25, 0.06, 0.25), IRON)
	lamp(m * Vector3(0, tall + 0.1, 0), reach, power, 1.25)


func _roads_etc() -> void:
	for line in _roads:
		var run := 30.0
		for i in range(1, line.size() - 1):
			run += line[i].distance_to(line[i - 1])
			# 川をまたぐ所に橋
			for j in _river.size() - 1:
				var hit = Geometry2D.segment_intersects_segment(line[i - 1], line[i], Vector2(_river[j].x, _river[j].y), Vector2(_river[j + 1].x, _river[j + 1].y))
				if hit != null:
					_bridge(hit, line[i] - line[i - 1], _river[j].z + 6.0)
					run = 40.0
			if run > 74.0 and near(line[i]) > 62.0 and wet(line[i]) > 14.0:
				run = 0.0
				post(line[i] + (line[i] - line[i - 1]).orthogonal().normalized() * 5.0)


func _bridge(p: Vector2, way: Vector2, half: float) -> void:
	var a := flat(p - way.normalized() * half, Shape.LAND + 0.10)
	var b := flat(p + way.normalized() * half, Shape.LAND + 0.10)
	var d := (b - a).normalized()
	var side := d.cross(Vector3.UP).normalized()
	var m := Transform3D(Basis(side, Vector3.UP, -d), (a + b) * 0.5)
	var l := a.distance_to(b)
	var n := int(l / 0.2)
	for k in n:
		props.box(m * Geo.at(0, 0, -l / 2 + (k + 0.5) * l / n), Vector3(0.95, 0.1, l / n - 0.03), Geo.dim(WOOD, r(0.95, 1.4)))
	for s in [-1, 1]:
		props.box(m * Geo.at(s * 0.47, 0.3, 0), Vector3(0.07, 0.07, l), Geo.dim(WOOD, 0.8))
		for k in 3:
			props.box(m * Geo.at(s * 0.47, 0.1, (k - 1) * l * 0.46), Vector3(0.1, 0.75, 0.1), Geo.dim(WOOD, 0.7))
	var e := m * Vector3(0.47, 0.62, l * 0.46)
	props.box(Transform3D(Basis.IDENTITY, e), Vector3(0.16, 0.2, 0.16), Color(1.0, 0.62, 0.26, 1.0))
	lamp(e, 3.4, 0.95, 1.2)


func _free(p: Vector2, sea: float, water_gap: float, road_gap: float) -> bool:
	return shore(p) > sea and wet(p) > water_gap and road(p) > road_gap and pond(p) <= 0.0


func _farms() -> void:
	var cols := [Color(0.42, 0.36, 0.15, 0), Color(0.24, 0.29, 0.11, 0), Color(0.31, 0.23, 0.13, 0), Color(0.33, 0.35, 0.14, 0)]
	for spec in [["capital", 78.0, 0.9], ["capital", 80.0, 3.6], ["capital", 78.0, 5.3], ["verna", 76.0, 3.5], ["verna", 74.0, 5.9], ["factory_town", 64.0, 1.5], ["factory_town", 66.0, 4.3]]:
		var center := place(spec[0]) + Vector2.from_angle(spec[2]) * float(spec[1])
		var yaw := r(-0.3, 0.3)
		for gx in 3:
			for gy in 3:
				var p := center + (Vector2(gx - 1, gy - 1) * Vector2(17.0, 13.0)).rotated(yaw)
				if r(0, 1) < 0.15 or not _free(p, 18.0, 12.0, 12.0) or near(p) < 46.0:
					continue
				var m := on(p, -yaw)
				var c: Color = cols[rng.randi() % cols.size()]
				for k in 5:
					props.box(m * Geo.at(0, 0.02, -0.72 + k * 0.36), Vector3(1.5, 0.16, 0.24), Geo.dim(c, r(0.85, 1.1)))


func _pine(p: Vector2, s: float) -> void:
	var c: Color = Geo.dim(PINE[rng.randi() % PINE.size()], r(0.8, 1.15))
	var m := on(p, r(0, TAU), -0.05)
	for k in 3:
		props.lathe(m, [Vector2(s * (0.46 - k * 0.11), s * (0.25 + k * 0.48)), Vector2(0, s * (0.95 + k * 0.52))], 6, Geo.dim(c, 0.85 + k * 0.16))


func _tree(p: Vector2, s: float) -> void:
	var c: Color = Geo.dim(LEAVES[rng.randi() % LEAVES.size()], r(0.85, 1.15))
	var m := on(p, r(0, TAU), -0.05)
	props.ball(m * Geo.at(0, s * 0.62, 0), Vector3(0.50, 0.52, 0.50) * s, 7, c)
	props.ball(m * Geo.at(s * 0.26, s * 0.92, s * 0.1), Vector3(0.32, 0.34, 0.32) * s, 6, Geo.dim(c, 1.15))


func _palm(p: Vector2, s: float) -> void:
	var m := on(p, r(0, TAU), -0.05)
	var top := m * Vector3(0.18 * s, s, 0)
	props.rod(m.origin, top, 0.05, Geo.dim(WOOD, 0.9))
	for k in 7:
		var a := TAU * k / 7.0
		var d := Vector3(cos(a), 0, sin(a)) * s * 0.42
		var side := Vector3(-sin(a), 0, cos(a)) * s * 0.10
		var mid := top + d * 0.6 + Vector3(0, 0.12, 0)
		var tip := top + d * 1.15 - Vector3(0, 0.2, 0)
		for q in [[top, mid - side, mid + side], [mid + side, mid - side, tip]]:
			props.tri(q[0], q[1], q[2], LEAVES[1])
			props.tri(q[0], q[2], q[1], LEAVES[1])


func _woods() -> void:
	var edge := FastNoiseLite.new()
	edge.seed = 7
	edge.frequency = 0.022
	for fo in Shape.FORESTS:
		var center := px(fo)
		var rad: float = float(fo[2]) * size.x
		var tall: float = fo[3]
		var y := -rad * 1.3
		while y < rad * 1.3:
			var x := -rad * 1.4
			while x < rad * 1.4:
				var p := center + Vector2(x, y) + Vector2(r(-3, 3), r(-3, 3))
				x += 9.0
				if Vector2(p.x - center.x, (p.y - center.y) / tall).length() > rad * (1.0 + 0.75 * edge.get_noise_2dv(p)):
					continue
				if not _free(p, 13.0, 8.0, 10.0) or near(p) < 50.0 or _sample(_range_d, p) < 34.0 or desert(p) > 0.2:
					continue
				if p.y / size.y + r(-0.07, 0.07) < 0.38:
					_pine(p, r(1.0, 1.45))
				else:
					_tree(p, r(0.95, 1.35))
			y += 9.0 * 0.72
	for i in 240:
		var p := Vector2(rng.randf(), rng.randf()) * size
		if not _free(p, 15.0, 9.0, 11.0) or near(p) < 56.0 or _sample(_range_d, p) < 46.0 or desert(p) > 0.2:
			continue
		for k in 1 + rng.randi() % 3:
			var q := p + Vector2(r(-9, 9), r(-6, 6))
			if q.y / size.y < 0.36:
				_pine(q, r(0.8, 1.1))
			else:
				_tree(q, r(0.7, 1.0))
	# 岩
	for i in 170:
		var p := Vector2(rng.randf(), rng.randf()) * size
		if _free(p, 3.0, 6.0, 8.0) and near(p) > 50.0 and (_sample(_range_d, p) < 80.0 or shore(p) < 14.0):
			props.ball(on(p, r(0, TAU)), Vector3(r(0.2, 0.55), r(0.2, 0.5), r(0.2, 0.5)), 5, Geo.dim(ROCK, r(0.7, 1.05)))


# --- 建物 --------------------------------------------------------------------

## 窓。面の外側に薄い板を1枚
func _pane(m: Transform3D, w := 0.2, h := 0.28, c := WINDOW) -> void:
	props.quad(m * Vector3(-w / 2, -h / 2, 0.015), m * Vector3(w / 2, -h / 2, 0.015), m * Vector3(w / 2, h / 2, 0.015), m * Vector3(-w / 2, h / 2, 0.015), c)


## 切妻屋根の家。s = 幅・壁の高さ・奥行き
func house(m: Transform3D, s: Vector3, wall: Color, roof: Color, lit := 0.6, rise := 0.62) -> void:
	props.box(m * Geo.at(0, s.y / 2 - 0.15, 0), Vector3(s.x, s.y + 0.3, s.z), wall)
	var hx := s.x / 2 + 0.12
	var hz := s.z / 2 + 0.14
	var y := s.y - 0.04
	var t := s.y + rise * s.z * 0.62
	var a := [Vector3(-hx, y, hz), Vector3(hx, y, hz), Vector3(hx, t, 0), Vector3(-hx, t, 0), Vector3(-hx, y, -hz), Vector3(hx, y, -hz)]
	for i in 6:
		a[i] = m * a[i]
	props.quad(a[0], a[1], a[2], a[3], roof)
	props.quad(a[5], a[4], a[3], a[2], Geo.dim(roof, 0.9))
	props.tri(m * Vector3(s.x / 2, y, s.z / 2), m * Vector3(s.x / 2, y, -s.z / 2), m * Vector3(s.x / 2, t - 0.08, 0), wall)
	props.tri(m * Vector3(-s.x / 2, y, -s.z / 2), m * Vector3(-s.x / 2, y, s.z / 2), m * Vector3(-s.x / 2, t - 0.08, 0), wall)
	var n := maxi(int(s.x / 0.5), 1)
	var rows := maxi(int(s.y / 0.62), 1)
	for f in 4:
		var wide: float = s.x if f % 2 == 0 else s.z
		var deep: float = s.z if f % 2 == 0 else s.x
		n = maxi(int(wide / 0.52), 1)
		for k in n:
			for q in rows:
				var on_it := rng.randf() < lit
				_pane(m * Geo.at(0, 0, 0, f * PI / 2) * Geo.at((k - (n - 1) / 2.0) * wide / n, s.y * (q + 0.55) / rows, deep / 2), 0.2, minf(0.3, s.y * 0.4), WINDOW if on_it else Color(0.05, 0.06, 0.09, 0))


func tower(m: Transform3D, rad: float, h: float, wall: Color, roof: Color, spire: float, n := 8) -> void:
	props.lathe(m, [Vector2(rad * 1.08, -0.4), Vector2(rad, h * 0.5), Vector2(rad, h), Vector2(rad * 1.2, h + 0.1), Vector2(rad * 1.2, h + 0.3)], n, wall)
	props.lathe(m, [Vector2(rad * 1.32, h + 0.28), Vector2(rad * 0.6, h + spire * 0.55), Vector2(0, h + spire)], n, roof)
	for k in 4:
		_pane(m * Geo.at(0, h * 0.72, 0, PI / 4 + k * PI / 2) * Geo.at(0, 0, rad * 1.0), 0.17, 0.3)


## 町の家並み。center のまわりの輪に、道と水をよけて並べる
func _houses(center: Vector2, count: int, r0: float, r1: float, wall: Color, roofs: Array, lit := 0.6, scale := 1.0, skip := Callable()) -> void:
	var put: Array[Vector2] = []
	for tries in 500:
		if put.size() >= count:
			return
		var a := rng.randf() * TAU
		var p := center + Vector2(cos(a), sin(a) * 0.72) * r(r0, r1)
		if not _free(p, 9.0, 11.0, 8.5) or put.any(func(q): return absf(q.x - p.x) < 17.0 * scale and absf(q.y - p.y) < 11.5 * scale):
			continue
		if skip.is_valid() and skip.call(p):
			continue
		put.append(p)
		var yaw: float = (PI / 4 if rng.randf() < 0.5 else -PI / 4) + r(-0.12, 0.12)
		house(on(p, yaw), Vector3(r(1.25, 1.65), r(0.75, 1.15), r(1.0, 1.2)) * scale, Geo.dim(wall, r(0.8, 1.1)), Geo.dim(roofs[rng.randi() % roofs.size()], r(0.85, 1.15)), lit)


func _verna() -> void:
	var c := place("verna")
	# 桟橋と船
	for spec in [[-24.0, 30.0], [2.0, 34.0], [27.0, 26.0]]:
		var x: float = c.x + spec[0]
		var y := c.y
		while shore(Vector2(x, y)) > 5.0:
			y += 1.0
		var a := flat(Vector2(x, y), 0.55)
		var l: float = spec[1] / 10.0 / sin(Shape.ELEV)
		for k in int(l / 0.24):
			props.box(Geo.at(a.x, a.y, a.z + k * 0.24, r(-0.04, 0.04)), Vector3(0.85, 0.09, 0.2), Geo.dim(WOOD, r(0.9, 1.35)))
		for k in 4:
			for s in [-0.42, 0.42]:
				props.cyl(Geo.at(a.x + s, -1.0, a.z + k * l / 3.1), 0.08, 0.07, 1.85, 5, Geo.dim(WOOD, 0.6))
		var e := Vector3(a.x + 0.42, 1.0, a.z + l * 0.93)
		props.box(Transform3D(Basis.IDENTITY, e), Vector3(0.17, 0.2, 0.17), Color(1.0, 0.62, 0.26, 1.0))
		lamp(e, 5.0, 1.5, 1.7)
	ship(flat(c + Vector2(-10, 58), 0.0), PI / 2 + 0.25, 1.0, false)
	boat(flat(c + Vector2(38, 56), 0.05), 0.5)
	boat(flat(c + Vector2(-36, 52), 0.05), -0.4)
	# 倉庫と、荷揚げの起重機
	house(on(c + Vector2(-27, 11), PI / 4), Vector3(2.7, 1.25, 1.6), Color(0.42, 0.31, 0.24, 0), Geo.dim(BLUE, 1.1), 0.5)
	house(on(c + Vector2(-4, -17), -PI / 4), Vector3(2.1, 1.9, 1.5), PLASTER, RED, 0.85)
	house(on(c + Vector2(17, -10), PI / 4), Vector3(1.8, 1.55, 1.4), Geo.dim(PLASTER, 0.9), BLUE, 0.85)
	tower(on(c + Vector2(-20, -10)), 0.5, 2.3, Geo.dim(PLASTER, 0.95), RED, 1.3)
	var m := on(c + Vector2(24, 20), 0.6)
	props.rod(m * Vector3(0, 0, 0), m * Vector3(0, 2.0, 0), 0.10, WOOD)
	props.rod(m * Vector3(0, 1.3, 0), m * Vector3(1.0, 2.5, 0), 0.07, WOOD)
	props.rod(m * Vector3(1.0, 2.5, 0), m * Vector3(1.0, 1.1, 0), 0.025, IRON)
	for q in [[10, 20], [15, 23], [-13, 23], [-9, 20]]:
		Shapes.crate(props, on(c + Vector2(q[0], q[1]), r(0, 1)), 0.42, false, rng)
	_houses(c, 17, 26.0, 53.0, PLASTER, [RED, BLUE, TILE], 0.7, 1.0, func(p): return p.distance_to(c + Vector2(-27, 11)) < 17.0 or p.y > c.y + 14.0)
	post(c + Vector2(4, 6), 1.3, 5.2, 1.9)
	for q in [[-14, 4], [30, 4], [-38, -4], [2, -32]]:
		post(c + Vector2(q[0], q[1]), 1.1, 4.4, 1.5)
	_lighthouse()
	_canal()


## 霧の灯台。ダンジョンの塔を小さくしたもの
func _lighthouse() -> void:
	var p := px(Shape.LIGHTHOUSE)
	var big := Shape.LIGHTHOUSE_LAMP / 5.65
	var m := on(p) * Transform3D(Basis.from_scale(Vector3(big * 0.92, big, big * 0.92)), Vector3.ZERO)
	var white := Color(0.60, 0.65, 0.70, 0)
	props.lathe(m, [Vector2(1.45, -0.6), Vector2(1.35, 0.25), Vector2(0, 0.25)], 10, STONE)
	for k in 5:
		var a := 1.02 - k * 0.085
		props.lathe(m, [Vector2(a, 0.25 + k * 0.92), Vector2(a - 0.085, 0.25 + (k + 1) * 0.92)], 14, Color(0.40, 0.09, 0.08, 0) if k % 2 else white)
	props.lathe(m, [Vector2(0.6, 4.85), Vector2(0.98, 5.0), Vector2(0.98, 5.14), Vector2(0, 5.14)], 14, Geo.dim(STONE, 0.9))
	for k in 14:
		var a := TAU * k / 14.0
		props.rod(m * Vector3(sin(a) * 0.93, 5.1, cos(a) * 0.93), m * Vector3(sin(a) * 0.93, 5.42, cos(a) * 0.93), 0.02, IRON, 3)
	props.torus(m * Geo.at(0, 5.42, 0), 0.93, 0.03, 14, 3, IRON)
	props.cyl(m * Geo.at(0, 5.14, 0), 0.42, 0.42, 0.95, 8, Color(1.0, 0.90, 0.66, 1.0))
	props.lathe(m, [Vector2(0.66, 6.05), Vector2(0.42, 6.45), Vector2(0, 6.75)], 10, Color(0.08, 0.20, 0.22, 0))
	for q in [[0.35, 1.3], [-0.5, 2.3], [0.7, 3.2], [-0.2, 4.1]]:
		_pane(m * Geo.at(0, q[1], 0, q[0]) * Geo.at(0, 0, 1.0 - q[1] * 0.085), 0.2, 0.3)
	lamp(m * Vector3(0, 5.65, 0), 8.0, 0.8, 6.0, Color(1.0, 0.80, 0.50))
	house(on(p + Vector2(25, 4), -PI / 4), Vector3(1.4, 0.8, 1.05), Geo.dim(STONE, 1.1), RED, 0.9)
	post(p + Vector2(15, 15), 1.0, 3.6, 0.9)


## 沈んだ運河通り。緑の水から、屋根と時計の大市場がのぞく
func _canal() -> void:
	var c := POND
	for q in [[-14, -6, 0], [-3, 5, 1], [13, 7, 0], [-15, 8, 1]]:
		house(Transform3D(Basis.from_euler(Vector3(0, PI / 4 if q[2] else -PI / 4, 0)), flat(c + Vector2(q[0], q[1]), -0.45)), Vector3(1.25, 1.1, 0.95), Color(0.36, 0.21, 0.14, 0), [Color(0.33, 0.17, 0.10, 0), Color(0.10, 0.17, 0.20, 0)][q[2]], 0.55)
	var m := Transform3D(Basis.IDENTITY, flat(c + Vector2(6, -9), -0.3))
	props.box(m * Geo.at(0, 0.9, 0), Vector3(2.2, 1.8, 1.3), Geo.dim(STONE, 0.85))
	props.box(m * Geo.at(0, 2.05, 0.35), Vector3(0.85, 0.95, 0.6), STONE)
	props.lathe(m * Geo.at(0, 1.8, -0.1), [Vector2(1.0, 0), Vector2(0.85, 0.5), Vector2(0.45, 0.85), Vector2(0, 1.0)], 10, Color(0.08, 0.26, 0.21, 0))
	props.cyl(m * Geo.at(0, 2.12, 0.65, 0, PI / 2), 0.3, 0.3, 0.03, 10, Color(0.85, 0.80, 0.62, 0.55))
	props.rod(m * Vector3(0, 2.12, 0.70), m * Vector3(0.05, 2.34, 0.70), 0.025, IRON)
	props.rod(m * Vector3(0, 2.12, 0.70), m * Vector3(-0.17, 2.05, 0.70), 0.025, IRON)
	lamp(flat(c + Vector2(-1, -1), 1.3), 3.4, 0.9, 0.0, Color(0.25, 0.95, 0.62))
	post(c + Vector2(-24, 2), 0.9, 3.2, 1.0)


func ship(p: Vector3, yaw: float, s: float, sails: bool) -> void:
	var b := Transform3D(Basis.from_euler(Vector3(0, yaw, 0)) * Basis.from_scale(Vector3.ONE * s), p)
	var n := 8
	var rib := func(k: int) -> Array:
		var t := float(k) / n * 2.0 - 1.0
		var w := 0.62 * pow(maxf(1.0 - pow(absf(t), 2.6), 0.0), 0.6) + 0.03
		var y := 0.55 + 0.3 * t * t
		return [Vector3(-w, y, t * 1.9), Vector3(-w * 0.6, -0.2, t * 1.7), Vector3(w * 0.6, -0.2, t * 1.7), Vector3(w, y, t * 1.9)]
	for k in n:
		var q0: Array = rib.call(k)
		var q1: Array = rib.call(k + 1)
		for i in 3:
			props.quad(b * q0[i], b * q1[i], b * q1[i + 1], b * q0[i + 1], Geo.dim(WOOD, 0.75))
			props.quad(b * q0[i + 1], b * q1[i + 1], b * q1[i], b * q0[i], Geo.dim(WOOD, 0.75))
		props.quad(b * Vector3(q0[0].x, 0.45, q0[0].z), b * Vector3(q1[0].x, 0.45, q1[0].z), b * Vector3(q1[3].x, 0.45, q1[3].z), b * Vector3(q0[3].x, 0.45, q0[3].z), WOOD)
	for q in [[0.55, 2.9], [-0.7, 2.4]]:
		props.rod(b * Vector3(0, 0.4, q[0]), b * Vector3(0, q[1], q[0]), 0.05, Geo.dim(WOOD, 0.8))
		var y0: float = q[1] - 0.3
		props.rod(b * Vector3(-0.65, y0, q[0]), b * Vector3(0.65, y0, q[0]), 0.035, WOOD)
		if sails:
			var sail := Color(0.62, 0.58, 0.48, 0)
			var a := [Vector3(-0.6, y0, q[0]), Vector3(0.6, y0, q[0]), Vector3(0.72, 0.95, q[0] + 0.25), Vector3(-0.72, 0.95, q[0] + 0.25)]
			props.quad(b * a[0], b * a[1], b * a[2], b * a[3], sail)
			props.quad(b * a[3], b * a[2], b * a[1], b * a[0], sail)
		else:
			props.cyl(b * Geo.at(-0.55, y0 - 0.08, q[0], 0, 0, -PI / 2), 0.09, 0.09, 1.1, 6, Color(0.55, 0.51, 0.42, 0))
	var e := b * Vector3(0, 1.0, -1.75)
	props.box(Transform3D(Basis.IDENTITY, e), Vector3(0.16, 0.2, 0.16), Color(1.0, 0.62, 0.26, 1.0))
	lamp(e, 4.2, 1.3, 1.5)


func boat(p: Vector3, yaw: float) -> void:
	var b := Transform3D(Basis.from_euler(Vector3(0, yaw, 0)), p)
	props.lathe(b * Transform3D(Basis.from_scale(Vector3(0.36, 0.3, 0.85)), Vector3(0, -0.05, 0)), [Vector2(0.7, 0), Vector2(1.0, 1.0), Vector2(0.82, 1.0), Vector2(0.6, 0.4), Vector2(0, 0.4)], 8, Geo.dim(WOOD, 0.9))


func _dorum() -> void:
	var c := place("mine_village")
	# 坑道の口のある岩山
	var p := c + Vector2(-25, -7)
	var m := on(p, PI / 5)
	for q in [[0, 0, 1.5, 2.1], [-1.2, -0.4, 1.1, 1.5], [1.1, -0.5, 1.2, 1.7]]:
		props.ball(m * Geo.at(q[0], 0.1, q[1] - 0.5), Vector3(q[2], q[3], 1.1), 7, Geo.dim(ROCK, r(0.85, 1.05)))
	props.box(m * Geo.at(0, 0.55, 0.62), Vector3(0.95, 1.2, 0.3), Color(0.012, 0.012, 0.016, 0))
	for s in [-1, 1]:
		props.box(m * Geo.at(s * 0.52, 0.55, 0.80), Vector3(0.17, 1.3, 0.17), Geo.dim(WOOD, 1.2))
	props.box(m * Geo.at(0, 1.24, 0.80), Vector3(1.4, 0.2, 0.2), Geo.dim(WOOD, 1.25))
	for s in [-0.2, 0.2]:
		props.rod(m * Vector3(s, 0.06, 0.8), m * Vector3(s, 0.06, 2.6), 0.03, Geo.dim(IRON, 1.6))
	for k in 6:
		props.box(m * Geo.at(0, 0.03, 0.95 + k * 0.3), Vector3(0.65, 0.05, 0.1), WOOD)
	props.box(m * Geo.at(0, 0.32, 2.2), Vector3(0.5, 0.36, 0.7), Geo.dim(IRON, 1.3))
	lamp(m * Vector3(0.75, 1.05, 1.1), 4.4, 1.7, 1.5)
	# 巻き上げ塔
	var t := on(c + Vector2(12, -13), PI / 4)
	for a in [[-1, -1], [1, -1], [1, 1], [-1, 1]]:
		props.rod(t * Vector3(a[0] * 0.75, -0.1, a[1] * 0.75), t * Vector3(a[0] * 0.28, 3.6, a[1] * 0.28), 0.085, Geo.dim(WOOD, 1.1))
	for y in [0.95, 1.9, 2.8]:
		var w := lerpf(0.75, 0.28, y / 3.6)
		for a in 4:
			var f := t * Geo.at(0, y, 0, a * PI / 2)
			props.box(f * Geo.at(0, 0, w), Vector3(w * 2.0, 0.09, 0.09), WOOD)
	props.box(t * Geo.at(0, 3.62, 0), Vector3(1.0, 0.14, 1.0), WOOD)
	props.torus(t * Geo.at(0, 4.15, 0, 0, 0, PI / 2), 0.45, 0.06, 12, 4, Geo.dim(IRON, 1.7))
	for k in 3:
		var a := PI * k / 3.0
		props.rod(t * Vector3(0, 4.15 + sin(a) * 0.43, cos(a) * 0.43), t * Vector3(0, 4.15 - sin(a) * 0.43, -cos(a) * 0.43), 0.03, Geo.dim(IRON, 1.5))
	props.box(t * Geo.at(0, 3.25, 0.1), Vector3(0.17, 0.2, 0.17), Color(1.0, 0.62, 0.26, 1.0))
	lamp(t * Vector3(0, 3.3, 0.5), 4.6, 1.2, 1.6)
	_houses(c, 9, 20.0, 40.0, Color(0.33, 0.25, 0.18, 0), [Color(0.26, 0.20, 0.15, 0), Color(0.62, 0.67, 0.74, 0), Color(0.24, 0.26, 0.30, 0)], 0.75, 0.95, func(q): return q.distance_to(p + Vector2(4, 10)) < 22.0 or q.distance_to(c + Vector2(12, -13)) < 14.0)
	post(c + Vector2(-3, 7), 1.2, 5.0, 1.8)
	post(c + Vector2(26, 6), 1.0, 4.0, 1.3)


func _capital() -> void:
	var c := place("capital")
	var wall := Color(0.45, 0.46, 0.50, 0)
	var roof := Geo.dim(BLUE, 1.15)
	var m := Transform3D(Basis.IDENTITY, at(c))
	# 石の台
	props.lathe(m * Geo.at(0, 0, 0, PI / 8), [Vector2(3.15, -0.3), Vector2(3.0, 0.42), Vector2(0, 0.42)], 8, Geo.dim(wall, 0.85))
	var pts: Array[Vector3] = []
	for k in 8:
		var a := PI / 8 + TAU * k / 8.0
		pts.append(Vector3(sin(a) * 2.7, 0.42, cos(a) * 2.7))
	for k in 8:
		var a := pts[k]
		var b := pts[(k + 1) % 8]
		var mid := (a + b) * 0.5
		var f := m * Transform3D(Basis.from_euler(Vector3(0, atan2(mid.x, mid.z), 0)), mid)
		var l := a.distance_to(b)
		props.box(f * Geo.at(0, 0.45, 0), Vector3(l, 0.9, 0.3), wall)
		for j in 5:
			props.box(f * Geo.at((j - 2) * l / 5.0, 1.0, 0), Vector3(0.22, 0.24, 0.32), wall)
		tower(m * Transform3D(Basis.IDENTITY, a), 0.36, 1.45, wall, roof, 0.95)
		if k == 7:
			props.box(f * Geo.at(0, 0.6, 0.05), Vector3(0.95, 1.35, 0.42), Geo.dim(wall, 1.1))
			props.box(f * Geo.at(0, 0.36, 0.28), Vector3(0.52, 0.75, 0.05), Color(1.0, 0.55, 0.20, 0.55))
			lamp(f * Vector3(0, 0.9, 0.9), 5.0, 1.8, 1.8)
	# 本丸
	var k := m * Geo.at(0, 0.42, -0.45)
	house(k * Geo.at(0, 0, 0, PI / 4), Vector3(1.9, 2.0, 1.7), Geo.dim(wall, 1.12), roof, 0.9)
	tower(k * Geo.at(0, 0, -0.75), 0.62, 4.1, Geo.dim(wall, 1.15), roof, 1.9)
	tower(k * Geo.at(-1.2, 0, 0.05), 0.44, 2.9, wall, roof, 1.4)
	tower(k * Geo.at(1.2, 0, 0.05), 0.44, 3.3, wall, roof, 1.4)
	var top := k * Vector3(0, 6.0, -0.75)
	props.rod(top, top + Vector3(0, 0.75, 0), 0.03, IRON)
	props.tri(top + Vector3(0, 0.75, 0), top + Vector3(0, 0.35, 0), top + Vector3(0.65, 0.55, 0), Color(0.6, 0.12, 0.10, 0.1))
	lamp(k * Vector3(0, 1.4, 1.5), 4.6, 1.8, 1.3)
	_houses(c, 26, 34.0, 60.0, PLASTER, [roof, RED, Color(0.24, 0.24, 0.30, 0), TILE], 0.7)
	for a in 7:
		var q := c + Vector2.from_angle(0.35 + a * TAU / 7.0) * Vector2(41, 32)
		if wet(q) > 6.0 and road(q) > 4.0:
			post(q, 1.1, 4.4, 1.5)


func _factory() -> void:
	var c := place("factory_town")
	var brick := Color(0.36, 0.20, 0.15, 0)
	# のこぎり屋根の工場
	for h in [[-14.0, 6.0, 3], [14.0, 12.0, 3]]:
		var m := on(c + Vector2(h[0], h[1]), PI / 4 if h[0] < 0 else -PI / 4)
		var n: int = h[2]
		props.box(m * Geo.at(0, 0.5, 0), Vector3(n * 0.95, 1.4, 1.7), brick)
		for k in n:
			var x0 := (k - n / 2.0) * 0.95
			var a := [Vector3(x0, 1.2, 0.85), Vector3(x0 + 0.95, 1.2, 0.85), Vector3(x0 + 0.95, 1.75, 0.85), Vector3(x0, 1.2, -0.85), Vector3(x0 + 0.95, 1.2, -0.85), Vector3(x0 + 0.95, 1.75, -0.85)]
			for i in 6:
				a[i] = m * a[i]
			props.tri(a[0], a[1], a[2], brick)
			props.tri(a[4], a[3], a[5], brick)
			props.quad(a[0], a[2], a[5], a[3], Color(0.20, 0.21, 0.24, 0))
			props.quad(a[1], a[4], a[5], a[2], Color(1.0, 0.62, 0.26, 0.45))
		for f in 4:
			var wide := n * 0.95 if f % 2 == 0 else 1.7
			for k in int(wide / 0.5):
				_pane(m * Geo.at(0, 0, 0, f * PI / 2) * Geo.at((k - (int(wide / 0.5) - 1) / 2.0) * 0.5, 0.62, (1.7 if f % 2 == 0 else n * 0.95) / 2), 0.26, 0.42)
	# 煙突。口の位置は island_shape.gd の CHIMNEYS と同じ
	for q in Shape.CHIMNEYS:
		var ground := {-15.0: -4.0, 2.0: -10.0, 19.0: -2.0}[q[0]] as float
		var m := on(c + Vector2(q[0], ground))
		var h: float = (ground - q[1]) / Shape.UNIT / cos(Shape.ELEV)
		props.lathe(m, [Vector2(0.52, -0.2), Vector2(0.48, 0.6), Vector2(0.34, h - 0.4), Vector2(0.42, h - 0.35), Vector2(0.42, h), Vector2(0.28, h)], 9, Geo.dim(brick, 1.15), Geo.dim(brick, 0.9))
		props.cyl(m * Geo.at(0, h - 0.12, 0), 0.29, 0.29, 0.05, 9, Color(1.0, 0.36, 0.10, 0.9))
		lamp(m * Vector3(0, h + 0.3, 0), 2.6, 0.9, 1.5, Color(1.0, 0.42, 0.14))
	# 歯車の看板と水の槽
	var g := on(c + Vector2(33, -8))
	props.cyl(g * Geo.at(0, 1.2, 0), 0.55, 0.55, 0.9, 9, Geo.dim(WOOD, 0.9))
	props.lathe(g * Geo.at(0, 2.1, 0), [Vector2(0.65, 0), Vector2(0, 0.4)], 9, IRON)
	for a in 4:
		props.rod(g * Vector3(sin(a * PI / 2) * 0.45, 0, cos(a * PI / 2) * 0.45), g * Vector3(sin(a * PI / 2) * 0.4, 1.2, cos(a * PI / 2) * 0.4), 0.05, IRON)
	_houses(c, 14, 32.0, 54.0, Color(0.42, 0.28, 0.21, 0), [Color(0.21, 0.21, 0.24, 0), Color(0.32, 0.20, 0.15, 0)], 0.75)
	for q in [[0, 22], [-34, 6], [30, 16], [-2, -24]]:
		post(c + Vector2(q[0], q[1]), 1.1, 4.8, 1.7)


func _market() -> void:
	var c := place("desert_market")
	var clay := Color(0.60, 0.46, 0.30, 0)
	var stripes := [Color(0.55, 0.14, 0.10, 0), Color(0.12, 0.30, 0.38, 0), Color(0.62, 0.42, 0.12, 0)]
	for i in 5:
		var q: Vector2 = [Vector2(-16, 2), Vector2(4, -8), Vector2(20, 5), Vector2(-3, 15), Vector2(-26, 17)][i]
		var m := on(c + q, r(0, 1))
		var s: float = [1.25, 1.6, 1.15, 1.0, 0.95][i]
		var n := 10
		for k in n:
			var a0 := TAU * k / n
			var a1 := TAU * (k + 1) / n
			var col: Color = stripes[i % 3] if k % 2 else Color(0.68, 0.62, 0.50, 0)
			var e0 := m * Vector3(sin(a0) * s, 0.75 * s, cos(a0) * s)
			var e1 := m * Vector3(sin(a1) * s, 0.75 * s, cos(a1) * s)
			props.tri(e0, e1, m * Vector3(0, 1.75 * s, 0), col)
			if k != 0 and k != 1:
				props.quad(m * Vector3(sin(a0) * s * 0.92, -0.1, cos(a0) * s * 0.92), m * Vector3(sin(a1) * s * 0.92, -0.1, cos(a1) * s * 0.92), e1, e0, Geo.dim(col, 0.8))
		var top := m * Vector3(0, 1.72 * s, 0)
		props.rod(top, top + Vector3(0, 0.5, 0), 0.025, IRON)
		props.tri(top + Vector3(0, 0.5, 0), top + Vector3(0, 0.22, 0), top + Vector3(0.42, 0.36, 0), stripes[(i + 1) % 3])
	for q in [[-30, -8, 1.0], [30, -10, 1.15], [36, 12, 0.85], [-14, -20, 0.95], [12, -25, 1.2]]:
		var m := on(c + Vector2(q[0], q[1]), PI / 4)
		var s: float = q[2]
		props.box(m * Geo.at(0, 0.55 * s, 0), Vector3(1.5, 1.4, 1.5) * s, Geo.dim(clay, r(0.85, 1.1)))
		props.lathe(m * Geo.at(0, 1.2 * s, 0), [Vector2(0.62 * s, 0), Vector2(0.56 * s, 0.32 * s), Vector2(0.3 * s, 0.6 * s), Vector2(0, 0.75 * s)], 10, Geo.dim(clay, 1.15))
		for f in 4:
			_pane(m * Geo.at(0, 0.6 * s, 0, f * PI / 2) * Geo.at(0.28 * s, 0, 0.75 * s), 0.2, 0.36)
	for q in [[6, 6], [-32, 6], [32, 0], [0, -18], [-14, 24]]:
		post(c + Vector2(q[0], q[1]), 1.15, 4.8, 1.8)
	var o := px(Shape.OASIS)
	for k in 8:
		var a := TAU * k / 8.0 + 0.3
		_palm(o + Vector2(cos(a) * 18.0, sin(a) * 15.0), r(1.4, 1.9))
	for q in [[-42, 0], [44, -4], [24, 22], [-22, -26]]:
		_palm(c + Vector2(q[0], q[1]), r(1.4, 1.9))


func _ruins() -> void:
	var c := place("forest_ruins")
	var pale := Color(0.50, 0.53, 0.52, 0)
	var m := on(c, PI / 4)
	for k in 3:
		props.box(m * Geo.at(0, k * 0.22, 0), Vector3(4.4 - k * 0.6, 0.24, 4.4 - k * 0.6), Geo.dim(pale, 0.75 + k * 0.08))
	for i in 12:
		var side := i / 3
		var a := Vector3(-1.4 + (i % 3) * 1.4, 0.55, -1.4)
		var p := Basis.from_euler(Vector3(0, side * PI / 2, 0)) * a
		var h: float = [2.6, 1.0, 2.3, 2.6, 2.6, 0.6, 1.6, 0.8, 2.6, 0.5, 1.8, 1.2][i]
		props.cyl(m * Transform3D(Basis.IDENTITY, p), 0.21, 0.18, h, 7, Geo.dim(pale, r(0.85, 1.1)))
		props.box(m * Geo.at(p.x, 0.6, p.z), Vector3(0.52, 0.14, 0.52), pale)
		if h > 2.2:
			props.box(m * Geo.at(p.x, 0.55 + h, p.z), Vector3(0.5, 0.16, 0.5), pale)
	props.box(m * Geo.at(1.4, 3.32, -0.7), Vector3(0.45, 0.26, 1.95), pale)
	# まんなかの石碑が、ほのかに光る
	props.box(m * Geo.at(0, 1.1, 0, 0.2, 0.05), Vector3(0.62, 1.25, 0.3), Geo.dim(pale, 0.8))
	_pane(m * Geo.at(0, 1.2, 0.16, 0.2, 0.05), 0.24, 0.7, Color(0.62, 0.80, 1.0, 0.7))
	lamp(m * Vector3(0.2, 1.5, 0.7), 4.6, 1.0, 1.3, Color(0.45, 0.66, 1.0))
	for q in [[-28, 8], [26, 12], [-20, -16], [30, -8], [6, 24]]:
		props.box(on(c + Vector2(q[0], q[1]), r(0, 2)) * Geo.at(0, 0.12, 0, 0, r(-0.3, 0.3), r(-0.3, 0.3)), Vector3(r(0.5, 0.9), 0.4, 0.45), Geo.dim(pale, r(0.7, 1.0)))
	for k in 7:
		var a := TAU * k / 7.0 + 0.2
		var p := c + Vector2(cos(a) * 42.0, sin(a) * 34.0)
		if road(p) > 9.0:
			_pine(p, r(1.1, 1.5))
	post(c + Vector2(-12, 25), 1.0, 4.2, 1.4)


func _isle_town() -> void:
	var c := place("far_isle")
	# 水の社
	var m := on(c + Vector2(-2, -7), 0.0)
	props.box(m * Geo.at(0, 0.1, 0), Vector3(2.6, 0.5, 2.0), Geo.dim(STONE, 0.9))
	for x in [-1.0, -0.35, 0.35, 1.0]:
		props.cyl(m * Geo.at(x, 0.35, 0.8), 0.11, 0.10, 1.0, 6, Color(0.62, 0.62, 0.62, 0))
	house(m * Geo.at(0, 0.35, -0.1), Vector3(1.9, 1.05, 1.2), Color(0.60, 0.60, 0.60, 0), Color(0.12, 0.30, 0.36, 0), 0.9, 0.9)
	props.box(m * Geo.at(0, 0.95, 0.60), Vector3(0.45, 0.8, 0.05), Color(1.0, 0.62, 0.26, 0.6))
	lamp(m * Vector3(0, 1.0, 1.5), 4.6, 1.7, 1.6)
	for q in [[-24, 8], [20, 8]]:
		house(on(c + Vector2(q[0], q[1]), PI / 4 if q[0] < 0 else -PI / 4), Vector3(1.2, 0.7, 1.0), Geo.dim(PLASTER, 0.85), Color(0.40, 0.30, 0.16, 0), 0.9)
	post(c + Vector2(4, 20), 0.9, 3.6, 1.3)
	for q in [[-34, -2], [-16, 20], [31, -4], [34, 4], [-10, -26], [15, -21], [16, 24]]:
		_palm(c + Vector2(q[0], q[1]), r(1.2, 1.6))


# --- 海の上 -------------------------------------------------------------------

func _sea_things() -> void:
	for c in [[0.965, 0.265], [0.985, 0.44], [0.03, 0.42], [0.018, 0.74], [0.22, 0.945], [0.70, 0.022], [0.76, 0.89], [0.155, 0.045]]:
		for k in 4:
			var p := px(c) + Vector2(r(-14, 14), r(-9, 9))
			props.ball(Transform3D(Basis.from_euler(Vector3(0, r(0, 3), 0)), flat(p, -0.1)), Vector3(r(0.3, 0.7), r(0.3, 0.9), r(0.3, 0.6)), 6, Geo.dim(ROCK, r(0.6, 0.9)))
	for route in world["sea_routes"]:
		var line := Shape.sea_curve(place(route[0]), place(route[1]))
		for i in range(1, line.size(), 2):
			if shore((line[i] + line[i - 1]) / 2.0) < -9.0:
				var a := flat(line[i - 1], 0.04)
				var b := flat(line[i], 0.04)
				var side := (b - a).cross(Vector3.UP).normalized() * 0.07
				props.quad(a + side, b + side, b - side, a - side, Color(0.60, 0.72, 0.76, 0.16))
				props.quad(a - side, b - side, b + side, a + side, Color(0.60, 0.72, 0.76, 0.16))
		ship(flat(line[line.size() / 2] + Vector2(6, 15), 0.0), PI / 2 - 0.2, 1.0, true)
