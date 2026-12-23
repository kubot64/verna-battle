extends Node2D
## 島の地形を一度だけ細かく描く（SubViewport の中に置き、できた絵を地図に貼る）。
## 外部の画像は使わない。地面と海は island_ground.gdshader が1枚で描き、
## その上に、道・橋・畑・山・木・家並みを図形で重ねる。乱数の種を決めているので、毎回同じ絵になる。
## 座標は地図の大きさ（world.json の size）の px。ART_SCALE 倍の大きさで描いて、拡大してもぼやけにくくする。

const ART_SCALE := 1.6
const GROUND := preload("res://scenes/map/island_ground.gdshader")

## 島の形（地図の大きさに対する割合）。入り江と岬を手で置き、滑らかにつなぐ（細かいギザギザは地面の絵で付く）
const COAST := [
	[0.13, 0.12], [0.20, 0.065], [0.28, 0.05], [0.33, 0.075], [0.40, 0.058], [0.47, 0.035], [0.55, 0.045], [0.60, 0.072],
	[0.68, 0.045], [0.77, 0.07], [0.80, 0.115], [0.88, 0.14], [0.93, 0.21], [0.895, 0.27], [0.955, 0.33], [0.93, 0.39],
	[0.86, 0.41], [0.885, 0.46], [0.945, 0.50], [0.955, 0.57], [0.905, 0.62], [0.90, 0.69], [0.83, 0.735], [0.80, 0.80],
	[0.73, 0.815], [0.715, 0.87], [0.65, 0.885], [0.61, 0.925], [0.545, 0.94], [0.50, 0.932], [0.465, 0.917], [0.43, 0.935],
	[0.37, 0.958], [0.30, 0.94], [0.27, 0.895], [0.20, 0.88], [0.15, 0.82], [0.075, 0.78], [0.085, 0.72], [0.04, 0.66],
	[0.045, 0.58], [0.075, 0.52], [0.055, 0.46], [0.105, 0.41], [0.06, 0.36], [0.035, 0.29], [0.08, 0.23], [0.07, 0.17],
]
## 離れ小島の形（中心からの割合）
const ISLE := [[-0.055, -0.005], [-0.02, -0.04], [0.025, -0.03], [0.055, -0.005], [0.03, 0.035], [-0.01, 0.028], [-0.035, 0.038]]
## 西の砂漠（中心と半径）
const DESERT := [0.165, 0.59, 0.125, 0.132]
## 山脈が連なる帯（中心の点の列）
const RANGE := [[0.17, 0.26], [0.22, 0.20], [0.29, 0.155], [0.38, 0.165], [0.46, 0.16], [0.54, 0.125], [0.63, 0.115], [0.72, 0.15]]
## 森（中心と半径。横長・縦長の割合）
const FORESTS := [
	[0.745, 0.33, 0.115, 0.95], [0.80, 0.44, 0.045, 0.8], [0.27, 0.37, 0.095, 0.8], [0.84, 0.215, 0.055, 1.0],
	[0.69, 0.71, 0.075, 0.75], [0.40, 0.63, 0.045, 1.1], [0.25, 0.81, 0.06, 0.7], [0.68, 0.565, 0.045, 0.8],
	[0.355, 0.54, 0.03, 0.8], [0.49, 0.77, 0.032, 1.0], [0.15, 0.40, 0.035, 0.9], [0.49, 0.245, 0.04, 0.7],
]
const LAKE := [0.62, 0.235, 0.044]
## 砂漠の泉（交易市のそば）
const OASIS := [0.148, 0.640, 0.012]
## 北の山のふもとから湖へ流れ込む沢（2本）
const STREAMS := [
	[[0.690, 0.150], [0.675, 0.172], [0.660, 0.190], [0.645, 0.215]],
	[[0.545, 0.160], [0.560, 0.180], [0.570, 0.200], [0.595, 0.222]],
]
## 湖から出て、低い土地をうねって南の海へ注ぐ川（下流ほど太い）
const RIVER := [
	[0.625, 0.255], [0.632, 0.285], [0.652, 0.318], [0.642, 0.360], [0.606, 0.392], [0.610, 0.440], [0.584, 0.482], [0.598, 0.532],
	[0.568, 0.582], [0.588, 0.640], [0.556, 0.690], [0.566, 0.742], [0.540, 0.790], [0.562, 0.842], [0.572, 0.890], [0.582, 0.950],
]

