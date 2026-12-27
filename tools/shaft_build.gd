extends "res://tools/land_build.gd"
## 崩れかけの坑道: 縦穴のふちの岩棚、木の足場、線路、奥の巻き上げ塔

const Shaft = preload("res://scenes/walk/shaft_layout.gd")
const ROCK := Color(0.315, 0.262, 0.222, 0)
const EARTH := Color(0.335, 0.262, 0.195, 0)
const TIMBER := Color(0.42, 0.285, 0.165, 0)
const RUST := Color(0.34, 0.17, 0.095, 0)
const COPPER := Color(0.62, 0.34, 0.14, 0.0)
const FIRE := Color(1.0, 0.52, 0.18, 0.8)
## 高く立つ岩: x, z, 半径x, 半径z, 高さ
const MASSES := [
	[61.0, 26.4, 8.6, 5.2, 6.2], [70.0, 33.0, 5.0, 9.0, 5.0], [10.6, 38.6, 4.6, 6.4, 5.2], [6.0, 27.6, 4.6, 5.4, 6.4], [27.6, 21.4, 2.6, 2.4, -7.5], [38.6, 22.6, 2.2, 2.4, -8.0],
	[48.4, 24.6, 2.6, 2.2, -8.5], [30.6, 12.0, 3.4, 3.2, -8.5], [7.5, 8.5, 9.0, 9.0, 0.4], [50.6, 46.0, 3.6, 3.0, -5.0], [27.0, 45.0, 4.0, 3.4, -4.0], [38.0, 46.4, 3.0, 3.0, -6.0], [4.0, 17.0, 5.0, 5.0, 2.0], [17.0, 6.6, 5.0, 4.0, 1.0],
]


func build() -> void:
	_land()
	_ground()
	_planks(true, TIMBER, 5.5, _trestle)
	_steps()
	for t in Shaft.TRACKS:
		_track(t)
	_headframe()
	for p in L.props:
		_prop(p)
	_litter()


# --- 岩 ----------------------------------------------------------------------

func _wild(x: float, z: float) -> float:
	var y := -14.0
	for m in MASSES:
		var d := Vector2((x - m[0]) / m[2], (z - m[1]) / m[3]).length()
		y = maxf(y, lerpf(-14.0, m[4], smoothstep(1.35, 0.72, d)))
	# 間取りの右の端で切り落とさず、谷へ下ろす
	return lerpf(-14.0, y, smoothstep(66.0, 62.5, x + 0.6 * wn(x, z, 0.5)))


## 巻き上げ塔の穴のところは空けておく
func _skip(x: float, z: float) -> bool:
	return Vector2(x, z).distance_to(Shaft.TOWER) < 5.4


func _land_col(x: float, y: float, z: float, up: float) -> Color:
	var k := r(0.80, 1.14) * (0.74 + 0.5 * wn(x, z, 0.6)) * lerpf(0.85, 1.15, clampf(up, 0.0, 1.0))
	var c := Geo.dim(ROCK, k)
	# 横に走る地層と、ところどころに光る銅の筋
	var band := smoothstep(0.60, 0.72, wn(y * 1.1 + x * 0.10, z * 0.10, 1.0))
	c = c.lerp(Geo.dim(Color(0.40, 0.25, 0.165, 0), k), band * 0.7)
	return c.lerp(Geo.dim(COPPER, 0.8), 0.55 * smoothstep(0.80, 0.90, wn(x * 0.8 + y * 1.7, z * 0.8 - y, 0.75)))


func _step_col(x: float, z: float) -> Color:
	return Geo.dim(TIMBER, r(0.75, 1.05) * (0.8 + 0.4 * wn(x, z, 0.7)))


func _floor_col(px: float, pz: float, x: int, z: int) -> Color:
	var b := 0.72 + 0.55 * wn(px + 40.0, pz, 0.33)
	# 縁ほど暗い岩に、道のまんなかは踏み固めた土
	var e := 1.0
	for d in [[1, 0], [-1, 0], [0, 1], [0, -1]]:
		if L.at(x + d[0], z + d[1]) == Layout.VOID:
			var dist: float = 0.5 - (px - x) * d[0] if d[0] != 0 else 0.5 - (pz - z) * d[1]
			e = minf(e, 0.55 + dist * 0.6)
	var c := EARTH.lerp(ROCK, smoothstep(0.5, 0.75, wn(px, pz + 13.0, 0.4)) * 0.6)
	return Color(c.r * b * e, c.g * b * e, c.b * b * e, 1.0)


