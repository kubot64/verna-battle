extends "res://tools/land_build.gd"
## 止まらない歯車工場: 深い谷の上に組んだ鉄の床、動くベルト、まわる大歯車、火の見える炉、奥の大炉

const Works = preload("res://scenes/walk/gearworks_layout.gd")
const PLATE := Color(0.300, 0.265, 0.255, 0)
const DARK := Color(0.150, 0.130, 0.130, 0)
const RUST := Color(0.380, 0.215, 0.140, 0)
const BRICK := Color(0.420, 0.215, 0.150, 0)
const COPPER := Color(0.600, 0.320, 0.180, 0)
const BRASS := Color(0.680, 0.480, 0.190, 0)
const SOOT := Color(0.070, 0.058, 0.058, 0)
const FIRE := Color(1.0, 0.33, 0.07, 0.50)
const HOT := Color(1.0, 0.52, 0.15, 0.72)


func build() -> void:
	_ground()
	_slabs()
	_catwalk()
	_belt_beds()
	_belt_slats()
	_lines()
	_gears()
	_melt()
	_platform()
	_furnace_tower()
	for p in L.props:
		_prop(p)
	_litter()


func _foot(x: float, z: float) -> float:
	return L.ground(Vector2(x, z)) if L.walkable(roundi(x), roundi(z)) else 0.0


## 見えない裏と底を作らない箱（_block は南・東・上の3面だけ）
func _lump(g: Geo, c: Vector3, s: Vector3, col: Color) -> void:
	_block(g, c - s * 0.5, c + s * 0.5, col, 0.0)


# --- 床 ------------------------------------------------------------------------

func _floor_col(px: float, pz: float, x: int, z: int) -> Color:
	var b := 0.80 + 0.40 * wn(px + 40.0, pz, 0.33)
	# 煤と、こぼれた油
	var c := PLATE.lerp(RUST, smoothstep(0.55, 0.85, wn(px, pz + 13.0, 0.4)) * 0.6)
	for d in [[1, 0], [-1, 0], [0, 1], [0, -1]]:
		if L.at(x + d[0], z + d[1]) == Layout.VOID:
			b *= 0.86
	if Vector2(px, pz).distance_to(Works.PLAZA) < 6.4:
		b *= 0.88
	return Color(c.r * b, c.g * b, c.b * b, L.turf(x, z))


## 床の下の鉄の梁と、谷へ下りる柱。縁には低い手すり
func _slabs() -> void:
	for z in H:
		for x in W:
			if L.at(x, z) != Layout.FLOOR:
				continue
			var y := L.level_at(x, z)
			var g := _g(solids, x, z)
			var round_edge := Vector2(x, z).distance_to(Works.PLAZA) < 7.0 and x < 20
			for q in [Vector2i(0, 1), Vector2i(1, 0)]:
				var k := L.at(x + q.x, z + q.y)
				if k == Layout.FLOOR and absf(L.level_at(x + q.x, z + q.y) - y) < 0.05:
					continue
				var s: bool = q.y == 1
				var at := Vector3(x + q.x * 0.5, y, z + q.y * 0.5)
				var along := Vector3(1, 0, 0) if s else Vector3(0, 0, 1)
				_lump(g, at + Vector3(q.x, 0, q.y) * -0.05 + Vector3(0, -0.17, 0), Vector3(1.0 if s else 0.2, 0.34, 0.2 if s else 1.0), Geo.dim(RUST, r(0.75, 0.95)))
				_lump(g, at + Vector3(q.x, 0, q.y) * -0.15 + Vector3(0, -0.72, 0), Vector3(1.0 if s else 0.2, 0.76, 0.2 if s else 1.0), Geo.dim(DARK, r(0.8, 1.0)))
				_lump(g, at + Vector3(q.x, 0, q.y) * -0.08 + Vector3(0, -1.16, 0), Vector3(1.0 if s else 0.2, 0.16, 0.2 if s else 1.0), Geo.dim(RUST, 0.7))
				for e in [-0.25, 0.25]:
					g.ball(Transform3D(Basis.IDENTITY, at + along * e + Vector3(q.x, 0, q.y) * 0.05 + Vector3(0, -0.17, 0)), Vector3(0.05, 0.05, 0.05), 5, Geo.dim(BRASS, 0.8))
				# 斜めの筋かい
				if (x + z) % 2 == 0:
					g.rod(at - along * 0.5 + Vector3(0, -0.4, 0), at + along * 0.5 + Vector3(0, -1.1, 0), 0.05, Geo.dim(RUST, 0.8), 4)
				# 谷へ下りる柱
				if (x if s else z) % 4 == 0 and not round_edge:
					_lump(g, at + Vector3(q.x, 0, q.y) * -0.35 + Vector3(0, -6.0, 0), Vector3(0.42, 9.6, 0.42), Geo.dim(DARK, 1.15))
					for j in 4:
						_lump(g, at + Vector3(q.x, 0, q.y) * -0.35 + Vector3(0, -2.4 - j * 2.2, 0), Vector3(0.56, 0.22, 0.56), Geo.dim(RUST, 0.8))
				if k == Layout.VOID and not round_edge:
					_rail(g, at, along, (x if s else z))


func _rail(g: Geo, p: Vector3, along: Vector3, k: int) -> void:
	if k % 2 == 0:
		g.rod(p, p + Vector3(0, 0.52, 0), 0.035, Geo.dim(RUST, 0.9), 5)
		g.ball(Transform3D(Basis.IDENTITY, p + Vector3(0, 0.54, 0)), Vector3(0.055, 0.055, 0.055), 5, BRASS)
	g.rod(p - along * 0.5 + Vector3(0, 0.48, 0), p + along * 0.5 + Vector3(0, 0.48, 0), 0.026, Geo.dim(COPPER, 0.8), 4)


# --- 渡りとベルト -----------------------------------------------------------------

func _belt_at(x: int, z: int) -> bool:
	for b in L.look["belts"]:
		if (b["rect"] as Rect2).has_point(Vector2(x, z)):
			return true
	return false


## 下の火が透ける、格子の渡り
func _catwalk() -> void:
	for z in H:
		for x in W:
			if L.at(x, z) != Layout.BRIDGE or _belt_at(x, z):
				continue
			var y := L.level_at(x, z)
			var g := _g(solids, x, z)
			for k in 5:
				g.box(Geo.at(x - 0.4 + k * 0.2, y - 0.04, z), Vector3(0.085, 0.08, 1.0), Geo.dim(PLATE, r(0.85, 1.05)))
			for k in 2:
				g.box(Geo.at(x, y - 0.03, z - 0.25 + k * 0.5), Vector3(1.0, 0.07, 0.10), Geo.dim(PLATE, 1.15))
			for d in [-1, 1]:
				if L.at(x + d, z) == Layout.VOID:
					g.box(Geo.at(x + d * 0.47, y - 0.14, z), Vector3(0.14, 0.32, 1.0), Geo.dim(RUST, 0.9))
					_rail(g, Vector3(x + d * 0.47, y, z), Vector3(0, 0, 1), z)
			if z % 2 == 0:
				g.box(Geo.at(x, y - 0.26, z), Vector3(1.0, 0.2, 0.16), Geo.dim(DARK, 1.0))


