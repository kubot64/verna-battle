extends Node2D
## 島の地形を一度だけ細かく描く（SubViewport の中に置き、できた絵を地図に貼る）。
## 外部の画像は使わず、すべて図形で描く。乱数の種を決めているので、毎回同じ絵になる。
## 座標は地図の大きさ（world.json の size）の px。ART_SCALE 倍の大きさで描いて、拡大してもぼやけにくくする。

const ART_SCALE := 1.6

## 島の形（地図の大きさに対する割合）。手で置いた点を滑らかにつなぎ、細かいギザギザを足す
const COAST := [
	[0.14, 0.10], [0.28, 0.04], [0.44, 0.06], [0.56, 0.03], [0.72, 0.07], [0.86, 0.15],
	[0.93, 0.30], [0.88, 0.40], [0.95, 0.52], [0.91, 0.66], [0.82, 0.74], [0.74, 0.86],
	[0.60, 0.90], [0.52, 0.95], [0.42, 0.92], [0.30, 0.95], [0.20, 0.86], [0.08, 0.76],
	[0.05, 0.60], [0.10, 0.48], [0.04, 0.34], [0.08, 0.20],
]
## 離れ小島の形（中心からの割合）
const ISLE := [[-0.05, -0.01], [-0.02, -0.035], [0.03, -0.03], [0.055, 0.0], [0.03, 0.03], [-0.03, 0.03]]
## 西の砂漠
const DESERT := [[0.06, 0.49], [0.18, 0.45], [0.29, 0.51], [0.27, 0.66], [0.15, 0.73], [0.06, 0.65]]
## 山脈が連なる帯（中心の点の列と幅）
const RANGE := [[0.20, 0.24], [0.26, 0.17], [0.34, 0.14], [0.44, 0.16], [0.53, 0.13], [0.62, 0.11], [0.70, 0.15]]
## 森（中心と半径）
const FORESTS := [[0.74, 0.34, 0.085], [0.80, 0.43, 0.05], [0.30, 0.38, 0.065], [0.85, 0.23, 0.05], [0.65, 0.72, 0.055], [0.42, 0.66, 0.035], [0.25, 0.8, 0.04], [0.66, 0.57, 0.04], [0.36, 0.53, 0.03], [0.53, 0.78, 0.03]]
const LAKE := [0.62, 0.24, 0.05]
## 北の山のふもとから湖へ流れ込む沢（2本）
const STREAMS := [
	[[0.665, 0.150], [0.660, 0.175], [0.645, 0.195], [0.632, 0.212]],
	[[0.545, 0.165], [0.556, 0.185], [0.572, 0.205], [0.585, 0.222]],
]
## 湖から出て、低い土地を通って南の海へ注ぐ川（下流ほど太い）
const RIVER := [[0.62, 0.28], [0.645, 0.34], [0.635, 0.40], [0.60, 0.46], [0.59, 0.53], [0.585, 0.62], [0.555, 0.70], [0.55, 0.78], [0.565, 0.86], [0.58, 0.93]]

const DEEP := Color(0.09, 0.17, 0.27)
const SHALLOW := Color(0.2, 0.42, 0.5)
const LAND_LOW := Color(0.42, 0.5, 0.33)
const LAND_MID := Color(0.47, 0.53, 0.35)
const LAND_HIGH := Color(0.52, 0.54, 0.38)
const SAND := Color(0.76, 0.66, 0.44)
const SAND_DARK := Color(0.6, 0.5, 0.31)
const BEACH := Color(0.82, 0.76, 0.56)
const WATER := Color(0.22, 0.42, 0.55)
const ROCK_LIGHT := Color(0.66, 0.63, 0.57)
const ROCK_DARK := Color(0.36, 0.35, 0.33)
const SNOW := Color(0.94, 0.95, 0.97)
const TREE_DARK := Color(0.16, 0.28, 0.17)
const TREE := Color(0.22, 0.38, 0.22)
const TREE_LIGHT := Color(0.33, 0.5, 0.3)
const ROAD := Color(0.35, 0.24, 0.13, 0.9)

var world: Dictionary = {}
var world_size := Vector2(880, 1180)
## 海岸のすぐ外の点（地図の上で波がきらめく所）。描いたあとに world_map が使う
var glints: Array = []
var _rng := RandomNumberGenerator.new()


## 町や湖のそばか（そこには山や木を置かない）
func _near_place(at: Vector2, r: float) -> bool:
	for p in world.get("places", []):
		if at.distance_to(_px(p["pos"])) < r:
			return true
	return at.distance_to(_px(LAKE)) < float(LAKE[2]) * world_size.x + 22.0