const SAND_DARK := Color(0.6, 0.5, 0.31)
const ROCK_LIGHT := Color(0.74, 0.70, 0.62)
const ROCK_DARK := Color(0.33, 0.33, 0.36)
const SNOW := Color(0.96, 0.97, 0.98)
const LEAVES := [Color(0.22, 0.38, 0.21), Color(0.27, 0.42, 0.21), Color(0.33, 0.44, 0.20), Color(0.19, 0.35, 0.25)]
const PINE := [Color(0.16, 0.32, 0.25), Color(0.20, 0.36, 0.26)]
const ROAD := Color(0.35, 0.24, 0.13, 0.9)
const INK := Color(0.22, 0.17, 0.12)

var world: Dictionary = {}
var world_size := Vector2(880, 1180)
## 海岸のすぐ外の点（地図の上で波がきらめく所）。描いたあとに world_map が使う
var glints: Array = []
var _rng := RandomNumberGenerator.new()
var _coast := PackedVector2Array()
var _isles: Array = []
## 川の中心線（x, y, 半径）と、道の点（木や山や畑を置かない所）
var _river: PackedVector3Array = PackedVector3Array()
var _road_pts := PackedVector2Array()


func _ready() -> void:
	_build_shapes()
	# 地面と海（この下の図形より先に描く）
	var mat := ShaderMaterial.new()
	mat.shader = GROUND
	mat.set_shader_parameter("world_size", world_size)
	mat.set_shader_parameter("coast", _coast)
	mat.set_shader_parameter("coast_n", _coast.size())
	mat.set_shader_parameter("isle", _isles[0] if not _isles.is_empty() else PackedVector2Array([Vector2(-900, -900), Vector2(-901, -900), Vector2(-900, -901)]))
	mat.set_shader_parameter("isle_n", _isles[0].size() if not _isles.is_empty() else 3)
	var water := PackedVector4Array()
	for line in [_stream_line(STREAMS[0], 0.7, 1.8), _stream_line(STREAMS[1], 0.7, 1.8), _river]:
		for i in line.size():
			water.append(Vector4(line[i].x, line[i].y, line[i].z, 1.0 if i < line.size() - 1 else 0.0))
	# 湖は、ずらした円を重ねた形
	var lake := _px(LAKE)
	var lr: float = float(LAKE[2]) * world_size.x
	for c in [[0.0, 0.0, 0.86], [-0.55, 0.12, 0.6], [0.55, -0.12, 0.64], [0.2, 0.4, 0.55]]:
		water.append(Vector4(lake.x + c[0] * lr, lake.y + c[1] * lr, c[2] * lr, 0.0))
	var spring := _px(OASIS)
	water.append(Vector4(spring.x, spring.y, float(OASIS[2]) * world_size.x, 0.0))
	mat.set_shader_parameter("water", water)
	mat.set_shader_parameter("water_n", water.size())
	var spine := PackedVector2Array()
	for r in RANGE:
		spine.append(_px(r))
	mat.set_shader_parameter("range_line", spine)
	mat.set_shader_parameter("range_n", spine.size())
	mat.set_shader_parameter("desert", Vector4(DESERT[0] * world_size.x, DESERT[1] * world_size.y, DESERT[2] * world_size.x, DESERT[3] * world_size.y))
	# 下敷き: 地面の絵が描けない端末でも、海と島の形は見えるように
	var sea := ColorRect.new()
	sea.color = Color(0.09, 0.17, 0.27)
	sea.size = world_size * ART_SCALE
	sea.show_behind_parent = true
	add_child(sea)
	for land in [_coast] + _isles:
		var plain := Polygon2D.new()
		plain.polygon = land
		plain.color = Color(0.47, 0.53, 0.35)
		plain.scale = Vector2(ART_SCALE, ART_SCALE)
		plain.show_behind_parent = true
		add_child(plain)
	var ground := ColorRect.new()
	ground.material = mat
	ground.size = world_size * ART_SCALE
	ground.show_behind_parent = true
	add_child(ground)


func _build_shapes() -> void:
	var pts: Array = []
	for c in COAST:
		pts.append(_px(c))
	_coast = _smooth(pts, 3)
	_isles.clear()
	for p in world.get("places", []):
		if p.get("kind", "") == "isle":
			var isle: Array = []
			for d in ISLE:
				isle.append(_px(p["pos"]) + Vector2(float(d[0]), float(d[1])) * world_size.x)
			_isles.append(_smooth(isle, 5))
	_river = _stream_line(RIVER, 2.2, 6.5)
	_road_pts = PackedVector2Array()
	for r in world.get("roads", []):
		var a := _place(r[0])
		var b := _place(r[1])
		if not a.is_empty() and not b.is_empty():
			_road_pts.append_array(road_curve(_px(a["pos"]), _px(b["pos"])))


