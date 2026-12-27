extends "res://tools/walk_build.gd"
## 岩や雪や切り羽の上の間取りの、床のない所の地面を作る土台。
## 床の縁から谷へ落ち、_wild() が高い所では崖になって立ち上がる。手前の崖が、向こうの床を隠すことはない（_clear）。

const STEP := 0.5
const NEAR := 5

## 地面のでこぼこの大きさ
var rough := 1.0

var hh := PackedFloat32Array()
var nx := 0
var nz := 0


## 床が近くにないときの地面の高さ
func _wild(_x: float, _z: float) -> float:
	return -14.0


## 地面の色。up は面の上向きの度合い
func _land_col(_x: float, _y: float, _z: float, _up: float) -> Color:
	return STONE


## 高さをならす（切り羽の段など）
func _shape(y: float, _x: float, _z: float) -> float:
	return y


## 地面を作らない所（塔の真下など）
func _skip(_x: float, _z: float) -> bool:
	return false


## 床の縁からの落ち方と、立ち上がり方
func _drop(d: float) -> float:
	return d * 0.45 + d * d * 0.75


func _rise(d: float) -> float:
	return d * 2.6


## いちばん低い所。ここまで落ちた面は作らない（霧や暗がりに沈んで見えない）
func _floor_y() -> float:
	return -11.6


func _land_height(x: float, z: float) -> float:
	var cx := roundi(x)
	var cz := roundi(z)
	var low := -99.0
	var high := 99.0
	var edge := 9.0
	for a in range(-NEAR, NEAR + 1):
		for b in range(-NEAR, NEAR + 1):
			if L.at(cx + a, cz + b) != Layout.FLOOR:
				continue
			var d := Vector2(maxf(absf(x - cx - a) - 0.5, 0.0), maxf(absf(z - cz - b) - 0.5, 0.0)).length()
			var y := L.ground(Vector2(cx + a, cz + b))
			edge = minf(edge, d)
			low = maxf(low, y - 0.03 - _drop(d))
			high = minf(high, y - 0.03 + _rise(d))
	var y := _wild(x, z)
	if edge > 0.05:
		y += ((wn(x + 20.0, z, 0.55) - 0.5) * 1.5 + (wn(x, z + 9.0, 1.4) - 0.5) * 0.6) * smoothstep(0.0, 1.2, edge) * rough
		y = _shape(y, x, z)
	y = clampf(y, low, maxf(low, high))
	return maxf(minf(y, _clear(x, z)), low)


## 向こう（画面の上）にある床を隠さない、いちばん高い所
func _clear(x: float, z: float) -> float:
	var cap := 99.0
	var t := 0.25
	while t < 9.0:
		var k := L.at(roundi(x - t), roundi(z - t))
		if k != Layout.VOID:
			cap = minf(cap, L.level_at(roundi(x - t), roundi(z - t)) + 1.29 * maxf(t - 0.5, 0.0) - 0.1)
		t += 0.5
	return cap


func _land(pad: float = 6.0) -> void:
	nx = int((W + pad * 2.0) / STEP)
	nz = int((H + pad * 2.0) / STEP)
	var o := -pad - 0.5
	hh.resize((nx + 1) * (nz + 1))
	for j in nz + 1:
		for i in nx + 1:
			hh[j * (nx + 1) + i] = _land_height(o + i * STEP, o + j * STEP)
	for j in nz:
		for i in nx:
			var x := o + i * STEP
			var z := o + j * STEP
			if L.at(roundi(x + 0.25), roundi(z + 0.25)) == Layout.FLOOR or _skip(x + 0.25, z + 0.25):
				continue
			var a := hh[j * (nx + 1) + i]
			var b := hh[j * (nx + 1) + i + 1]
			var c := hh[(j + 1) * (nx + 1) + i]
			var d := hh[(j + 1) * (nx + 1) + i + 1]
			if maxf(maxf(a, b), maxf(c, d)) < _floor_y():
				continue
			var g := _g(solids, clampf(x, 0, W), clampf(z, 0, H))
			var P := [Vector3(x, c, z + STEP), Vector3(x + STEP, d, z + STEP), Vector3(x + STEP, b, z), Vector3(x, a, z)]
			for q in [[P[0], P[1], P[2]], [P[0], P[2], P[3]]]:
				# 裏を向いた面は、この向きのカメラからは見えない
				var n: Vector3 = (q[1] - q[0]).cross(q[2] - q[0]).normalized()
				if n.dot(Vector3(0.522, 0.675, 0.522)) < -0.02:
					continue
				var m: Vector3 = (q[0] + q[1] + q[2]) / 3.0
				g.tri(q[0], q[1], q[2], _land_col(m.x, m.y, m.z, n.y))
	# 高さのちがう床のあいだの面
	for z in H:
		for x in W:
			if L.at(x, z) != Layout.FLOOR:
				continue
			for q in [Vector2i(0, 1), Vector2i(1, 0)]:
				var k := L.at(x + q.x, z + q.y)
				if k == Layout.VOID or (k == Layout.FLOOR and L.level_at(x, z) - L.level_at(x + q.x, z + q.y) < 0.05):
					continue
				var y := L.level_at(x, z)
				var lo := y - 2.2 if k == Layout.BRIDGE else L.level_at(x + q.x, z + q.y)
				var c := Geo.dim(_land_col(x, y - 0.6, z, 0.0), 0.9)
				var g := _g(solids, x, z)
				if q.y == 1:
					g.quad(Vector3(x - 0.5, lo, z + 0.5), Vector3(x + 0.5, lo, z + 0.5), Vector3(x + 0.5, y, z + 0.5), Vector3(x - 0.5, y, z + 0.5), c)
				else:
					g.quad(Vector3(x + 0.5, lo, z + 0.5), Vector3(x + 0.5, lo, z - 0.5), Vector3(x + 0.5, y, z - 0.5), Vector3(x + 0.5, y, z + 0.5), c)