func _px(v) -> Vector2:
	return Vector2(float(v[0]) * world_size.x, float(v[1]) * world_size.y)


## 点の列を滑らかにつなぐ（閉じた形）
func _smooth(points: Array, steps: int, closed := true) -> PackedVector2Array:
	var out := PackedVector2Array()
	var n := points.size()
	var last := n if closed else n - 1
	for i in last:
		var p0: Vector2 = points[(i - 1 + n) % n] if closed or i > 0 else points[0]
		var p1: Vector2 = points[i]
		var p2: Vector2 = points[(i + 1) % n]
		var p3: Vector2 = points[(i + 2) % n] if closed or i + 2 < n else points[n - 1]
		for t in steps:
			out.append(_catmull(p0, p1, p2, p3, float(t) / steps))
	if not closed:
		out.append(points[n - 1])
	return out


static func _catmull(p0: Vector2, p1: Vector2, p2: Vector2, p3: Vector2, t: float) -> Vector2:
	var t2 := t * t
	var t3 := t2 * t
	return 0.5 * ((2.0 * p1) + (-p0 + p2) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2 + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3)


## 海岸線にギザギザを足す（外向きの向きに、細かい波の和と乱数でずらす）
func _rough(poly: PackedVector2Array, amount: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	var n := poly.size()
	for i in n:
		var a := poly[(i - 1 + n) % n]
		var b := poly[(i + 1) % n]
		var normal := (b - a).orthogonal().normalized()
		var d := sin(i * 0.9) * 0.45 + sin(i * 0.23 + 1.3) * 0.8 + _rng.randf_range(-0.6, 0.6)
		out.append(poly[i] + normal * d * amount)
	return out


func _coast() -> PackedVector2Array:
	var pts: Array = []
	for c in COAST:
		pts.append(_px(c))
	return _rough(_smooth(pts, 14), 5.0)


func _isle(p: Dictionary) -> PackedVector2Array:
	var pts: Array = []
	for d in ISLE:
		pts.append(_px([float(p["pos"][0]) + float(d[0]), float(p["pos"][1]) + float(d[1]) * world_size.x / world_size.y]))
	return _rough(_smooth(pts, 10), 3.0)


## 形を内側・外側に広げたもの（複数に割れることがある）
func _offset(poly: PackedVector2Array, delta: float) -> Array:
	return Geometry2D.offset_polygon(poly, delta, Geometry2D.JOIN_ROUND)


func _fill(polys: Array, color: Color) -> void:
	for p in polys:
		if p.size() >= 3:
			draw_colored_polygon(p, color)


func _draw() -> void:
	_rng.seed = 20261222
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(ART_SCALE, ART_SCALE))
	var coast := _coast()
	var lands: Array = [coast]
	for p in world.get("places", []):
		if p.get("kind", "") == "isle":
			lands.append(_isle(p))

	# 海: 深い所から浅瀬へ、陸に近いほど明るく
	draw_rect(Rect2(Vector2.ZERO, world_size), DEEP)
	for i in 60:
		var at := Vector2(_rng.randf() * world_size.x, _rng.randf() * world_size.y)
		draw_circle(at, _rng.randf_range(40, 120), Color(0.12, 0.22, 0.33, 0.25))
	var bands := [[70.0, 0.18], [48.0, 0.28], [30.0, 0.42], [16.0, 0.6], [7.0, 0.8]]
	for band in bands:
		for land in lands:
			_fill(_offset(land, band[0]), DEEP.lerp(SHALLOW, band[1]))
	# 波打ち際の白い泡
	for land in lands:
		for ring in _offset(land, 3.0):
			var closed: PackedVector2Array = ring.duplicate()
			closed.append(ring[0])
			draw_polyline(closed, Color(0.9, 0.95, 1.0, 0.55), 2.2, true)
		for ring in _offset(land, 11.0):
			var dashed: PackedVector2Array = ring
			for k in range(0, dashed.size() - 3, 6):
				draw_line(dashed[k], dashed[k + 2], Color(0.85, 0.93, 1.0, 0.22), 1.5, true)

	glints.clear()
	for land in lands:
		for ring in _offset(land, 24.0):
			for k in range(0, ring.size(), 5):
				glints.append([ring[k] + Vector2(_rng.randf_range(-8, 8), _rng.randf_range(-8, 8)), _rng.randf() * TAU])
	# 陸: 砂浜 → 低地 → 内陸ほど少し明るく（高さの感じ）
	for land in lands:
		draw_colored_polygon(land, BEACH)
		_fill(_offset(land, -5.0), LAND_LOW)
		for k in range(1, 9):
			_fill(_offset(land, -5.0 - k * 14.0), LAND_LOW.lerp(LAND_HIGH, k / 8.0))
	# 草地のむら
	for i in 900:
		var at := Vector2(_rng.randf() * world_size.x, _rng.randf() * world_size.y)
		if not Geometry2D.is_point_in_polygon(at, coast):
			continue
		var c := LAND_MID.darkened(0.12) if _rng.randf() < 0.5 else LAND_HIGH.lightened(0.08)
		draw_circle(at, _rng.randf_range(4, 14), Color(c, 0.18))

	_draw_desert()
	_draw_river_and_lake()
	_draw_ground_detail(coast)
	_draw_roads()
	_draw_mountains()
	_draw_forests(coast)
	# 紙の粒（古地図の手ざわり）
	for i in 7000:
		var at := Vector2(_rng.randf() * world_size.x, _rng.randf() * world_size.y)
		var light := _rng.randf() < 0.5
		draw_rect(Rect2(at, Vector2(1.2, 1.2)), Color(1, 0.95, 0.85, 0.05) if light else Color(0, 0, 0, 0.06))
	# 全体を少し黄ばませる
	draw_rect(Rect2(Vector2.ZERO, world_size), Color(0.95, 0.85, 0.6, 0.07))