# --- 木の足場と線路 ------------------------------------------------------------

## 橋の脇の手すりと、谷へ下りる脚
func _trestle(g: Geo, p: Vector3, along: Vector3, i: int, legs: float) -> void:
	var a := p - along * 0.5
	if i % 2 == 0:
		g.rod(a + Vector3(0, -legs, 0), a + Vector3(0, 0.78, 0), 0.085, Geo.dim(TIMBER, 0.75), 4)
		g.rod(a + Vector3(0, -legs, 0), a + along * 2.0 + Vector3(0, -0.2, 0), 0.05, Geo.dim(TIMBER, 0.6), 4)
		g.rod(a + along * 2.0 + Vector3(0, -legs, 0), a + Vector3(0, -0.2, 0), 0.05, Geo.dim(TIMBER, 0.55), 4)
	g.rod(a + Vector3(0, 0.66, 0), a + along + Vector3(0, 0.66, 0), 0.05, Geo.dim(TIMBER, 0.95), 4)


func _track(pts: Array) -> void:
	var gauge := 0.36
	for k in pts.size() - 1:
		var a: Vector2 = pts[k]
		var b: Vector2 = pts[k + 1]
		var d := (b - a).normalized()
		var side := Vector2(-d.y, d.x)
		var n := int(a.distance_to(b) / 0.5)
		for i in n:
			var p := a.lerp(b, (i + 0.5) / n)
			var y := L.ground(p) + 0.03
			var g := _g(solids, p.x, p.y)
			if L.at(roundi(p.x), roundi(p.y)) != Layout.BRIDGE:
				g.box(Geo.at(p.x, y, p.y, atan2(d.x, d.y) + r(-0.06, 0.06)), Vector3(1.12, 0.07, 0.17), Geo.dim(TIMBER, r(0.5, 0.75)))
			var q0 := a.lerp(b, float(i) / n)
			var q1 := a.lerp(b, float(i + 1) / n)
			for s in [-1, 1]:
				var u: Vector2 = q0 + side * gauge * s
				var v: Vector2 = q1 + side * gauge * s
				g.rod(Vector3(u.x, L.ground(q0) + 0.105, u.y), Vector3(v.x, L.ground(q1) + 0.105, v.y), 0.032, Color(0.40, 0.37, 0.36, 0), 4)


# --- 巻き上げ塔 ----------------------------------------------------------------

func _beam(g: Geo, a: Vector3, b: Vector3, w: float, c: Color) -> void:
	g.rod(a, b, w * 0.72, c, 4)