## 川の点を滑らかにつなぎ、下流へ太くする
func _stream_line(points: Array, r0: float, r1: float) -> PackedVector3Array:
	var pts: Array = []
	for r in points:
		pts.append(_px(r))
	var line := _smooth(pts, 3, false)
	var out := PackedVector3Array()
	for i in line.size():
		out.append(Vector3(line[i].x, line[i].y, lerpf(r0, r1, float(i) / (line.size() - 1))))
	return out


## 町のそばか（そこには山や木を置かない）
func _near_place(at: Vector2, r: float) -> bool:
	for p in world.get("places", []):
		if at.distance_to(_px(p["pos"])) < r:
			return true
	return false


func _near_water(at: Vector2, r: float) -> bool:
	if at.distance_to(_px(LAKE)) < float(LAKE[2]) * world_size.x * 1.25 + r or at.distance_to(_px(OASIS)) < 9.0 + r:
		return true
	for v in _river:
		if at.distance_to(Vector2(v.x, v.y)) < v.z + r:
			return true
	for st in STREAMS:
		for v in st:
			if at.distance_to(_px(v)) < 8.0 + r:
				return true
	return false


func _near_road(at: Vector2, r: float) -> bool:
	for v in _road_pts:
		if at.distance_squared_to(v) < r * r:
			return true
	return false


## 陸の上で、海岸から margin 以上離れているか
func _on_land(at: Vector2, margin: float) -> bool:
	if not Geometry2D.is_point_in_polygon(at, _coast):
		return false
	for i in _coast.size():
		if at.distance_to(Geometry2D.get_closest_point_to_segment(at, _coast[i], _coast[(i + 1) % _coast.size()])) < margin:
			return false
	return true


func _desert_depth(at: Vector2) -> float:
	return 1.0 - ((at / world_size - Vector2(DESERT[0], DESERT[1])) / Vector2(DESERT[2], DESERT[3])).length()


func _range_dist(at: Vector2) -> float:
	var best := 1e9
	for i in RANGE.size() - 1:
		best = minf(best, at.distance_to(Geometry2D.get_closest_point_to_segment(at, _px(RANGE[i]), _px(RANGE[i + 1]))))
	return best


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


func _draw() -> void:
	_rng.seed = 20261222
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(ART_SCALE, ART_SCALE))
	glints.clear()
	for land in [_coast] + _isles:
		for ring in Geometry2D.offset_polygon(land, 30.0, Geometry2D.JOIN_ROUND):
			for k in range(0, ring.size(), 2):
				glints.append([ring[k] + Vector2(_rng.randf_range(-12, 12), _rng.randf_range(-12, 12)), _rng.randf() * TAU])
	_draw_sea_rocks()
	_draw_fields()
	_draw_grass()
	_draw_roads()
	_draw_sea_routes()
	_draw_harbor()
	# 山・木・家は、奥（上）から手前へ重ねる
	var things: Array = []
	_collect_mountains(things)
	_collect_trees(things)
	_collect_houses(things)
	things.sort_custom(func(a, b): return a[0].y < b[0].y)
	for t in things:
		match t[1]:
			"peak":
				_draw_peak(t[0], t[2], t[3])
			"tree":
				_draw_tree(t[0], t[2], t[3])
			"pine":
				_draw_pine(t[0], t[2], t[3])
			"palm":
				_draw_palm(t[0], t[2])
			"house":
				_draw_house(t[0], t[2], t[3])


## 沖に出た岩
func _draw_sea_rocks() -> void:
	for c in [[0.965, 0.265], [0.985, 0.44], [0.03, 0.42], [0.018, 0.74], [0.22, 0.935], [0.70, 0.022], [0.76, 0.89], [0.155, 0.045]]:
		for k in 3:
			var at := _px(c) + Vector2(_rng.randf_range(-13, 13), _rng.randf_range(-9, 9))
			var r := _rng.randf_range(3.5, 7.0)
			draw_set_transform((at + Vector2(0, r * 0.55)) * ART_SCALE, 0.0, Vector2(ART_SCALE, ART_SCALE * 0.42))
			draw_circle(Vector2.ZERO, r * 1.55, Color(0.80, 0.93, 0.93, 0.5))
			draw_circle(Vector2.ZERO, r * 1.2, Color(0.13, 0.27, 0.38, 0.8))
			draw_set_transform(Vector2.ZERO, 0.0, Vector2(ART_SCALE, ART_SCALE))
			draw_colored_polygon(PackedVector2Array([at + Vector2(-r, r * 0.5), at + Vector2(-r * 0.4, -r * 0.8), at + Vector2(r * 0.3, -r), at + Vector2(r, r * 0.5)]), ROCK_DARK.lightened(0.1))
			draw_colored_polygon(PackedVector2Array([at + Vector2(-r, r * 0.5), at + Vector2(-r * 0.4, -r * 0.8), at + Vector2(r * 0.3, -r), at + Vector2(0, r * 0.5)]), ROCK_LIGHT.darkened(0.12))