func _draw_desert() -> void:
	var pts: Array = []
	for d in DESERT:
		pts.append(_px(d))
	var desert := _rough(_smooth(pts, 10), 6.0)
	_fill(_offset(desert, 6.0), Color(SAND, 0.45))
	draw_colored_polygon(desert, SAND)
	_fill(_offset(desert, -22.0), SAND.lightened(0.06))
	# 砂紋（風で並んだ波線）と砂丘の影
	for i in 70:
		var at := _px([_rng.randf_range(0.08, 0.27), _rng.randf_range(0.48, 0.7)])
		if not Geometry2D.is_point_in_polygon(at, desert):
			continue
		var w := _rng.randf_range(10, 22)
		draw_arc(at, w, PI * 1.12, PI * 1.88, 10, SAND_DARK, 1.4, true)
		draw_arc(at + Vector2(0, 2.5), w, PI * 1.2, PI * 1.8, 10, Color(1, 0.95, 0.8, 0.5), 1.0, true)
	# 岩のかけら
	for i in 14:
		var at := _px([_rng.randf_range(0.08, 0.26), _rng.randf_range(0.5, 0.68)])
		if Geometry2D.is_point_in_polygon(at, desert):
			draw_circle(at + Vector2(2, 2), 3.5, Color(0, 0, 0, 0.2))
			draw_circle(at, 3.0, SAND_DARK.darkened(0.2))


## 川を1本描く（w0 → w1 へ太くなる）
func _draw_stream(points: Array, w0: float, w1: float) -> void:
	var pts: Array = []
	for r in points:
		pts.append(_px(r))
	var line := _smooth(pts, 8, false)
	var n := line.size()
	for pass_i in 2:
		for i in n - 1:
			var w := lerpf(w0, w1, float(i) / (n - 1))
			if pass_i == 0:
				draw_line(line[i], line[i + 1], WATER.darkened(0.25), w + 2.5, true)
			else:
				draw_line(line[i], line[i + 1], WATER, w, true)
	for i in range(0, n - 1, 2):
		draw_line(line[i], line[i + 1], Color(0.7, 0.85, 0.95, 0.35), 1.2, true)


## 山 → 沢 → 湖 → 川 → 海 の順に流れる
func _draw_river_and_lake() -> void:
	for st in STREAMS:
		_draw_stream(st, 1.2, 3.2)
	_draw_stream(RIVER, 4.0, 10.0)
	# 湖: 岸の色 → 水 → 中ほど深く、光の映り込み
	var c := _px(LAKE)
	var r: float = float(LAKE[2]) * world_size.x
	var lake: Array = []
	for k in 16:
		var a := TAU * k / 16.0
		lake.append(c + Vector2(cos(a) * r * (1.0 + 0.12 * sin(k * 2.1)), sin(a) * r * 0.82 * (1.0 + 0.1 * cos(k * 1.7))))
	var shape := _smooth(lake, 6)
	_fill(_offset(shape, 5.0), BEACH.darkened(0.1))
	draw_colored_polygon(shape, WATER)
	_fill(_offset(shape, -10.0), WATER.darkened(0.15))
	draw_arc(c + Vector2(-r * 0.3, -r * 0.3), r * 0.35, PI * 1.1, PI * 1.6, 10, Color(1, 1, 1, 0.35), 2.0, true)