## 縦穴をまたぐ木組みの塔。上に大きな車輪、鎖の先に鉱石のかご、わきに巻き上げ小屋
func _headframe() -> void:
	var g := _g(tower, 0, 0)
	var m := Geo.at(Shaft.TOWER.x, 0, Shaft.TOWER.y, PI / 4)
	# 穴のふちの石積み
	for j in 5:
		var y := -2.4 + j * 0.62
		var n := 34
		for i in n:
			var a := TAU * (i + 0.5 * (j % 2)) / n
			g.box(m * Geo.at(sin(a) * 5.3, y, cos(a) * 5.3, a), Vector3(0.96, 0.6, 0.8), Geo.dim(ROCK, r(0.95, 1.35)))
	for i in 26:
		var a0 := TAU * i / 26.0
		var a1 := TAU * (i + 1) / 26.0
		# 底の赤い灯り
		g.quad(m * Vector3(sin(a0) * 4.95, -7.0, cos(a0) * 4.95), m * Vector3(sin(a0) * 4.95, 0.5, cos(a0) * 4.95), m * Vector3(sin(a1) * 4.95, 0.5, cos(a1) * 4.95), m * Vector3(sin(a1) * 4.95, -7.0, cos(a1) * 4.95), Color(0.30, 0.10, 0.035, 0.05))
		g.tri(m * Vector3(0, -6.6, 0), m * Vector3(sin(a0) * 5.0, -6.6, cos(a0) * 5.0), m * Vector3(sin(a1) * 5.0, -6.6, cos(a1) * 5.0), Color(0.9, 0.26, 0.06, 0.32))
	# 4本の脚と、筋かい
	var top := 24.0
	var leg := func(sx: float, sz: float, y: float) -> Vector3:
		var t := clampf(y / top, 0.0, 1.05)
		return Vector3(sx * lerpf(6.0, 1.9, t), y, sz * lerpf(5.0, 1.6, t))
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_beam(g, m * leg.call(sx, sz, -1.0), m * leg.call(sx, sz, top), 0.62, Geo.dim(TIMBER, 1.0))
			if sz > 0.0:
				g.box(m * Geo.at(sx * 6.1, 0.5, sz * 5.1), Vector3(1.5, 1.6, 1.5), Geo.dim(ROCK, 1.3))
	var rows := [0.8, 5.2, 9.6, 13.8, 17.8, 21.4, 24.0]
	for k in rows.size() - 1:
		var y0: float = rows[k]
		var y1: float = rows[k + 1]
		for f in 4:
			var c0: Array = [[-1.0, 1.0], [1.0, 1.0], [1.0, -1.0], [-1.0, -1.0]][f]
			var c1: Array = [[1.0, 1.0], [1.0, -1.0], [-1.0, -1.0], [-1.0, 1.0]][f]
			var shade := 0.95 if f in [0, 1] else 0.55
			_beam(g, m * leg.call(c0[0], c0[1], y1), m * leg.call(c1[0], c1[1], y1), 0.40, Geo.dim(TIMBER, shade * r(0.85, 1.05)))
			if k > 0 or f != 0:
				_beam(g, m * leg.call(c0[0], c0[1], y0), m * leg.call(c1[0], c1[1], y1), 0.27, Geo.dim(TIMBER, shade * 0.8))
				# 正面の筋かいは1本折れて垂れている
				if k != 2 or f != 0:
					_beam(g, m * leg.call(c1[0], c1[1], y0), m * leg.call(c0[0], c0[1], y1), 0.27, Geo.dim(TIMBER, shade * 0.75))
				else:
					_beam(g, m * leg.call(c1[0], c1[1], y0), m * (leg.call(c1[0], c1[1], y0) + Vector3(-2.2, 1.6, 0.5)), 0.27, Geo.dim(TIMBER, 0.8))
	# 途中の足場と、はしご
	for q in [[9.6, 4.6, 3.8], [17.8, 3.4, 2.9]]:
		for i in 9:
			g.box(m * Geo.at(0, q[0] + 0.24, -q[2] + (i + 0.5) * q[2] * 2.0 / 9.0), Vector3(q[1] * 2.0, 0.12, q[2] * 2.0 / 9.0 - 0.05), Geo.dim(TIMBER, r(0.65, 1.0)))
		for i in 8:
			var x: float = -q[1] + q[1] * 2.0 * i / 7.0
			g.rod(m * Vector3(x, q[0] + 0.25, q[2]), m * Vector3(x, q[0] + 1.25, q[2]), 0.055, Geo.dim(TIMBER, 0.8), 4)
		g.rod(m * Vector3(-q[1], q[0] + 1.2, q[2]), m * Vector3(q[1], q[0] + 1.2, q[2]), 0.07, Geo.dim(TIMBER, 1.0), 4)
	for s in [-1, 1]:
		g.rod(m * Vector3(-3.4 + s * 0.32, 0.8, 5.1), m * Vector3(-2.6 + s * 0.32, 9.8, 4.0), 0.06, TIMBER, 4)
	for i in 17:
		var t := i / 17.0
		g.rod(m * Vector3(lerpf(-3.72, -2.92, t), 1.0 + t * 8.7, lerpf(5.1, 4.0, t)), m * Vector3(lerpf(-3.08, -2.28, t), 1.0 + t * 8.7, lerpf(5.1, 4.0, t)), 0.045, TIMBER, 4)
	# 頂の台と、切妻の屋根
	g.box(m * Geo.at(0, top + 0.15, 0.4), Vector3(5.6, 0.4, 5.2), Geo.dim(TIMBER, 0.9))
	for sx in [-1, 1]:
		for sz in [-1.7, 2.6]:
			g.box(m * Geo.at(sx * 2.4, top + 2.0, sz), Vector3(0.3, 3.6, 0.3), Geo.dim(TIMBER, 0.85))
	for s in [-1, 1]:
		var eave := Vector3(s * 3.7, top + 3.3, 3.4)
		var ridge := Vector3(0, top + 6.0, 3.4)
		for i in 9:
			for j in 5:
				var z0 := 3.4 - i * 0.68
				var p := func(u: float, z: float) -> Vector3: return m * (Vector3(eave.x, eave.y, z).lerp(Vector3(ridge.x, ridge.y, z), u) + Vector3(0, 0.05 * ((i + j) % 2), 0))
				if wn(i * 1.9 + s, j * 1.7, 0.9) > 0.74:
					continue
				var c := Geo.dim(RUST if (i + j * 3) % 4 == 0 else Color(0.23, 0.22, 0.225, 0), r(0.9, 1.4))
				if s == 1:
					g.quad(p.call(j / 5.0, z0), p.call(j / 5.0, z0 - 0.66), p.call((j + 1) / 5.0, z0 - 0.66), p.call((j + 1) / 5.0, z0), c)
				else:
					g.quad(p.call((j + 1) / 5.0, z0), p.call((j + 1) / 5.0, z0 - 0.66), p.call(j / 5.0, z0 - 0.66), p.call(j / 5.0, z0), c)
		_beam(g, m * eave, m * ridge, 0.24, Geo.dim(TIMBER, 1.1))
	_wheel(m)
	# 車輪の軸を受ける腕木
	for z in [1.7, 3.7]:
		_beam(g, m * Vector3(-1.9, 19.0, 1.8), m * Vector3(1.6, 21.2, z), 0.36, Geo.dim(TIMBER, 1.05))
		_beam(g, m * Vector3(2.6, 17.6, 2.2), m * Vector3(1.6, 21.2, z), 0.36, Geo.dim(TIMBER, 1.05))
	g.cyl(m * Geo.at(1.6, 21.6, 1.5, 0, PI / 2), 0.32, 0.32, 2.6, 8, Geo.dim(IRON, 1.4))
	# 鎖。左は穴へ下がる鉱石のかご、右は巻き上げ小屋へ
	_chain(g, m * Vector3(-3.2, 21.6, 2.7), m * Vector3(-3.2, 6.6, 2.7))
	_chain(g, m * Vector3(6.2, 20.6, 2.7), m * Vector3(10.6, 3.6, 3.4))
	var c := m * Geo.at(-3.2, 3.6, 2.7, 0.3)
	g.lathe(c, [Vector2(1.0, 0.0), Vector2(1.35, 1.5), Vector2(1.45, 1.55), Vector2(1.45, 1.75), Vector2(1.2, 1.75)], 10, Geo.dim(IRON, 1.7), Geo.dim(RUST, 1.1))
	for i in 12:
		_boulder(g, c * Geo.at(r(-0.8, 0.8), 1.55, r(-0.8, 0.8)), r(0.25, 0.42), COPPER if i % 3 == 0 else Geo.dim(ROCK, 1.2))
	for s in [-1, 1]:
		g.rod(c * Vector3(s * 1.35, 1.7, 0), c * Vector3(0, 3.0, 0), 0.07, IRON, 5)
	_engine_house(g, m * Geo.at(10.8, 0, 2.6, -0.25))
	# 灯り
	for l in L.lamps:
		if l.has("tower"):
			Shapes.lantern(g, Geo.at(l["x"], l["y"] - 0.22, l["z"]) * Transform3D(Basis.from_scale(Vector3.ONE * (2.4 if l["i"] > 5.0 else 1.7)), Vector3.ZERO))