## 畑: 町のまわりに、向きのそろった区画を寄せて並べる
func _draw_fields() -> void:
	var cols := [Color(0.72, 0.65, 0.34), Color(0.50, 0.57, 0.28), Color(0.62, 0.50, 0.31), Color(0.60, 0.62, 0.33)]
	for spec in [["capital", 76.0, 0.9], ["capital", 78.0, 3.6], ["capital", 76.0, 5.3], ["verna", 74.0, 3.5], ["verna", 72.0, 5.9], ["factory_town", 62.0, 1.5], ["factory_town", 64.0, 4.3], ["mine_village", 50.0, 4.4]]:
		var p := _place(spec[0])
		if p.is_empty():
			continue
		var center := _px(p["pos"]) + Vector2.from_angle(spec[2]) * float(spec[1])
		var ang := _rng.randf_range(-0.35, 0.35)
		for gx in 3:
			for gy in 3:
				var cell := Vector2(15.0, 11.0)
				var at := center + (Vector2(gx - 1, gy - 1) * (cell + Vector2(1.6, 1.6))).rotated(ang)
				if _rng.randf() < 0.18 or not _on_land(at, 17.0) or _near_water(at, 10.0) or _near_road(at, 10.0) or _near_place(at, 26.0) or _range_dist(at) < 34.0:
					continue
				var col: Color = cols[_rng.randi() % cols.size()]
				draw_set_transform(at * ART_SCALE, ang, Vector2(ART_SCALE, ART_SCALE))
				draw_rect(Rect2(-cell / 2.0, cell), col)
				for k in range(1, 5):
					var y := -cell.y / 2.0 + k * 2.2
					draw_line(Vector2(-cell.x / 2.0, y), Vector2(cell.x / 2.0, y), col.darkened(0.18), 0.7)
				draw_rect(Rect2(-cell / 2.0, cell), Color(0.28, 0.27, 0.14, 0.55), false, 0.9)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(ART_SCALE, ART_SCALE))


## 草の房（平地）と、小石（砂漠と山すそ）
func _draw_grass() -> void:
	for i in 900:
		var at := Vector2(_rng.randf(), _rng.randf()) * world_size
		if not _on_land(at, 14.0) or _near_water(at, 5.0) or _near_road(at, 7.0) or _near_place(at, 24.0):
			continue
		if _desert_depth(at) > -0.05 or _range_dist(at) < 40.0:
			if _rng.randf() < 0.45:
				var r := _rng.randf_range(1.0, 2.2)
				draw_circle(at + Vector2(0.8, 0.9), r, Color(0, 0, 0, 0.2))
				draw_circle(at, r, SAND_DARK.darkened(0.1) if _desert_depth(at) > -0.05 else ROCK_LIGHT.darkened(0.2))
			continue
		var c := Color(0.22, 0.31, 0.15, 0.5) if _rng.randf() < 0.7 else Color(0.74, 0.74, 0.48, 0.5)
		for k in 3:
			var dx := (k - 1) * 1.5
			draw_line(at + Vector2(dx, 0), at + Vector2(dx * 1.8, -3.0 - (1 - absf(k - 1)) * 1.5), c, 0.9, true)


## 道の形（少し曲がった線）。駒が歩く道筋にも使う。from → to の向きで曲がり方が決まる
static func road_curve(from: Vector2, to: Vector2) -> PackedVector2Array:
	var length := from.distance_to(to)
	var side := (to - from).orthogonal().normalized()
	var pts := PackedVector2Array()
	var steps := maxi(int(length / 7.0), 2)
	for t in steps + 1:
		var u := float(t) / steps
		# 大きく1回ふくらみ、途中で小さくうねる（両はしは町に着く）
		var bend := sin(u * PI) * 0.045 + sin(u * TAU * 1.5) * 0.022 * sin(u * PI)
		pts.append(from.lerp(to, u) + side * length * bend)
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
		var pts := road_curve(_px(a["pos"]), _px(b["pos"]))
		draw_polyline(pts, Color(0.36, 0.28, 0.16, 0.30), 6.0, true)
		draw_polyline(pts, Color(0.83, 0.75, 0.53, 0.85), 3.8, true)
		for k in range(1, pts.size() - 1):
			draw_circle(pts[k], 1.1, ROAD)
		# 川をまたぐ所に橋
		for i in pts.size() - 1:
			for j in _river.size() - 1:
				var hit = Geometry2D.segment_intersects_segment(pts[i], pts[i + 1], Vector2(_river[j].x, _river[j].y), Vector2(_river[j + 1].x, _river[j + 1].y))
				if hit != null:
					_draw_bridge(hit, (pts[i + 1] - pts[i]).angle(), _river[j].z + 6.0)