## 傾きのあるベルトの上の点。t は流れる向きへ 0〜1、s は横
func _belt_frame(b: Dictionary) -> Array:
	var rect: Rect2 = b["rect"]
	var d: Vector2 = b["dir"]
	var c := rect.get_center()
	var half := absf(d.x) * rect.size.x / 2.0 + absf(d.y) * rect.size.y / 2.0
	var wide := absf(d.y) * rect.size.x / 2.0 + absf(d.x) * rect.size.y / 2.0
	var a := c - d * (half - 0.001)
	var e := c + d * (half - 0.001)
	return [Vector3(a.x, L.ground(a), a.y), Vector3(e.x, L.ground(e), e.y), Vector3(-d.y, 0, d.x), wide]


## ベルトを支える枠と、両はしのローラー
func _belt_beds() -> void:
	for b in L.look["belts"]:
		var f := _belt_frame(b)
		var a: Vector3 = f[0]
		var e: Vector3 = f[1]
		var side: Vector3 = f[2]
		var run := (e - a).normalized()
		var up := side.cross(run)
		if up.y < 0.0:
			up = -up
		var n := int(a.distance_to(e))
		for d in [-1, 1]:
			var o: Vector3 = side * d * (float(f[3]) - 0.09)
			for k in n:
				var p := a.lerp(e, (k + 0.5) / n) + o
				var g := _g(solids, p.x, p.z)
				var q := Transform3D(Basis(run, up, run.cross(up)), p + up * -0.12)
				g.box(q, Vector3(a.distance_to(e) / n, 0.44, 0.17), Geo.dim(RUST, r(0.85, 1.05)))
				g.box(q * Geo.at(0, 0.23, 0), Vector3(a.distance_to(e) / n, 0.05, 0.21), Geo.dim(BRASS, 0.75))
				g.ball(q * Geo.at(0, 0.0, 0.09), Vector3(0.05, 0.05, 0.05), 5, BRASS)
				g.ball(q * Geo.at(0, 0.0, -0.09), Vector3(0.05, 0.05, 0.05), 5, BRASS)
		# 下で回るローラーの軸と、谷へ下りる脚
		for k in range(1, n):
			var p: Vector3 = a.lerp(e, float(k) / n) - up * 0.36
			_g(solids, p.x, p.z).rod(p - side * (float(f[3]) + 0.05), p + side * (float(f[3]) + 0.05), 0.15, DARK, 8)
		for t in [0.25, 0.75]:
			for d in [-1, 1]:
				var p: Vector3 = a.lerp(e, t) + side * d * (float(f[3]) - 0.1)
				_lump(_g(solids, p.x, p.z), p + Vector3(0, -5.4, 0), Vector3(0.3, 10.0, 0.3), Geo.dim(DARK, 1.1))
		# はしの板。ベルトが出入りするすき間を隠す
		for p in [a, e]:
			var g := _g(solids, p.x, p.z)
			g.rod(p - side * float(f[3]) - up * 0.10, p + side * float(f[3]) - up * 0.10, 0.17, Geo.dim(RUST, 1.1), 9)


## 動く踏み板。1つの板ごとに同じ形なので、1枚ぶんずらしてくり返すと流れつづけて見える
func _belt_slats() -> void:
	for b in L.look["belts"]:
		var f := _belt_frame(b)
		var a: Vector3 = f[0]
		var e: Vector3 = f[1]
		var side: Vector3 = f[2]
		var run := (e - a).normalized()
		var up := side.cross(run)
		if up.y < 0.0:
			up = -up
		var pitch := 0.5
		var n := int(roundf(a.distance_to(e) / pitch))
		pitch = a.distance_to(e) / n
		var g := Geo.new()
		var w: float = float(f[3]) * 2.0 - 0.36
		for k in range(0, n):
			var p := a + run * (k * pitch) - up * 0.055
			var q := Transform3D(Basis(run, up, run.cross(up)), p)
			g.box(q * Geo.at(pitch * 0.5, 0, 0), Vector3(pitch - 0.05, 0.09, w), Geo.dim(DARK, 1.45))
			g.box(q * Geo.at(pitch * 0.5, 0.05, 0), Vector3(0.07, 0.05, w), Geo.dim(COPPER, 0.95))
			for d in [-1, 1]:
				g.box(q * Geo.at(pitch * 0.5, 0.05, d * w * 0.36), Vector3(0.26, 0.045, 0.09), Geo.dim(BRASS, 0.85))
		movers.append({"g": g, "step": run * pitch, "speed": float(L.look["belt_speed"]) / pitch})


## 飾りの搬送ベルト。両はしは機械の箱の中に隠れる
func _lines() -> void:
	for k in L.look["lines"].size():
		var q: Dictionary = L.look["lines"][k]
		var a: Vector3 = q["from"]
		var e: Vector3 = q["to"]
		var run := (e - a).normalized()
		var side := run.cross(Vector3.UP)
		var n := int(a.distance_to(e))
		for i in n:
			var p := a.lerp(e, (i + 0.5) / n)
			var g := _g(solids, clampf(p.x, 0, W), clampf(p.z, 0, H))
			var t := Transform3D(Basis(run, Vector3.UP, side), p)
			g.box(t * Geo.at(0, -0.09, 0), Vector3(1.0, 0.12, 0.92), Geo.dim(DARK, 1.3))
			for d in [-1, 1]:
				g.box(t * Geo.at(0, -0.08, d * 0.5), Vector3(1.0, 0.24, 0.10), Geo.dim(RUST, r(0.85, 1.05)))
			if i % 3 == 1:
				_lump(g, p + Vector3(0, -5.3, 0), Vector3(0.24, 10.0, 0.24), Geo.dim(DARK, 1.1))
		for p in [a, e]:
			var g := _g(solids, clampf(p.x, 0, W), clampf(p.z, 0, H))
			var t := Transform3D(Basis(run, Vector3.UP, side), p)
			g.box(t * Geo.at(0, 0.35, 0), Vector3(1.7, 1.5, 1.5), Geo.dim(PLATE, 0.9))
			g.box(t * Geo.at(0, 1.14, 0), Vector3(1.84, 0.12, 1.64), Geo.dim(RUST, 1.0))
			g.cyl(t * Geo.at(0, 1.2, 0), 0.22, 0.26, 0.6, 8, Geo.dim(COPPER, 0.8))
			for d in [-1, 1]:
				_rivets(g, t * Geo.at(0, 0.35, d * 0.76, 0 if d > 0 else PI), 1.4, 1.2)
		var m := Geo.new()
		var pitch := 1.6
		for i in int((a.distance_to(e) - 0.4) / pitch):
			var t := Transform3D(Basis(run, Vector3.UP, side), a + run * i * pitch)
			match k:
				0:
					# 組み立てる前の、人形の頭
					m.box(t * Geo.at(0, 0.02, 0), Vector3(0.62, 0.07, 0.62), Geo.dim(BRASS, 0.7))
					m.lathe(t * Geo.at(0, 0.05, 0), [Vector2(0.20, 0.0), Vector2(0.24, 0.16), Vector2(0.20, 0.33), Vector2(0, 0.38)], 8, COPPER)
					for d in [-1, 1]:
						m.cyl(t * Geo.at(d * 0.09, 0.20, -0.20, 0, -PI / 2), 0.055, 0.055, 0.05, 7, SOOT)
				1:
					# 刷り物も印もない、鉄の箱
					m.box(t * Geo.at(0, 0.29, 0, 0.08), Vector3(0.62, 0.56, 0.60), Geo.dim(PLATE, 1.0))
					m.box(t * Geo.at(0, 0.29, 0, 0.08), Vector3(0.66, 0.10, 0.64), Geo.dim(BRASS, 0.7))
				_:
					# 赤く焼けた鉄の棒
					m.rod(t * Vector3(-0.3, 0.10, -0.12), t * Vector3(0.3, 0.10, -0.12), 0.085, Color(1.0, 0.40, 0.12, 0.7), 6)
					m.rod(t * Vector3(-0.3, 0.10, 0.12), t * Vector3(0.3, 0.10, 0.12), 0.085, Color(1.0, 0.33, 0.10, 0.6), 6)
		movers.append({"g": m, "step": run * pitch, "speed": 0.9 / pitch})