## 半径4.8の大きな車輪。歩く場面でゆっくり揺れて回るので、別に分ける
func _wheel(m: Transform3D) -> void:
	var g := _g(spin, 0, 0)
	var b := m * Geo.at(1.6, 21.6, 2.7, 0, PI / 2)
	var R := 4.8
	g.torus(b, R, 0.36, 36, 6, Geo.dim(IRON, 1.9))
	g.torus(b, R - 0.55, 0.2, 36, 5, Geo.dim(TIMBER, 1.2))
	for d in [-0.34, 0.34]:
		g.torus(b * Geo.at(0, d, 0), R + 0.2, 0.13, 36, 4, Geo.dim(RUST, 1.4))
	g.cyl(b * Geo.at(0, -0.7, 0), 0.95, 0.95, 1.4, 12, Geo.dim(IRON, 1.6))
	g.cyl(b * Geo.at(0, 0.7, 0), 0.5, 0.4, 0.3, 10, Geo.dim(RUST, 1.5))
	for k in 10:
		var a := TAU * k / 10.0
		_beam(g, b * Vector3(sin(a) * 0.8, 0, cos(a) * 0.8), b * Vector3(sin(a) * (R - 0.3), 0, cos(a) * (R - 0.3)), 0.34, Geo.dim(TIMBER, 1.3 if k % 2 else 1.05))
		g.box(b * Geo.at(sin(a) * (R - 1.0), 0.0, cos(a) * (R - 1.0), a), Vector3(0.5, 0.42, 0.5), Geo.dim(IRON, 1.7))