func _draw_bridge(at: Vector2, ang: float, half: float) -> void:
	draw_set_transform(at * ART_SCALE, ang, Vector2(ART_SCALE, ART_SCALE))
	draw_rect(Rect2(-half + 1.5, -2.5, half * 2.0, 8.5), Color(0, 0, 0, 0.28))
	draw_rect(Rect2(-half, -4.0, half * 2.0, 8.0), Color(0.62, 0.46, 0.29))
	var x := -half + 2.2
	while x < half:
		draw_line(Vector2(x, -4.0), Vector2(x, 4.0), Color(0.40, 0.28, 0.17), 0.7)
		x += 2.4
	for y in [-4.0, 4.0]:
		draw_line(Vector2(-half - 1.0, y), Vector2(half + 1.0, y), INK, 1.4)
		for px in [-half, half]:
			draw_circle(Vector2(px, y), 1.5, INK)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(ART_SCALE, ART_SCALE))


## 船の航路（海の上だけの点線と、小さな帆船）
func _draw_sea_routes() -> void:
	for r in world.get("sea_routes", []):
		var a := _place(r[0])
		var b := _place(r[1])
		if a.is_empty() or b.is_empty():
			continue
		var pts := sea_curve(_px(a["pos"]), _px(b["pos"]))
		for t in range(1, pts.size()):
			var mid := (pts[t - 1] + pts[t]) / 2.0
			var dry: bool = Geometry2D.is_point_in_polygon(mid, _coast)
			for isle in _isles:
				dry = dry or Geometry2D.is_point_in_polygon(mid, isle)
			if t % 2 == 1 and not dry:
				draw_line(pts[t - 1], pts[t], Color(0.93, 0.95, 0.90, 0.75), 1.8, true)
		var ship := pts[pts.size() / 2] + Vector2(0, 16)
		for wake in [[-19.0, 6.0, 9.0], [-24.0, 3.0, 6.0], [13.0, 6.5, 6.0]]:
			draw_line(ship + Vector2(wake[0], wake[1]), ship + Vector2(wake[0] + wake[2], wake[1]), Color(0.9, 0.96, 0.96, 0.5), 1.2, true)
		draw_colored_polygon(PackedVector2Array([ship + Vector2(-13, -2), ship + Vector2(13, -3), ship + Vector2(8, 6), ship + Vector2(-8, 6)]), Color(0.43, 0.28, 0.17))
		draw_line(ship + Vector2(-13, -2), ship + Vector2(13, -3), Color(0.68, 0.48, 0.28), 1.4)
		for m in [[-4.0, 17.0, 6.0], [5.0, 14.0, 5.0]]:
			var foot := ship + Vector2(m[0], -2)
			draw_line(foot, foot + Vector2(0, -m[1]), INK, 1.2)
			draw_colored_polygon(PackedVector2Array([foot + Vector2(-m[2] * 0.6, -m[1] + 1), foot + Vector2(m[2] * 0.8, -m[1] + 1), foot + Vector2(m[2] * 1.15, -3.5), foot + Vector2(-m[2] * 0.35, -3.5)]), Color(0.96, 0.93, 0.83))


## 港町の桟橋と小舟
func _draw_harbor() -> void:
	var p := _place("verna")
	if p.is_empty():
		return
	for spec in [[-15.0, 23.0], [3.0, 26.0], [22.0, 22.0]]:
		var x: float = _px(p["pos"]).x + spec[0]
		# その x での海岸の高さを探し、そこから沖へ伸ばす
		var y: float = _px(p["pos"]).y
		while y < world_size.y and Geometry2D.is_point_in_polygon(Vector2(x, y), _coast):
			y += 1.0
		var a := Vector2(x, y - 7.0)
		var b := a + Vector2(0, spec[1])
		draw_line(a + Vector2(2, 1), b + Vector2(2, 1), Color(0, 0, 0, 0.25), 4.6)
		draw_line(a, b, Color(0.40, 0.28, 0.17), 5.0)
		draw_line(a, b, Color(0.66, 0.50, 0.32), 3.4)
		var k := a.y + 2.0
		while k < b.y:
			draw_line(Vector2(x - 1.7, k), Vector2(x + 1.7, k), Color(0.40, 0.28, 0.17, 0.8), 0.6)
			k += 2.2
		var boat := b + Vector2(6.5, -5.0)
		draw_colored_polygon(PackedVector2Array([boat + Vector2(-2.4, -5), boat + Vector2(0, -7.5), boat + Vector2(2.4, -5), boat + Vector2(2.2, 4), boat + Vector2(-2.2, 4)]), Color(0.36, 0.24, 0.15))
		draw_colored_polygon(PackedVector2Array([boat + Vector2(-1.4, -4), boat + Vector2(0, -5.5), boat + Vector2(1.4, -4), boat + Vector2(1.2, 3), boat + Vector2(-1.2, 3)]), Color(0.74, 0.58, 0.38))