## 向きが b の +z を向いた板に、ふちの鋲を打つ
func _rivets(g: Geo, b: Transform3D, w: float, h: float) -> void:
	for i in 4:
		for d in [-1, 1]:
			g.box(b * Geo.at(-w / 2 + w * i / 3.0, d * h / 2, 0.0, 0, 0, PI / 4), Vector3(0.07, 0.07, 0.04), Geo.dim(BRASS, 0.85))


# --- 歯車 ----------------------------------------------------------------------

func _gears() -> void:
	for q in L.look["turns"]:
		var g := Geo.new()
		var axis: Vector3 = q["axis"].normalized()
		var side := Vector3.UP.cross(axis)
		side = Vector3.RIGHT if side.length() < 0.01 else side.normalized()
		# 歯車の面の向きが y。角度 0 が side、PI/2 が上
		var b := Transform3D(Basis(side, axis, side.cross(axis)), q["at"])
		if q.has("ring"):
			_ring_gear(g, b, q["n"], q["t"])
		else:
			_gear(g, b, q["n"], q["t"], q["phase"], q["wide"])
		turns.append({"g": g, "at": q["at"], "axis": axis, "speed": q["speed"], "tower": q["tower"]})


## 角度 a の点（歯車の面の中）
func _on(b: Transform3D, a: float, rad: float, y: float) -> Vector3:
	return b * Vector3(cos(a) * rad, y, -sin(a) * rad)


## 1枚の歯車。n は歯の数、t は歯の大きさ
func _gear(g: Geo, b: Transform3D, n: int, t: float, phase: float, wide: float) -> void:
	var rad := n * t
	var h := wide / 2.0
	var iron := Geo.dim(PLATE, r(0.95, 1.15))
	var edge := Geo.dim(RUST, 1.05)
	var deep := t * 1.15
	var rin := rad * (0.74 if n > 14 else 0.62)
	var turn := func(a: float) -> Transform3D: return Transform3D(Basis(_on(b, a, 1, 0) - b.origin, b.basis.y, (_on(b, a, 1, 0) - b.origin).cross(b.basis.y)), b.origin)
	# 歯と、歯の下の輪
	for k in n:
		var a := phase + TAU * k / n
		var da := TAU / n / 2.0
		var p := [a - da, a + da]
		for s in [-1, 1]:
			var q := [_on(b, p[0], rin, h * s), _on(b, p[1], rin, h * s), _on(b, p[1], rad - deep, h * s), _on(b, p[0], rad - deep, h * s)]
			if s > 0:
				g.quad(q[0], q[3], q[2], q[1], iron)
			else:
				g.quad(q[0], q[1], q[2], q[3], Geo.dim(iron, 0.6))
		g.quad(_on(b, p[0], rad - deep, -h), _on(b, p[1], rad - deep, -h), _on(b, p[1], rad - deep, h), _on(b, p[0], rad - deep, h), Geo.dim(iron, 0.7))
		g.quad(_on(b, p[1], rin, -h), _on(b, p[0], rin, -h), _on(b, p[0], rin, h), _on(b, p[1], rin, h), Geo.dim(iron, 0.7))
		# 先の細い歯
		var c := edge if k % 2 else Geo.dim(edge, 0.9)
		var lo := da * 0.62
		var hi := da * 0.36
		var top := rad + t * 0.85
		var u := [_on(b, a - lo, rad - deep, h * 0.92), _on(b, a + lo, rad - deep, h * 0.92), _on(b, a + hi, top, h * 0.92), _on(b, a - hi, top, h * 0.92)]
		var v := [_on(b, a - lo, rad - deep, -h * 0.92), _on(b, a + lo, rad - deep, -h * 0.92), _on(b, a + hi, top, -h * 0.92), _on(b, a - hi, top, -h * 0.92)]
		g.quad(u[0], u[3], u[2], u[1], Geo.dim(c, 1.15))
		g.quad(v[0], v[1], v[2], v[3], Geo.dim(c, 0.6))
		g.quad(v[3], v[2], u[2], u[3], c)
		g.quad(v[2], v[1], u[1], u[2], Geo.dim(c, 0.8))
		g.quad(v[0], v[3], u[3], u[0], Geo.dim(c, 0.8))
	# 真鍮の帯
	g.torus(b * Geo.at(0, h, 0), (rin + rad - deep) / 2.0, t * 0.28, maxi(n, 16), 4, BRASS)
	# 腕と軸
	var arms := 6 if n > 14 else 4
	for k in arms:
		var m: Transform3D = turn.call(phase + TAU * k / arms)
		g.box(m * Geo.at(rin * 0.55, 0, 0), Vector3(rin * 0.98, wide * 0.55, rin * 0.20), Geo.dim(iron, 0.88))
		g.box(m * Geo.at(rin * 0.55, h * 0.62, 0), Vector3(rin * 0.92, wide * 0.10, rin * 0.09), Geo.dim(COPPER, 0.9))
	g.cyl(b * Geo.at(0, -h * 1.1, 0), rin * 0.34, rin * 0.34, wide * 1.1, 12, Geo.dim(RUST, 1.0))
	g.cyl(b * Geo.at(0, 0, 0), rin * 0.24, rin * 0.20, h * 1.7, 10, BRASS)
	for k in 6:
		g.ball(Transform3D(b.basis, _on(b, phase + TAU * k / 6.0, rin * 0.285, h * 1.02)), Vector3.ONE * rin * 0.04, 5, Geo.dim(BRASS, 1.1))