func _chain(g: Geo, a: Vector3, b: Vector3) -> void:
	var n := int(a.distance_to(b) / 0.42)
	var d := (b - a).normalized()
	var x := d.cross(Vector3(0.707, 0, 0.707)).normalized()
	for i in n:
		var p := a.lerp(b, (i + 0.5) / n)
		var q := Basis(x, d, x.cross(d)) if i % 2 else Basis(x.cross(d), d, -x)
		g.box(Transform3D(q, p), Vector3(0.24, 0.46, 0.09), Geo.dim(IRON, 1.8 if i % 2 else 1.3))


## 巻き上げ小屋。窓に灯り、屋根に煙突
func _engine_house(g: Geo, b: Transform3D) -> void:
	for j in 6:
		for f in 2:
			var w := 4.6 if f == 0 else 3.8
			var q := b * Geo.at(0, 0, 0, f * PI / 2)
			g.box(q * Geo.at(0, 0.3 + j * 0.6 - 0.4, (3.8 if f == 0 else 4.6) / 2.0 - 0.1), Vector3(w, 0.56, 0.2), Geo.dim(TIMBER, r(0.65, 0.95)))
	g.box(b * Geo.at(0, -0.8, 0), Vector3(5.0, 1.0, 4.2), Geo.dim(ROCK, 1.1))
	g.box(b * Geo.at(-0.9, 1.7, 1.86), Vector3(1.1, 1.1, 0.14), FIRE)
	g.box(b * Geo.at(-0.9, 1.7, 1.95), Vector3(0.08, 1.1, 0.06), WOOD_DARK)
	g.box(b * Geo.at(-0.9, 1.7, 1.95), Vector3(1.1, 0.08, 0.06), WOOD_DARK)
	g.box(b * Geo.at(1.2, 1.1, 1.88), Vector3(1.2, 2.2, 0.12), Color(0.03, 0.022, 0.018, 0))
	g.box(b * Geo.at(2.26, 1.7, 0.2, PI / 2), Vector3(1.0, 1.0, 0.14), FIRE)
	for s in [-1, 1]:
		for i in 7:
			var z0 := 2.4 - i * 0.7
			var c := Geo.dim(RUST if i % 3 == 0 else Color(0.22, 0.215, 0.22, 0), r(0.85, 1.25))
			var e := [Vector3(s * 2.8, 3.0, z0), Vector3(s * 2.8, 3.0, z0 - 0.68), Vector3(0, 4.7, z0 - 0.68), Vector3(0, 4.7, z0)]
			if s == 1:
				g.quad(b * e[0], b * e[1], b * e[2], b * e[3], c)
			else:
				g.quad(b * e[3], b * e[2], b * e[1], b * e[0], c)
	g.tri(b * Vector3(-2.3, 3.2, 1.85), b * Vector3(2.3, 3.2, 1.85), b * Vector3(0, 4.6, 1.85), Geo.dim(TIMBER, 0.7))
	g.cyl(b * Geo.at(1.1, 3.4, -0.8), 0.34, 0.3, 3.0, 8, Geo.dim(IRON, 1.5))
	g.cyl(b * Geo.at(1.1, 6.4, -0.8), 0.45, 0.2, 0.4, 8, Geo.dim(IRON, 1.8))


# --- 置き物 ------------------------------------------------------------------