func _place(id: String) -> Dictionary:
	for p in world.get("places", []):
		if p["id"] == id:
			return p
	return {}


## 山脈: 帯の芯に高い山、すそに低い山。道と町のまわりは空けて、峠道が通るようにする
func _collect_mountains(things: Array) -> void:
	var line: Array = []
	for r in RANGE:
		line.append(_px(r))
	var spine := _smooth(line, 5, false)
	for i in spine.size():
		for row in 3:
			var off := [Vector2(0, 0), Vector2(6, -23), Vector2(-5, 23)][row] as Vector2
			var at: Vector2 = spine[i] + off + Vector2(_rng.randf_range(-9, 9), _rng.randf_range(-6, 6))
			var h := _rng.randf_range(27, 40) if row == 0 else _rng.randf_range(14, 24)
			if _near_place(at, 40.0) or _near_road(at, 15.0 + h * 0.55) or at.distance_to(_px(LAKE)) < 58.0:
				continue
			things.append([at, "peak", h, _rng.randi()])
	# 沢の出どころの山
	for st in STREAMS:
		things.append([_px(st[0]) + Vector2(-8, -1), "peak", 27.0, _rng.randi()])
		things.append([_px(st[0]) + Vector2(13, -6), "peak", 31.0, _rng.randi()])


## 山を1つ描く: ぎざぎざの稜線で日なたと日陰に分け、尾根のひだと雪をのせる。光は左上から
func _draw_peak(at: Vector2, h: float, seed_value: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var wl := h * rng.randf_range(0.85, 1.15)
	var wr := h * rng.randf_range(0.85, 1.15)
	var top := at + Vector2(rng.randf_range(-0.14, 0.14) * h, -h)
	var left := at + Vector2(-wl, h * 0.08)
	var right := at + Vector2(wr, h * 0.08)
	# 左右の輪郭と、まんなかの稜線（上から下へ）
	var outline_l := PackedVector2Array([top])
	var outline_r := PackedVector2Array([top])
	var ridge := PackedVector2Array([top])
	for k in range(1, 5):
		var u := k / 5.0
		outline_l.append(top.lerp(left, u) + Vector2(rng.randf_range(-0.05, 0.05), rng.randf_range(-0.05, 0.07)) * h)
		outline_r.append(top.lerp(right, u) + Vector2(rng.randf_range(-0.05, 0.05), rng.randf_range(-0.05, 0.07)) * h)
		ridge.append(top.lerp(at + Vector2(h * 0.1, h * 0.2), u) + Vector2((0.10 if k % 2 == 0 else -0.09) * h, 0))
	outline_l.append(left)
	outline_r.append(right)
	ridge.append(at + Vector2(h * 0.1, h * 0.2))
	draw_set_transform((at + Vector2(h * 0.22, h * 0.12)) * ART_SCALE, 0.0, Vector2(ART_SCALE, ART_SCALE * 0.26))
	draw_circle(Vector2.ZERO, h * 1.08, Color(0.08, 0.09, 0.12, 0.26))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(ART_SCALE, ART_SCALE))
	var tone := rng.randf_range(-0.05, 0.05)
	var back := ridge.duplicate()
	back.reverse()
	_poly(outline_l + back, ROCK_LIGHT.lightened(tone) if tone > 0 else ROCK_LIGHT.darkened(-tone))
	_poly(outline_r + back, ROCK_DARK.lightened(0.08 + tone))
	# 尾根のひだ
	for k in range(1, 4):
		var from := ridge[k]
		_poly(PackedVector2Array([from, from.lerp(outline_l[k + 1], 0.55) + Vector2(0, h * 0.14), ridge[k + 1]]), Color(0.36, 0.34, 0.33, 0.35))
		_poly(PackedVector2Array([from, from.lerp(outline_r[k + 1], 0.6) + Vector2(0, h * 0.10), ridge[k + 1]]), Color(0.72, 0.70, 0.68, 0.20))
	# 雪: 高い山ほど下まで。ふちはぎざぎざ
	if h > 22.0:
		var n := 3 if h > 31.0 else 2
		var cap_l := outline_l.slice(0, n)
		cap_l.append(outline_l[n - 1].lerp(ridge[n - 1], 0.3) + Vector2(0, h * 0.14))
		cap_l.append(outline_l[n - 1].lerp(ridge[n - 1], 0.6) + Vector2(0, h * 0.02))
		var up := ridge.slice(0, n)
		up.reverse()
		_poly(cap_l + up, SNOW)
		var cap_r := outline_r.slice(0, n)
		cap_r.append(outline_r[n - 1].lerp(ridge[n - 1], 0.4) + Vector2(0, h * 0.12))
		cap_r.append(outline_r[n - 1].lerp(ridge[n - 1], 0.7) + Vector2(0, h * 0.01))
		_poly(cap_r + up, Color(0.74, 0.78, 0.84))
	draw_polyline(outline_l, Color(INK, 0.55), 0.9, true)
	draw_polyline(outline_r, Color(INK, 0.7), 1.0, true)