## 組み立て台をとりまく、横に寝た歯の輪
func _ring_gear(g: Geo, b: Transform3D, n: int, t: float) -> void:
	var rad := n * t
	for k in n:
		var a := TAU * k / n
		var da := TAU / n / 2.0
		var c := Geo.dim(PLATE, 1.05 if k % 2 else 0.92)
		g.quad(_on(b, a - da, 6.0, 0.18), _on(b, a - da, rad - 0.25, 0.18), _on(b, a + da, rad - 0.25, 0.18), _on(b, a + da, 6.0, 0.18), c)
		g.quad(_on(b, a - da, rad - 0.25, -0.35), _on(b, a + da, rad - 0.25, -0.35), _on(b, a + da, rad - 0.25, 0.18), _on(b, a - da, rad - 0.25, 0.18), Geo.dim(c, 0.65))
		var m := Transform3D(Basis(_on(b, a, 1, 0) - b.origin, b.basis.y, (_on(b, a, 1, 0) - b.origin).cross(b.basis.y)), b.origin)
		g.box(m * Geo.at(rad, -0.06, 0), Vector3(0.62, 0.42, da * rad * 0.95), Geo.dim(RUST, 1.1 if k % 2 else 0.95))
		if k % 2 == 0:
			g.box(m * Geo.at(rad - 0.75, 0.20, 0), Vector3(0.42, 0.06, 0.16), Geo.dim(BRASS, 0.9))


# --- 谷と火 --------------------------------------------------------------------

## 谷の底近くを流れる、溶けた鉄の溝
func _melt() -> void:
	var y := -4.6
	for x in range(30, 62):
		var g := _g(solids, x, 24)
		var j := r(-0.10, 0.10)
		var c := Color(1.0, 0.26 + j * 0.6, 0.04, 0.34 + j)
		g.quad(Vector3(x, y, 25.1), Vector3(x + 1, y, 25.1), Vector3(x + 1, y, 23.3), Vector3(x, y, 23.3), c)
		for q in [[25.35, 0.5], [23.05, 0.5]]:
			_lump(g, Vector3(x + 0.5, y + 0.05, q[0]), Vector3(1.0, 0.7, q[1]), Geo.dim(BRICK, r(0.6, 0.85)))
		# 流れの上に浮く、冷えかけた黒い皮
		for q in 3:
			g.box(Geo.at(x + r(0, 1), y + 0.02, r(23.4, 25.0), r(-0.5, 0.5)), Vector3(r(0.25, 0.7), 0.03, r(0.12, 0.35)), Geo.dim(SOOT, r(1.0, 2.0)))
		if x % 5 == 0:
			_lump(g, Vector3(x + 0.5, y - 4.0, 24.2), Vector3(0.8, 7.0, 2.2), Geo.dim(BRICK, 0.45))
	# 谷を横切る太い管
	for q in [[48.5, -2.6, 0.42], [34.6, -3.4, 0.5], [22.5, -2.4, 0.4]]:
		for k in 9:
			var a := Vector3(q[0], q[1], 8.0 + k * 5.4)
			_g(solids, q[0], clampf(a.z + 2, 0, H)).rod(a, a + Vector3(0, 0, 5.4), q[2], Geo.dim(COPPER, r(0.5, 0.7)), 9)
			_g(solids, q[0], clampf(a.z, 0, H)).rod(a, a + Vector3(0, 0, 0.35), q[2] * 1.25, Geo.dim(RUST, 0.7), 9)


# --- 組み立て台と大炉 --------------------------------------------------------------

func _platform() -> void:
	var c := Vector3(Works.PLAZA.x, 2.0, Works.PLAZA.y)
	var g := _g(solids, c.x, c.z)
	var ring := func(r0: float, r1: float, n: int, y: float, gap: float, col: Color) -> void:
		for i in n:
			var a0 := TAU * i / n
			var a1 := TAU * (i + 1.0 - gap) / n
			var u := Vector3(sin(a0), 0, cos(a0))
			var v := Vector3(sin(a1), 0, cos(a1))
			var up := Vector3(0, y, 0)
			g.quad(c + up + u * r1, c + up + v * r1, c + up + v * r0, c + up + u * r0, col)
	# 階段状の縁を隠す、鉄の輪
	ring.call(5.35, 6.55, 48, 0.015, 0.03, Geo.dim(PLATE, 0.95))
	ring.call(6.35, 6.6, 48, 0.03, 0.0, Geo.dim(BRASS, 0.7))
	ring.call(5.25, 5.42, 48, 0.03, 0.0, Geo.dim(COPPER, 0.8))
	ring.call(3.05, 3.2, 40, 0.012, 0.0, Geo.dim(COPPER, 0.7))
	ring.call(3.4, 4.9, 16, 0.010, 0.62, Geo.dim(DARK, 1.3))
	for i in 48:
		var a := TAU * i / 48.0
		var m := Transform3D(Basis.from_euler(Vector3(0, a, 0)), c)
		g.box(m * Geo.at(0, -0.24, 6.56), Vector3(0.88, 0.5, 0.12), Geo.dim(RUST, r(0.8, 1.0)))
	# 台をまん中で支える、太い軸
	g.lathe(Transform3D(Basis.IDENTITY, c + Vector3(0, -9.6, 0)), [Vector2(2.4, 0.0), Vector2(2.2, 6.0), Vector2(5.8, 8.6), Vector2(5.9, 9.1)], 20, Geo.dim(DARK, 1.1), Geo.dim(RUST, 0.7))