func _prop(p: Dictionary) -> void:
	var x: float = p["x"]
	var z: float = p["z"]
	var g := _g(solids, x, z)
	var b := Geo.at(x, _foot(x, z), z, p["a"])
	if _common(p, g, b):
		return
	match p["kind"]:
		"mouth":
			# 坑口。太い丸太の枠と、奥の暗がり
			for d in [-1, 1]:
				g.rod(b * Vector3(d * 1.95, 0, 0.35), b * Vector3(d * 1.75, 3.1, 0.35), 0.27, Geo.dim(TIMBER, 1.0), 7)
				g.rod(b * Vector3(d * 1.75, 2.0, 0.35), b * Vector3(d * 0.9, 3.0, 0.35), 0.13, Geo.dim(TIMBER, 0.85), 5)
			g.rod(b * Vector3(-2.6, 3.2, 0.35), b * Vector3(2.6, 3.3, 0.35), 0.29, Geo.dim(TIMBER, 1.1), 7)
			g.box(b * Geo.at(0, 1.5, -0.42), Vector3(4.0, 3.4, 0.1), Color(0.012, 0.010, 0.010, 0))
			g.box(b * Geo.at(0, 4.0, 0.3), Vector3(2.2, 0.7, 0.1), Geo.dim(TIMBER, 0.95))
			# つるはしを組んだ印
			for d in [-1, 1]:
				g.rod(b * Vector3(-d * 0.42, 3.75, 0.4), b * Vector3(d * 0.3, 4.22, 0.4), 0.035, Color(0.6, 0.45, 0.25, 0), 4)
				g.rod(b * Vector3(d * 0.12, 4.32, 0.4), b * Vector3(d * 0.52, 4.05, 0.4), 0.04, Geo.dim(IRON, 2.6), 4)
			g.rod(b * Vector3(0, 3.1, 0.5), b * Vector3(0, 2.75, 1.0), 0.02, IRON, 3)
			Shapes.lantern(g, b * Geo.at(0, 2.35, 1.0))
		"boulder":
			_boulder(g, b, p["s"], Geo.dim(ROCK, r(0.95, 1.2)))
		"fall":
			# 落ちてきた大岩と、つぶれた支柱
			var s: float = p["s"]
			_boulder(g, b * Geo.at(0.1, 0, 0), s * 0.85, Geo.dim(ROCK, 1.1))
			_boulder(g, b * Geo.at(-0.95 * s, 0, 0.3), s * 0.42, Geo.dim(ROCK, 1.25))
			_boulder(g, b * Geo.at(0.9 * s, 0, 0.35), s * 0.36, Geo.dim(ROCK, 0.95))
			g.rod(b * Vector3(-1.5, 0.1, 0.8), b * Vector3(0.4, 1.1, 0.5), 0.13, TIMBER, 6)
			g.rod(b * Vector3(0.5, 0.05, 1.0), b * Vector3(1.6, 0.3, 0.2), 0.12, Geo.dim(TIMBER, 0.85), 6)
			for i in 14:
				_boulder(g, b * Geo.at(r(-1.9, 1.9), 0, r(-0.6, 1.3)), r(0.08, 0.2), Geo.dim(ROCK, r(0.9, 1.3)))
		"prop":
			# かしいだ支柱。上はもう何も支えていない
			var k: float = p["lean"]
			g.rod(b.origin, b * Vector3(k * 2.4, 2.5, 0), 0.15, Geo.dim(TIMBER, 0.95), 6)
			g.rod(b * Vector3(k * 2.4 - 0.8, 2.5, 0), b * Vector3(k * 2.4 + 0.35, 2.62, 0), 0.13, Geo.dim(TIMBER, 1.1), 6)
			for i in 5:
				_boulder(g, b * Geo.at(r(-0.5, 0.5), 0, r(-0.4, 0.4)), r(0.1, 0.2), ROCK)
		"timbers":
			for i in 3:
				g.rod(b * Vector3(-1.1 + i * 0.07, 0.13, -0.28 + i * 0.27), b * Vector3(1.1, 0.13, -0.26 + i * 0.27), 0.13, Geo.dim(TIMBER, 0.8 + i * 0.14), 6)
			for i in 2:
				g.rod(b * Vector3(-0.95, 0.36, -0.14 + i * 0.27), b * Vector3(1.0, 0.36, -0.12 + i * 0.27), 0.13, Geo.dim(TIMBER, 1.0 + i * 0.12), 6)
		"ore_cart":
			_ore_cart(g, b * (Geo.at(0, 0.42, -0.1, 0, 0, 1.25) if p["tip"] else Transform3D.IDENTITY), p["tip"])
		"ore_pile":
			for i in 26:
				var a := r(0, TAU)
				var d: float = sqrt(rng.randf()) * p["s"]
				_boulder(g, b * Geo.at(sin(a) * d, (1.0 - d / p["s"]) * 0.42, cos(a) * d * 0.75), r(0.13, 0.27), COPPER if i % 4 == 0 else Geo.dim(ROCK, r(0.9, 1.35)))
		"sluice":
			# 鉱石のふるい: 傾いた木の樋
			for d in [-1, 1]:
				g.box(b * Geo.at(d * 0.42, 0.95, 0, 0, -0.28), Vector3(0.08, 0.3, 2.8), Geo.dim(TIMBER, 1.0))
				for zz in [-1.1, 1.1]:
					g.rod(b * Vector3(d * 0.42, 0, zz), b * Vector3(d * 0.42, 0.95 - zz * 0.28, zz), 0.06, Geo.dim(TIMBER, 0.75), 4)
			g.box(b * Geo.at(0, 0.88, 0, 0, -0.28), Vector3(0.8, 0.06, 2.8), Geo.dim(TIMBER, 0.75))
			for i in 9:
				_boulder(g, b * Geo.at(r(-0.3, 0.3), 0.92 + (i - 4) * 0.075, -(i - 4) * 0.27), 0.12, COPPER if i % 3 == 0 else ROCK)
		"brazier":
			g.cyl(b, 0.34, 0.2, 0.18, 8, IRON)
			g.cyl(b * Geo.at(0, 0.18, 0), 0.08, 0.08, 0.5, 6, IRON)
			g.lathe(b * Geo.at(0, 0.66, 0), [Vector2(0.14, 0.0), Vector2(0.44, 0.34), Vector2(0.48, 0.36), Vector2(0.36, 0.30)], 9, Geo.dim(IRON, 1.3))
			for k in 9:
				var a := TAU * k / 9.0
				var d := 0.2 if k % 2 else 0.08
				g.lathe(b * Geo.at(sin(a) * d, 0.9, cos(a) * d), [Vector2(0.12, 0.0), Vector2(0.09, r(0.12, 0.2)), Vector2(0, r(0.35, 0.62))], 5, Color(1.0, r(0.38, 0.62), 0.16, 0.95))