func land_at(x: float, z: float) -> float:
	var i := clampi(roundi((x + 6.5) / STEP), 0, nx)
	var j := clampi(roundi((z + 6.5) / STEP), 0, nz)
	return hh[j * (nx + 1) + i]


## 置き物の足もとの高さ
func _foot(x: float, z: float) -> float:
	return L.ground(Vector2(x, z)) if L.walkable(roundi(x), roundi(z)) else land_at(x, z)


## 床を敷く
func _ground() -> void:
	for z in H:
		for x in W:
			if L.at(x, z) == Layout.FLOOR and not L.on_ramp(Vector2(x, z)):
				_floor(x, z)


## 角ばった岩
func _boulder(g: Geo, b: Transform3D, s: float, c: Color) -> void:
	var pts: Array[Vector3] = []
	for i in 7:
		var a := TAU * i / 7.0 + r(-0.2, 0.2)
		pts.append(Vector3(sin(a) * s * r(0.8, 1.1), 0.0, cos(a) * s * r(0.8, 1.1)))
	var mid: Array[Vector3] = []
	for i in 7:
		mid.append(Vector3(pts[i].x * r(0.8, 1.05), s * r(0.45, 0.75), pts[i].z * r(0.8, 1.05)))
	var top := Vector3(r(-0.2, 0.2) * s, s * r(0.9, 1.2), r(-0.2, 0.2) * s)
	for i in 7:
		var k := (i + 1) % 7
		g.quad(b * pts[i], b * pts[k], b * mid[k], b * mid[i], Geo.dim(c, r(0.78, 1.0)))
		g.tri(b * mid[i], b * mid[k], b * top, Geo.dim(c, r(1.0, 1.25)))


## 板の橋。along_x なら x の向きに渡る。脚は谷へ下りる
func _planks(along_x: bool, c: Color, legs: float, rail: Callable) -> void:
	for z in H:
		for x in W:
			if L.at(x, z) != Layout.BRIDGE:
				continue
			var run_x := (L.at(x - 1, z) != Layout.VOID and L.at(x + 1, z) != Layout.VOID) if along_x else false
			if along_x != run_x and L.at(x, z - 1) == Layout.VOID and L.at(x, z + 1) == Layout.VOID:
				run_x = along_x
			var y := L.level_at(x, z)
			var g := _g(solids, x, z)
			for k in 4:
				var o := -0.375 + k * 0.25
				g.box(Geo.at(x + (o if run_x else 0.0), y - 0.03 + r(-0.02, 0.02), z + (0.0 if run_x else o), r(-0.04, 0.04)), Vector3(0.222 if run_x else 1.02, 0.07, 1.02 if run_x else 0.222), Geo.dim(c, r(0.7, 1.2)))
			for d in [-1, 1]:
				var side := Vector2i(0, d) if run_x else Vector2i(d, 0)
				if L.at(x + side.x, z + side.y) != Layout.VOID:
					continue
				var p := Vector3(x + side.x * 0.46, y, z + side.y * 0.46)
				g.box(Geo.at(p.x, y - 0.13, p.z), Vector3(1.02 if run_x else 0.14, 0.18, 0.14 if run_x else 1.02), Geo.dim(c, 0.62))
				rail.call(g, p, Vector3(1, 0, 0) if run_x else Vector3(0, 0, 1), (x if run_x else z), legs)