## 大炉。角ばった炉の胴に、組み合う大歯車と、火を吐く3本の煙突
func _furnace_tower() -> void:
	var g := _g(tower, 0, 0)
	var m := Geo.at(Works.TOWER.x, 0, Works.TOWER.y, PI / 4)
	# 根もと: れんがの大きな台
	g.box(m * Geo.at(0, 4.6, 0), Vector3(12.6, 14.0, 7.6), Geo.dim(BRICK, 0.62))
	for j in 13:
		var y := -1.6 + j * 1.0
		for k in 9:
			var x := -5.6 + k * 1.4 + (0.7 if j % 2 else 0.0)
			var bw := 1.32
			if j % 2 and k == 8:
				# 1段おきの、左はしの半分のれんが
				x = -5.95
				bw = 0.62
			if (absf(x) < 4.1 and y > 0.6 and y < 9.2):
				continue
			g.box(m * Geo.at(x, y + 0.5, 3.82), Vector3(bw, 0.92, 0.22), Geo.dim(BRICK, r(0.62, 0.98)))
		for k in 5:
			g.box(m * Geo.at(6.32, y + 0.5, -2.8 + k * 1.4 + (0.35 if j % 2 else 0.0)), Vector3(0.2, 0.92, 1.32), Geo.dim(BRICK, r(0.55, 0.85)))
			g.box(m * Geo.at(-6.32, y + 0.5, -2.8 + k * 1.4 + (0.35 if j % 2 else 0.0)), Vector3(0.2, 0.92, 1.32), Geo.dim(BRICK, r(0.5, 0.75)))
	# 火の口。奥が明るく、手前に鉄の格子
	for k in 12:
		var t := k / 11.0
		var y := 0.9 + k * 0.66
		var c := Color(1.0, 0.56, 0.17, 0.66).lerp(Color(0.80, 0.08, 0.01, 0.16), pow(t, 0.75))
		var half := minf(3.5, sqrt(maxf(3.7 * 3.7 - pow(maxf(y + 0.34 - 5.2, 0.0), 2.0), 0.04)))
		g.box(m * Geo.at(0, y, 3.95), Vector3(half * 2.0, 0.68, 0.10), Color(c.r, c.g, c.b, c.a * r(0.9, 1.1)))
	# 口の中で揺れる炎の形
	for k in 9:
		g.lathe(m * Geo.at(-2.9 + k * 0.72, 0.6, 3.98), [Vector2(0.42, 0.0), Vector2(0.34, r(0.8, 1.6)), Vector2(0, r(2.0, 3.6))], 5, Color(1.0, 0.50, 0.13, 0.62), Color(1.0, 0.40, 0.08, 0.5), 0.2)
	for k in 13:
		var a := PI * k / 12.0
		var p := Vector3(cos(a) * 3.95, 5.2 + sin(a) * 3.9, 4.15)
		g.box(m * Geo.at(p.x, p.y, p.z, 0, 0, a), Vector3(1.0, 0.98, 0.9), Geo.dim(BRICK, r(1.0, 1.25)))
	for d in [-1, 1]:
		for j in 5:
			g.box(m * Geo.at(d * 3.95, 0.3 + j * 1.0, 4.15), Vector3(1.0, 0.94, 0.9), Geo.dim(BRICK, r(1.0, 1.25)))
	g.box(m * Geo.at(0, -0.1, 4.7), Vector3(9.6, 0.7, 2.0), Geo.dim(PLATE, 0.95))
	for k in 6:
		g.box(m * Geo.at(-2.75 + k * 1.1, 3.9, 4.35), Vector3(0.24, 7.6 - absf(k - 2.5) * 0.7, 0.24), Geo.dim(DARK, 0.9))
	for y in [2.0, 4.6]:
		g.box(m * Geo.at(0, y, 4.40), Vector3(7.0, 0.26, 0.24), Geo.dim(DARK, 1.0))
	# 鉄の帯
	for y in [-0.6, 10.4, 11.5]:
		g.box(m * Geo.at(0, y, 0), Vector3(13.3, 0.62, 8.3), Geo.dim(PLATE, 1.0))
		for k in 13:
			g.ball(m * Geo.at(-6.2 + k * 1.03, y, 4.18), Vector3(0.17, 0.17, 0.12), 6, BRASS)
	# 胴: 上へすぼまる八角の炉
	var body := [Vector2(5.4, 11.6), Vector2(5.0, 14.6), Vector2(4.7, 17.8), Vector2(4.3, 21.0), Vector2(3.7, 24.0), Vector2(3.0, 26.0)]
	var o := m * Geo.at(0, 0, 0, PI / 8)
	g.lathe(o, body, 8, Geo.dim(PLATE, 0.80), Geo.dim(RUST, 0.78))
	for q in body:
		g.lathe(o, [Vector2(q.x + 0.02, q.y - 0.22), Vector2(q.x + 0.26, q.y - 0.18), Vector2(q.x + 0.26, q.y + 0.18), Vector2(q.x - 0.1, q.y + 0.22)], 8, Geo.dim(COPPER, 0.85))
	# 胴の継ぎ目からもれる火
	for j in 3:
		for k in [-2, -1, 1, 2]:
			var y := 20.0 + j * 2.2
			g.box(m * Geo.at(k * 0.95 * (1.0 - j * 0.12), y, 4.05 - j * 0.45 - absf(k) * 0.28, k * 0.16), Vector3(0.34, 0.9, 0.14), Color(1.0, 0.34, 0.07, 0.5))
	# 煙突
	for q in [[-2.6, 25.0, 34.2, 1.15], [2.4, 25.0, 31.4, 1.0], [0.2, 25.4, 29.6, 0.85]]:
		var c := m * Geo.at(q[0], 0, 0.4 if q[0] == 0.2 else -0.2)
		g.lathe(c, [Vector2(q[3] * 1.25, q[1] - 2.0), Vector2(q[3], q[1] + 2.0), Vector2(q[3] * 0.92, q[2] - 0.8), Vector2(q[3] * 1.2, q[2] - 0.6), Vector2(q[3] * 1.2, q[2]), Vector2(q[3] * 0.8, q[2])], 10, Geo.dim(BRICK, 0.8), Geo.dim(BRICK, 0.66))
		g.cyl(c * Geo.at(0, q[2] - 0.2, 0), q[3] * 0.78, q[3] * 0.78, 0.12, 10, HOT)
		for y in [q[1] + 2.4, (q[1] + q[2]) / 2.0 + 1.0]:
			g.torus(c * Geo.at(0, y, 0), q[3] * 0.98, 0.12, 12, 4, Geo.dim(PLATE, 1.1))
	# 両わきの湯釜と、胴へ上る太い管
	for d in [-1, 1]:
		var c := m * Geo.at(d * 8.6, 0, 1.6)
		g.lathe(c, [Vector2(2.0, -2.0), Vector2(2.2, 0.0), Vector2(2.2, 6.6), Vector2(1.7, 8.0), Vector2(0, 8.7)], 12, Geo.dim(COPPER, 0.72), Geo.dim(COPPER, 0.62))
		for y in [0.4, 3.4, 6.4]:
			g.torus(c * Geo.at(0, y, 0), 2.24, 0.16, 16, 4, Geo.dim(PLATE, 1.1))
		g.box(c * Geo.at(0, 1.7, 2.12), Vector3(1.5, 1.3, 0.3), Geo.dim(DARK, 1.0))
		g.box(c * Geo.at(0, 1.65, 2.30), Vector3(1.05, 0.80, 0.10), FIRE)
		for k in 3:
			g.box(c * Geo.at(-0.34 + k * 0.34, 1.65, 2.38), Vector3(0.09, 0.9, 0.08), DARK)
		_dial(g, c * Geo.at(0, 4.9, 2.2), 0.62, d * 0.8)
		var path := [Vector3(d * 8.6, 8.4, 1.6), Vector3(d * 8.6, 11.6, 1.6), Vector3(d * 7.4, 13.2, 1.4), Vector3(d * 4.6, 14.4, 1.0)]
		for k in 3:
			g.rod(m * path[k], m * path[k + 1], 0.52, Geo.dim(COPPER, 0.85), 10)
			g.ball(Transform3D(m.basis, m * path[k + 1]), Vector3.ONE * 0.62, 9, Geo.dim(RUST, 1.0))
		for k in 3:
			g.rod(m * Vector3(d * (5.0 + k * 0.42), 12.0, 3.6 - k * 0.2), m * Vector3(d * (3.6 + k * 0.40), 23.0, 2.8 - k * 0.3), 0.15, Geo.dim(BRASS, 0.7), 7)
		# 外側の、低い煙突
		var s := m * Geo.at(d * 12.0, 0, 0.4)
		g.lathe(s, [Vector2(1.5, -3.0), Vector2(1.2, 6.0), Vector2(1.0, 12.4 + d), Vector2(1.3, 12.6 + d), Vector2(1.3, 13.2 + d), Vector2(0.8, 13.2 + d)], 9, Geo.dim(BRICK, 0.7), Geo.dim(BRICK, 0.58))
		g.cyl(s * Geo.at(0, 13.0 + d, 0), 0.8, 0.8, 0.1, 9, FIRE)
		g.rod(m * Vector3(d * 10.6, 5.0, 1.6), m * Vector3(d * 12.0, 5.0, 0.6), 0.45, Geo.dim(COPPER, 0.8), 9)
	# 歯車の軸受け
	g.cyl(m * Geo.at(0, 17.4, 3.2, 0, PI / 2), 1.6, 1.4, 1.1, 14, Geo.dim(DARK, 1.2))