func _ore_cart(g: Geo, b: Transform3D, empty: bool) -> void:
	for d in [-1, 1]:
		g.quad(b * Vector3(d * 0.34, 0.32, d * 0.55), b * Vector3(d * 0.34, 0.32, -d * 0.55), b * Vector3(d * 0.48, 0.92, -d * 0.72), b * Vector3(d * 0.48, 0.92, d * 0.72), Geo.dim(IRON, 1.9))
		g.quad(b * Vector3(-d * 0.34, 0.32, d * 0.55), b * Vector3(d * 0.34, 0.32, d * 0.55), b * Vector3(d * 0.48, 0.92, d * 0.72), b * Vector3(-d * 0.48, 0.92, d * 0.72), Geo.dim(RUST, 1.3))
		g.box(b * Geo.at(d * 0.49, 0.92, 0), Vector3(0.07, 0.08, 1.5), Geo.dim(IRON, 2.3))
		g.box(b * Geo.at(0, 0.92, d * 0.73), Vector3(1.0, 0.08, 0.07), Geo.dim(IRON, 2.3))
		for z in [-0.36, 0.36]:
			g.cyl(b * Geo.at(d * 0.36, 0.17, z, 0, 0, PI / 2) * Geo.at(0, -0.04, 0), 0.17, 0.17, 0.08, 9, IRON)
	g.box(b * Geo.at(0, 0.29, 0), Vector3(0.7, 0.08, 1.15), WOOD_DARK)
	g.box(b * Geo.at(0, 0.5, 0), Vector3(0.76, 0.05, 1.2), Color(0.03, 0.03, 0.03, 0))
	if not empty:
		for i in 15:
			_boulder(g, b * Geo.at(r(-0.32, 0.32), 0.72, r(-0.52, 0.52)), r(0.15, 0.25), COPPER if i % 3 == 0 else Geo.dim(ROCK, r(0.9, 1.3)))


func _litter() -> void:
	for t in 700:
		var x := r(8, 64)
		var z := r(8, 44)
		if L.at(roundi(x), roundi(z)) != Layout.FLOOR or L.on_ramp(Vector2(x, z)):
			continue
		var y := L.level_at(roundi(x), roundi(z))
		if height_at(x, z) > y + 0.05:
			continue
		var g := _g(solids, x, z)
		_boulder(g, Geo.at(x, y - 0.01, z), r(0.04, 0.11), COPPER if t % 9 == 0 else Geo.dim(ROCK, r(0.9, 1.4)))