## 草の房と一本木（平地の手ざわり）と、町のまわりの畑
func _draw_ground_detail(coast: PackedVector2Array) -> void:
	for i in 1400:
		var at := Vector2(_rng.randf() * world_size.x, _rng.randf() * world_size.y)
		if not Geometry2D.is_point_in_polygon(at, coast) or _near_place(at, 26.0):
			continue
		var c := Color(0.3, 0.38, 0.22, 0.45) if _rng.randf() < 0.6 else Color(0.62, 0.66, 0.45, 0.4)
		for k in 3:
			var dx := (k - 1) * 1.6
			draw_line(at + Vector2(dx, 0), at + Vector2(dx * 1.8, -3.0 - (1 - absf(k - 1)) * 1.5), c, 0.9, true)
	# 畑: 町のまわりに、向きの違う四角い区画と畝の線
	for id in ["capital", "verna", "factory_town", "mine_village"]:
		var p := _place(id)
		if p.is_empty():
			continue
		var center := _px(p["pos"])
		for n in 7:
			var a := _rng.randf() * TAU
			var at := center + Vector2(cos(a), sin(a)) * _rng.randf_range(34, 70)
			if not Geometry2D.is_point_in_polygon(at, coast) or _near_place(at, 28.0):
				continue
			var ang := _rng.randf_range(-0.5, 0.5)
			var size := Vector2(_rng.randf_range(16, 26), _rng.randf_range(11, 17))
			draw_set_transform(at * ART_SCALE, ang, Vector2(ART_SCALE, ART_SCALE))
			var col: Color = [Color(0.62, 0.6, 0.34), Color(0.5, 0.56, 0.3), Color(0.6, 0.5, 0.32)][n % 3]
			draw_rect(Rect2(-size / 2.0, size), col)
			for k in range(1, int(size.y / 3.0)):
				var y := -size.y / 2.0 + k * 3.0
				draw_line(Vector2(-size.x / 2.0, y), Vector2(size.x / 2.0, y), col.darkened(0.2), 0.7)
			draw_rect(Rect2(-size / 2.0, size), Color(0.3, 0.26, 0.15, 0.5), false, 0.8)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2(ART_SCALE, ART_SCALE))
	# 一本木
	for i in 120:
		var at := Vector2(_rng.randf() * world_size.x, _rng.randf() * world_size.y)
		if not Geometry2D.is_point_in_polygon(at, coast) or _near_place(at, 30.0):
			continue
		var r := _rng.randf_range(3.5, 5.5)
		draw_circle(at + Vector2(2, 2.5), r, Color(0, 0, 0, 0.2))
		draw_circle(at, r, TREE)
		draw_circle(at + Vector2(-1, -1.2), r * 0.45, TREE_LIGHT)


## 道の形（少し曲がった線）。駒が歩く道筋にも使う。from → to の向きで曲がり方が決まる
static func road_curve(from: Vector2, to: Vector2) -> PackedVector2Array:
	var mid := (from + to) / 2.0 + (to - from).orthogonal().normalized() * (from.distance_to(to) * 0.08)
	var pts := PackedVector2Array()
	var steps := maxi(int(from.distance_to(to) / 7.0), 2)
	for t in steps + 1:
		var u := float(t) / steps
		pts.append(from.lerp(mid, u).lerp(mid.lerp(to, u), u))
	return pts


## 船の航路の形（南へふくらむ）
static func sea_curve(from: Vector2, to: Vector2) -> PackedVector2Array:
	var mid := (from + to) / 2.0 + Vector2(-20, 110)
	var pts := PackedVector2Array()
	for t in 31:
		var u := t / 30.0
		pts.append(from.lerp(mid, u).lerp(mid.lerp(to, u), u))
	return pts


func _draw_roads() -> void:
	for r in world.get("roads", []):
		var a := _place(r[0])
		var b := _place(r[1])
		if a.is_empty() or b.is_empty():
			continue
		var from := _px(a["pos"])
		var to := _px(b["pos"])
		var pts := road_curve(from, to)
		draw_polyline(pts, Color(0.78, 0.72, 0.5, 0.55), 4.0, true)
		for k in range(1, pts.size() - 1):
			draw_circle(pts[k], 1.3, ROAD)
	# 船の航路（海の上の点線と小さな船）
	for r in world.get("sea_routes", []):
		var a := _place(r[0])
		var b := _place(r[1])
		if a.is_empty() or b.is_empty():
			continue
		var from := _px(a["pos"])
		var to := _px(b["pos"])
		var pts := sea_curve(from, to)
		for t in range(1, pts.size()):
			if t % 2 == 1:
				draw_line(pts[t - 1], pts[t], Color(0.85, 0.93, 1.0, 0.7), 2.0, true)
		var ship := pts[pts.size() / 2] + Vector2(0, 14)
		draw_colored_polygon(PackedVector2Array([ship + Vector2(-11, 0), ship + Vector2(11, 0), ship + Vector2(7, 6), ship + Vector2(-7, 6)]), Color(0.45, 0.3, 0.18))
		draw_line(ship, ship + Vector2(0, -16), Color(0.3, 0.2, 0.12), 1.5)
		draw_colored_polygon(PackedVector2Array([ship + Vector2(1, -15), ship + Vector2(10, -4), ship + Vector2(1, -3)]), Color(0.95, 0.93, 0.85))