## 目盛りの付いた圧力計
func _dial(g: Geo, b: Transform3D, s: float, a: float) -> void:
	g.cyl(b * Geo.at(0, 0, 0, 0, PI / 2), s, s, 0.14, 14, BRASS)
	g.cyl(b * Geo.at(0, 0, 0.06, 0, PI / 2), s * 0.84, s * 0.84, 0.10, 14, Color(0.72, 0.64, 0.48, 0.06))
	for k in 7:
		var t := -2.1 + k * 0.7
		g.box(b * Geo.at(sin(t) * s * 0.66, cos(t) * s * 0.66, 0.17, 0, 0, -t), Vector3(s * 0.07, s * 0.2, 0.02), SOOT)
	g.box(b * Geo.at(sin(a) * s * 0.28, cos(a) * s * 0.28, 0.19, 0, 0, -a), Vector3(s * 0.10, s * 0.62, 0.03), Color(0.62, 0.10, 0.06, 0.1))


# --- 置き物 --------------------------------------------------------------------

func _prop(p: Dictionary) -> void:
	var x: float = p["x"]
	var z: float = p["z"]
	var g := _g(solids, x, z)
	var y: float = p["y"] if p.has("y") else _foot(x, z)
	var b := Geo.at(x, y, z, p["a"])
	if _common(p, g, b):
		return
	match p["kind"]:
		"furnace":
			_furnace(g, b, p["s"])
		"panel":
			_panel(g, b, p["w"], p["h"], p["look"])
		"stand":
			_stand(g, b, p["n"])
		"bench":
			_bench(g, b, p.has("n"))
		"boiler":
			var h: float = p["h"]
			g.lathe(b, [Vector2(0.44, 0.0), Vector2(0.47, 0.1), Vector2(0.47, h - 0.3), Vector2(0.34, h - 0.08), Vector2(0, h)], 10, Geo.dim(COPPER, 0.85), Geo.dim(COPPER, 0.74))
			for k in [0.18, h * 0.5, h - 0.34]:
				g.torus(b * Geo.at(0, k, 0), 0.475, 0.04, 12, 4, Geo.dim(PLATE, 1.1))
			g.rod(b * Vector3(0, h - 0.05, 0), b * Vector3(0, h + 0.35, 0), 0.07, Geo.dim(BRASS, 0.9), 6)
			g.torus(b * Geo.at(0, h + 0.36, 0), 0.15, 0.03, 9, 4, Color(0.55, 0.12, 0.08, 0))
			_dial(g, b * Geo.at(0.33, h * 0.68, 0.33, PI / 4), 0.16, 0.7)
		"coal":
			for k in 26:
				var a := r(0, TAU)
				var d := sqrt(rng.randf()) * 0.62
				_boulder(g, b * Geo.at(sin(a) * d, maxf(0.42 - d * 0.7, 0.0), cos(a) * d), r(0.12, 0.22), Geo.dim(SOOT, r(1.0, 1.9)))
			for k in 4:
				_boulder(g, b * Geo.at(r(-0.4, 0.4), 0.22, r(-0.4, 0.4)), 0.12, Color(1.0, 0.36, 0.08, 0.5))
			g.rod(b * Vector3(0.45, 0.25, 0.3), b * Vector3(0.85, 1.25, 0.05), 0.03, WOOD, 5)
			g.box(b * Geo.at(0.42, 0.17, 0.33, 0.4, 0.4), Vector3(0.28, 0.04, 0.34), Geo.dim(IRON, 2.0))
		"anvil":
			g.cyl(b, 0.30, 0.26, 0.36, 9, Geo.dim(WOOD, 0.8))
			g.box(b * Geo.at(0, 0.44, 0), Vector3(0.30, 0.18, 0.22), Geo.dim(IRON, 1.5))
			g.box(b * Geo.at(0, 0.60, 0), Vector3(0.66, 0.16, 0.30), Geo.dim(IRON, 2.0))
			g.lathe(b * Geo.at(0.32, 0.60, 0, 0, 0, -PI / 2), [Vector2(0.10, 0.0), Vector2(0.06, 0.18), Vector2(0, 0.32)], 6, Geo.dim(IRON, 1.9))
			g.box(b * Geo.at(-0.05, 0.71, 0, 0.3), Vector3(0.42, 0.07, 0.10), Color(1.0, 0.42, 0.12, 0.7))
		"gearpile":
			for q in [[0.0, 0.10, 0.0, 9, 0.052, 0.0], [0.34, 0.08, 0.26, 7, 0.045, 0.0], [-0.26, 0.24, 0.12, 8, 0.05, 0.9], [0.18, 0.27, -0.12, 7, 0.045, -0.5]]:
				_gear(g, b * Geo.at(q[0], q[1], q[2], q[3], q[5]), q[3], q[4], 0.0, 0.12)
		"press":
			# 打ち抜きの機械
			g.box(b * Geo.at(0, 0.24, 0), Vector3(1.0, 0.48, 0.85), Geo.dim(PLATE, 0.9))
			for d in [-1, 1]:
				g.box(b * Geo.at(d * 0.40, 0.98, -0.1), Vector3(0.18, 1.1, 0.42), Geo.dim(RUST, 0.95))
			g.box(b * Geo.at(0, 1.55, -0.1), Vector3(1.05, 0.34, 0.6), Geo.dim(PLATE, 1.05))
			g.cyl(b * Geo.at(0, 0.92, -0.1), 0.17, 0.17, 0.5, 9, BRASS)
			g.cyl(b * Geo.at(0, 0.80, -0.1), 0.27, 0.24, 0.16, 9, Geo.dim(IRON, 1.9))
			g.box(b * Geo.at(0, 0.51, 0.02), Vector3(0.5, 0.06, 0.4), Color(1.0, 0.40, 0.12, 0.6))
			_gear(g, b * Geo.at(0.60, 1.5, -0.1, 0, 0, -PI / 2), 9, 0.045, 0.0, 0.12)
		"brazier":
			g.cyl(b, 0.42, 0.34, 0.22, 8, Geo.dim(PLATE, 0.9))
			g.cyl(b * Geo.at(0, 0.2, 0), 0.13, 0.11, 0.75, 7, Geo.dim(RUST, 1.0))
			g.lathe(b * Geo.at(0, 0.92, 0), [Vector2(0.12, 0.0), Vector2(0.44, 0.24), Vector2(0.48, 0.36), Vector2(0.38, 0.34), Vector2(0, 0.26)], 10, Geo.dim(COPPER, 0.9))
			for k in 7:
				var a := TAU * k / 6.0
				var d := 0.24 if k < 6 else 0.0
				g.lathe(b * Geo.at(sin(a) * d, 1.15, cos(a) * d, a, 0.12), [Vector2(0.12, 0.0), Vector2(0.10, 0.16), Vector2(0, 0.46 if k < 6 else 0.72)], 5, HOT if k == 6 else FIRE)