## 形がねじれて塗れないときは飛ばす
func _poly(points: PackedVector2Array, color: Color) -> void:
	if not Geometry2D.triangulate_polygon(points).is_empty():
		draw_colored_polygon(points, color)


## 森: 目の細かい升に少しずらして置き、すきまなく茂らせる。ふちは不ぞろいに
func _collect_trees(things: Array) -> void:
	var edge := FastNoiseLite.new()
	edge.seed = 7
	edge.frequency = 0.022
	var step := 8.5
	for fo in FORESTS:
		var center := _px(fo)
		var r: float = float(fo[2]) * world_size.x
		var tall: float = fo[3]
		var y := -r * 1.3
		while y < r * 1.3:
			var x := -r * 1.4
			while x < r * 1.4:
				var at := center + Vector2(x, y) + Vector2(_rng.randf_range(-3, 3), _rng.randf_range(-3, 3))
				x += step
				if Vector2(at.x - center.x, (at.y - center.y) / tall).length() > r * (1.0 + 0.75 * edge.get_noise_2dv(at)):
					continue
				if not _on_land(at, 13.0) or _near_place(at, 32.0) or _near_road(at, 9.0) or _near_water(at, 7.0) or _range_dist(at) < 30.0 or _desert_depth(at) > -0.12:
					continue
				var pine: bool = at.y / world_size.y + _rng.randf_range(-0.07, 0.07) < 0.33
				things.append([at, "pine" if pine else "tree", _rng.randf_range(5.6, 8.2), _rng.randi()])
			y += step * 0.72
	# 平地に散らばる木
	for i in 210:
		var at := Vector2(_rng.randf(), _rng.randf()) * world_size
		if not _on_land(at, 15.0) or _near_place(at, 34.0) or _near_road(at, 10.0) or _near_water(at, 8.0) or _range_dist(at) < 44.0 or _desert_depth(at) > -0.1:
			continue
		for k in 1 + _rng.randi() % 3:
			var near := at + Vector2(_rng.randf_range(-9, 9), _rng.randf_range(-6, 6))
			things.append([near, "pine" if near.y / world_size.y < 0.3 else "tree", _rng.randf_range(4.0, 6.0), _rng.randi()])
	# 泉のまわりと小島のヤシ
	for k in 7:
		var a := TAU * k / 7.0 + 0.3
		things.append([_px(OASIS) + Vector2(cos(a) * 15.0, sin(a) * 10.0), "palm", _rng.randf_range(9.0, 12.0)])
	var far := _place("far_isle")
	if not far.is_empty():
		for d in [[-30, 2], [-22, 14], [27, 3], [22, 17], [-8, -21], [10, -20], [2, 21]]:
			things.append([_px(far["pos"]) + Vector2(d[0], d[1]), "palm", _rng.randf_range(8.0, 11.0)])


func _draw_tree(at: Vector2, s: float, seed_value: int) -> void:
	var leaf: Color = LEAVES[seed_value % LEAVES.size()]
	draw_circle(at + Vector2(2.4, 2.8), s * 0.95, Color(0.05, 0.08, 0.06, 0.28))
	draw_circle(at, s, leaf.darkened(0.42))
	draw_circle(at + Vector2(-0.5, -0.8), s * 0.86, leaf)
	draw_circle(at + Vector2(-s * 0.28, -s * 0.34), s * 0.48, leaf.lightened(0.13))
	draw_circle(at + Vector2(-s * 0.38, -s * 0.46), s * 0.2, leaf.lightened(0.28))


func _draw_pine(at: Vector2, s: float, seed_value: int) -> void:
	var leaf: Color = PINE[seed_value % PINE.size()]
	var w := s * 0.82
	draw_circle(at + Vector2(2.2, 1.6), w * 0.9, Color(0.05, 0.08, 0.08, 0.26))
	for k in 3:
		var y := -k * s * 0.55
		var kw := w * (1.0 - k * 0.24)
		var base := at + Vector2(0, y + s * 0.25)
		draw_colored_polygon(PackedVector2Array([base + Vector2(-kw, 0), base + Vector2(0, -s * 1.0), base + Vector2(kw, 0)]), leaf.darkened(0.32))
		draw_colored_polygon(PackedVector2Array([base + Vector2(-kw, 0), base + Vector2(0, -s * 1.0), base + Vector2(kw * 0.15, -s * 0.04)]), leaf.lightened(0.05 + k * 0.05))