func _place(id: String) -> Dictionary:
	for p in world.get("places", []):
		if p["id"] == id:
			return p
	return {}


## 山脈: 帯に沿って山を並べ、奥（上）から手前へ描いて重ねる。光は左上から
func _draw_mountains() -> void:
	var line: Array = []
	for r in RANGE:
		line.append(_px(r))
	var spine := _smooth(line, 6, false)
	var peaks: Array = []
	for i in spine.size():
		for k in 2:
			var at: Vector2 = spine[i] + Vector2(_rng.randf_range(-18, 18), _rng.randf_range(-26, 30))
			if _near_place(at, 46.0):
				continue
			peaks.append([at, _rng.randf_range(16, 30)])
	# 沢の出どころの山（沢の始まりが山のふもとに来るように）
	for st in STREAMS:
		var head := _px(st[0])
		peaks.append([head + Vector2(-10, -4), 24.0])
		peaks.append([head + Vector2(14, -10), 27.0])
	peaks.sort_custom(func(a, b): return a[0].y < b[0].y)
	for pk in peaks:
		var at: Vector2 = pk[0]
		var h: float = pk[1]
		var w := h * 1.25
		var top := at + Vector2(_rng.randf_range(-3, 3), -h)
		var left := at + Vector2(-w, 0)
		var right := at + Vector2(w, 0)
		var foot := at + Vector2(0, h * 0.15)
		# 影
		draw_colored_polygon(PackedVector2Array([left + Vector2(6, 4), top + Vector2(10, 6), right + Vector2(14, 4), foot + Vector2(8, 6)]), Color(0, 0, 0, 0.18))
		# 日の当たる左の斜面と、陰の右の斜面
		draw_colored_polygon(PackedVector2Array([left, top, foot]), ROCK_LIGHT)
		draw_colored_polygon(PackedVector2Array([top, right, foot]), ROCK_DARK)
		# 雪（高い山だけ）
		if h > 21:
			var s := 0.32
			draw_colored_polygon(PackedVector2Array([top, top.lerp(left, s), top.lerp(foot, s * 0.9) + Vector2(-2, 2), top.lerp(right, s * 0.8)]), SNOW)
			draw_colored_polygon(PackedVector2Array([top, top.lerp(foot, s * 0.9) + Vector2(-2, 2), top.lerp(right, s * 0.8)]), SNOW.darkened(0.18))
		# 稜線
		draw_line(top, foot, Color(0.25, 0.24, 0.22, 0.6), 1.2, true)
		draw_line(left, top, Color(0.2, 0.2, 0.18, 0.5), 1.0, true)
		draw_line(top, right, Color(0.2, 0.2, 0.18, 0.5), 1.0, true)


## 森: 木を重ねて描く（上から下へ。影 → 濃い葉 → 葉 → 光）
func _draw_forests(coast: PackedVector2Array) -> void:
	var trees: Array = []
	for fo in FORESTS:
		var center := _px(fo)
		var r: float = float(fo[2]) * world_size.x
		var count := int(r * r / 70.0)
		for i in count:
			var a := _rng.randf() * TAU
			var d := sqrt(_rng.randf()) * r
			var at := center + Vector2(cos(a) * d, sin(a) * d * 0.85)
			if Geometry2D.is_point_in_polygon(at, coast) and not _near_place(at, 30.0):
				trees.append([at, _rng.randf_range(6.5, 10.0)])
	trees.sort_custom(func(a, b): return a[0].y < b[0].y)
	for t in trees:
		var at: Vector2 = t[0]
		var s: float = t[1]
		draw_circle(at + Vector2(3, 4), s, Color(0, 0, 0, 0.22))
		draw_circle(at, s, TREE_DARK)
		draw_circle(at + Vector2(-1, -1.5), s * 0.82, TREE)
		draw_circle(at + Vector2(-s * 0.3, -s * 0.35), s * 0.4, TREE_LIGHT)