## 壁の炉。厚いれんがの口の中で火が燃える
func _furnace(g: Geo, b: Transform3D, s: float) -> void:
	var m := b * Transform3D(Basis.from_scale(Vector3.ONE * s), Vector3.ZERO)
	g.box(m * Geo.at(0, 0.7, -0.35), Vector3(2.9, 3.0, 1.3), Geo.dim(BRICK, 0.6))
	for j in 5:
		for k in 5:
			var x := -1.2 + k * 0.6 + (0.0 if j % 2 else 0.12)
			if absf(x) < 0.85 and j < 4:
				continue
			g.box(m * Geo.at(x, 0.0 + j * 0.42 + 0.2, 0.30), Vector3(0.56, 0.38, 0.12), Geo.dim(BRICK, r(0.7, 1.05)))
	g.box(m * Geo.at(0, 0.72, 0.31), Vector3(1.5, 1.30, 0.06), Color(0.95, 0.20, 0.03, 0.26))
	g.box(m * Geo.at(0, 0.52, 0.35), Vector3(1.2, 0.80, 0.06), FIRE)
	g.box(m * Geo.at(0, 0.34, 0.39), Vector3(0.9, 0.42, 0.06), HOT)
	for k in 9:
		var a := PI * k / 8.0
		g.box(m * Geo.at(cos(a) * 0.86, 0.80 + sin(a) * 0.80, 0.40, 0, 0, a), Vector3(0.30, 0.31, 0.32), Geo.dim(BRICK, r(1.05, 1.3)))
	for d in [-1, 1]:
		for j in 2:
			g.box(m * Geo.at(d * 0.86, 0.16 + j * 0.36, 0.40), Vector3(0.30, 0.33, 0.32), Geo.dim(BRICK, r(1.05, 1.3)))
	for k in 4:
		g.box(m * Geo.at(-0.48 + k * 0.32, 0.66, 0.50), Vector3(0.06, 1.20 - absf(k - 1.5) * 0.12, 0.06), DARK)
	g.box(m * Geo.at(0, 2.16, -0.32), Vector3(3.1, 0.2, 1.5), Geo.dim(PLATE, 1.05))
	for k in 5:
		g.ball(m * Geo.at(-1.3 + k * 0.65, 2.16, 0.44), Vector3(0.07, 0.07, 0.05), 5, BRASS)
	# 煙の管
	g.lathe(m * Geo.at(0.6, 2.2, -0.5), [Vector2(0.42, 0.0), Vector2(0.30, 0.3), Vector2(0.28, 1.0), Vector2(0.36, 1.05), Vector2(0.36, 1.25), Vector2(0, 1.25)], 9, Geo.dim(RUST, 0.9))


## 鉄板を鋲で継いだ壁。look: p 管、d と D 荷の扉（左右）、g 圧力計、G 歯車の並ぶ枠
func _panel(g: Geo, b: Transform3D, w: float, h: float, how: String) -> void:
	g.box(b * Geo.at(0, h / 2 - 0.3, -0.28), Vector3(w, h + 0.6, 0.5), Geo.dim(PLATE, r(0.62, 0.74)))
	for d in [-1, 1]:
		g.box(b * Geo.at(d * (w / 2 - 0.09), h / 2, 0.02), Vector3(0.18, h, 0.16), Geo.dim(RUST, 0.85))
	for y in [0.12, h - 0.1]:
		g.box(b * Geo.at(0, y, 0.0), Vector3(w, 0.2, 0.18), Geo.dim(RUST, 0.95))
	_rivets(g, b * Geo.at(0, h / 2, 0.01), w - 0.5, h - 0.6)
	match how:
		"p":
			for k in 3:
				var x := -w * 0.28 + k * w * 0.28
				var c := Geo.dim([COPPER, BRASS, RUST][k], 0.9)
				g.rod(b * Vector3(x, 0.0, 0.2), b * Vector3(x, h * (0.62 + 0.12 * k), 0.2), 0.10, c, 7)
				g.rod(b * Vector3(x, h * (0.62 + 0.12 * k), 0.2), b * Vector3(w / 2 - 0.1, h * (0.62 + 0.12 * k), 0.2), 0.10, c, 7)
				g.ball(b * Geo.at(x, h * (0.62 + 0.12 * k), 0.2), Vector3.ONE * 0.13, 6, c)
			g.torus(b * Geo.at(-w * 0.28, h * 0.38, 0.34, 0, PI / 2), 0.17, 0.035, 9, 4, Color(0.55, 0.12, 0.08, 0))
		"g":
			_dial(g, b * Geo.at(-w * 0.18, h * 0.58, 0.06), 0.34, 0.9)
			_dial(g, b * Geo.at(w * 0.22, h * 0.50, 0.06), 0.24, -0.6)
			g.rod(b * Vector3(-w * 0.18, h * 0.45, 0.1), b * Vector3(-w * 0.18, 0.1, 0.1), 0.05, BRASS, 5)
			g.rod(b * Vector3(w * 0.22, h * 0.42, 0.1), b * Vector3(w * 0.22, 0.1, 0.1), 0.05, BRASS, 5)
		"d", "D":
			# 半分だけ巻き上がった、荷の扉
			for j in 5:
				g.box(b * Geo.at(0, h - 0.4 - j * 0.24, 0.05), Vector3(w - 0.36, 0.21, 0.12), Geo.dim(PLATE, r(1.0, 1.2)))
			g.box(b * Geo.at(0, (h - 1.6) / 2, 0.0), Vector3(w - 0.36, h - 1.6, 0.04), Geo.dim(SOOT, 0.8))
			g.box(b * Geo.at(0, h - 1.62, 0.10), Vector3(w - 0.30, 0.12, 0.16), BRASS)
			# クランツの印: 歯車に3本の煙突
			if how == "d":
				var t := b * Geo.at(w / 2, h + 0.36, 0.0)
				g.box(t * Geo.at(0, 0, -0.05), Vector3(2.0, 0.9, 0.14), Geo.dim(RUST, 0.9))
				_gear(g, t * Geo.at(0, 0, 0.08, 0, PI / 2), 10, 0.036, 0.0, 0.10)
				for k in 3:
					g.box(t * Geo.at(-0.62 - k * 0.12, -0.06 + k * 0.05, 0.05), Vector3(0.08, 0.36 + k * 0.10, 0.05), BRASS)
					g.box(t * Geo.at(0.62 + k * 0.12, -0.06 + k * 0.05, 0.05), Vector3(0.08, 0.36 + k * 0.10, 0.05), BRASS)
		"G":
			g.box(b * Geo.at(0, h / 2, 0.0), Vector3(0.14, h, 0.2), Geo.dim(RUST, 0.8))
			g.rod(b * Vector3(-w / 2, 0.5, 0.1), b * Vector3(w / 2, 0.5, 0.1), 0.07, COPPER, 6)