func _draw_palm(at: Vector2, h: float) -> void:
	draw_circle(at + Vector2(3, 1), 3.4, Color(0, 0, 0, 0.22))
	var top := at + Vector2(h * 0.18, -h)
	draw_line(at, top, Color(0.45, 0.32, 0.19), 1.8, true)
	for a in [-2.9, -2.2, -0.9, -0.2, 0.5, 2.6]:
		var tip := top + Vector2(cos(a), sin(a) * 0.7 + 0.25) * h * 0.55
		var mid := top.lerp(tip, 0.5) + Vector2(0, -1.6)
		draw_polyline(PackedVector2Array([top, mid, tip]), Color(0.16, 0.36, 0.18), 2.4, true)
		draw_polyline(PackedVector2Array([top, mid]), Color(0.36, 0.56, 0.26), 1.2, true)


## 家並み: 町の印のまわりに小さな家を置く（数と屋根の色は町ごと）
func _collect_houses(things: Array) -> void:
	var specs := {
		"capital": [24, 25.0, 50.0, [Color(0.36, 0.42, 0.60), Color(0.62, 0.32, 0.26), Color(0.42, 0.40, 0.48)]],
		"verna": [17, 25.0, 50.0, [Color(0.72, 0.33, 0.24), Color(0.27, 0.42, 0.60), Color(0.76, 0.50, 0.28)]],
		"factory_town": [15, 28.0, 48.0, [Color(0.45, 0.33, 0.28), Color(0.52, 0.42, 0.36)]],
		"mine_village": [8, 27.0, 42.0, [Color(0.50, 0.38, 0.26), Color(0.42, 0.42, 0.44)]],
		"desert_market": [11, 27.0, 44.0, [Color(0.86, 0.80, 0.66), Color(0.74, 0.34, 0.24), Color(0.30, 0.50, 0.58)]],
		"far_isle": [4, 20.0, 27.0, [Color(0.72, 0.58, 0.34)]],
	}
	for id in specs:
		var p := _place(id)
		if p.is_empty():
			continue
		var center := _px(p["pos"])
		var spec: Array = specs[id]
		var placed: Array[Vector2] = []
		for tries in 260:
			if placed.size() >= int(spec[0]):
				break
			var a := _rng.randf() * TAU
			var at := center + Vector2(cos(a), sin(a) * 0.78) * _rng.randf_range(spec[1], spec[2]) + Vector2(0, 4)
			# 印のすぐ上は名前の札が来るので空ける
			if at.y < center.y - 18.0 and absf(at.x - center.x) < 30.0:
				continue
			if id != "far_isle" and not _on_land(at, 11.0):
				continue
			if _near_water(at, 8.0) or _near_road(at, 7.0) or placed.any(func(q): return absf(q.x - at.x) < 11.0 and absf(q.y - at.y) < 8.0):
				continue
			placed.append(at)
			var roofs: Array = spec[3]
			things.append([at, "house", _rng.randf_range(4.2, 5.4), roofs[_rng.randi() % roofs.size()]])


func _draw_house(at: Vector2, s: float, roof: Color) -> void:
	draw_colored_polygon(PackedVector2Array([at + Vector2(-s * 0.8, 1), at + Vector2(s * 1.6, 1), at + Vector2(s * 1.1, 3), at + Vector2(-s * 0.4, 3)]), Color(0, 0, 0, 0.25))
	draw_rect(Rect2(at + Vector2(-s, -s * 0.8), Vector2(s * 2.0, s * 1.1)), Color(0.90, 0.84, 0.70))
	draw_rect(Rect2(at + Vector2(s * 0.3, -s * 0.8), Vector2(s * 0.7, s * 1.1)), Color(0.66, 0.60, 0.50))
	draw_colored_polygon(PackedVector2Array([at + Vector2(-s * 1.2, -s * 0.7), at + Vector2(-s * 0.6, -s * 1.6), at + Vector2(s * 0.7, -s * 1.6), at + Vector2(s * 0.3, -s * 0.7)]), roof)
	draw_colored_polygon(PackedVector2Array([at + Vector2(s * 0.3, -s * 0.7), at + Vector2(s * 0.7, -s * 1.6), at + Vector2(s * 1.2, -s * 0.7)]), roof.darkened(0.3))
	draw_rect(Rect2(at + Vector2(-s * 0.55, -s * 0.35), Vector2(s * 0.4, s * 0.65)), Color(0.32, 0.22, 0.15))