## 吊り台に掛かった、作りかけの人形。n が大きいほど仕上がっている
func _stand(g: Geo, b: Transform3D, n: int) -> void:
	g.cyl(b, 0.40, 0.36, 0.10, 9, Geo.dim(PLATE, 1.0))
	g.rod(b * Vector3(0, 0.1, -0.26), b * Vector3(0, 1.72, -0.26), 0.045, Geo.dim(RUST, 1.0), 5)
	g.rod(b * Vector3(0, 1.72, -0.26), b * Vector3(0, 1.72, 0.02), 0.04, Geo.dim(RUST, 1.0), 5)
	g.rod(b * Vector3(0, 1.72, 0.0), b * Vector3(0, 1.40, 0.0), 0.02, Geo.dim(IRON, 1.8), 4)
	# 胴
	g.lathe(b, [Vector2(0.16, 0.62), Vector2(0.25, 0.72), Vector2(0.27, 0.98), Vector2(0.13, 1.08), Vector2(0, 1.08)], 7, Geo.dim(COPPER, 0.85))
	g.cyl(b * Geo.at(0, 0.88, 0.24, 0, PI / 2), 0.10, 0.10, 0.04, 8, SOOT)
	if n >= 1:
		g.lathe(b * Geo.at(0, 1.10, 0), [Vector2(0.15, 0.0), Vector2(0.19, 0.12), Vector2(0.15, 0.27), Vector2(0, 0.31)], 8, Geo.dim(BRASS, 0.8))
		for d in [-1, 1]:
			g.cyl(b * Geo.at(d * 0.07, 1.25, 0.15, 0, PI / 2), 0.045, 0.045, 0.05, 6, SOOT)
	for d in [-1, 1]:
		if n >= 2 or d == 1:
			g.rod(b * Vector3(d * 0.31, 0.98, 0), b * Vector3(d * 0.35, 0.62, 0.05), 0.05, Geo.dim(PLATE, 1.1), 5)
			g.ball(b * Geo.at(d * 0.35, 0.58, 0.05), Vector3.ONE * 0.08, 6, Geo.dim(BRASS, 0.8))
		if n >= 1:
			g.rod(b * Vector3(d * 0.11, 0.62, 0), b * Vector3(d * 0.12, 0.22, 0.02), 0.055, Geo.dim(PLATE, 1.0), 5)


func _bench(g: Geo, b: Transform3D, long_one: bool) -> void:
	g.box(b * Geo.at(0, 0.70, 0), Vector3(1.7, 0.10, 0.80), WOOD)
	for d in [-1, 1]:
		for e in [-1, 1]:
			g.box(b * Geo.at(d * 0.74, 0.33, e * 0.30), Vector3(0.10, 0.66, 0.10), WOOD_DARK)
	g.box(b * Geo.at(0, 0.24, 0), Vector3(1.5, 0.06, 0.62), WOOD_DARK)
	_gear(g, b * Geo.at(-0.52, 0.80, 0.08), 8, 0.030, 0.0, 0.08)
	g.lathe(b * Geo.at(0.05, 0.75, -0.05), [Vector2(0.14, 0.0), Vector2(0.18, 0.12), Vector2(0.14, 0.25), Vector2(0, 0.29)], 8, Geo.dim(BRASS, 0.85))
	g.rod(b * Vector3(0.35, 0.79, 0.2), b * Vector3(0.72, 0.79, -0.05), 0.035, Geo.dim(IRON, 2.4), 5)
	g.box(b * Geo.at(0.74, 0.79, -0.07, 0.6), Vector3(0.16, 0.06, 0.13), Geo.dim(IRON, 2.4))
	if long_one:
		for d in [0, 1]:
			g.rod(b * Vector3(0.25 + d * 0.22, 0.79, -0.28), b * Vector3(0.22 + d * 0.22, 0.79, 0.08), 0.05, Geo.dim(COPPER, 0.9), 5)
	else:
		_boulder(g, b * Geo.at(-0.1, 0.27, 0), 0.16, Geo.dim(IRON, 1.8))


func _litter() -> void:
	for t in 520:
		var x := r(6, W - 4)
		var z := r(8, H - 4)
		if L.at(roundi(x), roundi(z)) != Layout.FLOOR or Vector2(x, z).distance_to(Works.PLAZA) < 5.2:
			continue
		var y := L.level_at(roundi(x), roundi(z))
		var g := _g(solids, x, z)
		if t % 9 == 0:
			_gear(g, Geo.at(x, y + 0.03, z, r(0, 3), r(-0.1, 0.1)), 7, r(0.012, 0.022), 0.0, 0.05)
		elif t % 5 == 0:
			g.rod(Vector3(x, y + 0.03, z), Vector3(x + r(-0.25, 0.25), y + 0.03, z + r(-0.25, 0.25)), 0.03, Geo.dim(BRASS, 0.8), 4)
		else:
			_boulder(g, Geo.at(x, y - 0.01, z), r(0.03, 0.08), Geo.dim(SOOT, r(1.2, 2.6)))
