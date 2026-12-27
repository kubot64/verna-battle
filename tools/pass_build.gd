extends "res://tools/land_build.gd"
## 凍てつく峠道: 雪の棚、つり橋、松、野営地、奥の凍った大滝

const Pass = preload("res://scenes/walk/pass_layout.gd")
const ROCK := Color(0.215, 0.245, 0.310, 0)
const SNOW := Color(0.80, 0.87, 0.97, 0)
const TRACK := Color(0.50, 0.565, 0.675, 0)
const ICE := Color(0.44, 0.64, 0.80, 0)
const TIMBER := Color(0.36, 0.255, 0.165, 0)
const PINE := Color(0.075, 0.150, 0.125, 0)
const FIRE := Color(1.0, 0.52, 0.18, 0.8)
const CLOTH := [Color(0.62, 0.13, 0.11, 0), Color(0.68, 0.46, 0.13, 0), Color(0.12, 0.36, 0.44, 0)]
## 雪の山: x, z, 半径x, 半径z, 高さ
const MASSES := [
	[56.0, 48.0, 6.4, 7.0, 5.0], [56.5, 34.0, 7.0, 8.0, 8.5], [51.0, 20.0, 8.0, 6.0, 9.0], [35.0, 41.0, 2.6, 2.4, -7.0],
	[30.0, 47.0, 3.4, 3.2, -6.5], [36.0, 56.0, 3.0, 3.4, -6.0], [20.0, 44.0, 5.0, 4.0, -5.0], [8.4, 38.0, 4.6, 5.0, 4.0], [5.4, 27.0, 4.4, 5.4, 6.5], [7.0, 8.0, 7.5, 7.5, 1.0], [46.0, 63.0, 6.0, 2.6, -4.0], [24.0, 38.0, 2.6, 2.0, -6.0],
]


func build() -> void:
	_land()
	_ground()
	_planks(true, TIMBER, 0.0, _rope_rail)
	_steps()
	_fall()
	for p in L.props:
		_prop(p)
	_woods()
	_litter()


# --- 雪と岩 --------------------------------------------------------------------

func _wild(x: float, z: float) -> float:
	var y := -14.0
	for m in MASSES:
		var d := Vector2((x - m[0]) / m[2], (z - m[1]) / m[3]).length()
		y = maxf(y, lerpf(-14.0, m[4], smoothstep(1.35, 0.66, d)))
	return lerpf(-14.0, y, smoothstep(W + 0.0, W - 3.5, x + 0.6 * wn(x, z, 0.5)))


func _skip(x: float, z: float) -> bool:
	return Vector2(x, z).distance_to(Pass.TOWER - Pass.OUT * 1.6) < 4.6


func _land_col(x: float, y: float, z: float, up: float) -> Color:
	var k := r(0.84, 1.12) * (0.76 + 0.46 * wn(x, z, 0.6))
	var rock := Geo.dim(ROCK, k * lerpf(0.8, 1.1, clampf(up, 0.0, 1.0)))
	# 平らな所と、岩の段に雪がのる
	var s := smoothstep(0.50, 0.72, up + (wn(x * 0.7 + y * 0.5, z * 0.7, 1.0) - 0.5) * 0.35)
	return rock.lerp(Geo.dim(SNOW, lerpf(0.86, 1.04, k)), s)


func _step_col(x: float, z: float) -> Color:
	return Geo.dim(ROCK.lerp(SNOW, 0.42), r(0.85, 1.1) * (0.85 + 0.3 * wn(x, z, 0.7)))


func _floor_col(px: float, pz: float, _x: int, _z: int) -> Color:
	var p := Vector2(px, pz)
	var b := 0.84 + 0.30 * wn(px + 40.0, pz, 0.33)
	# 滝つぼは、ひびの走る氷。ふちには雪が吹きだまる
	var pool := p.distance_to(Pass.PLAZA) + (wn(px, pz, 0.7) - 0.5) * 1.6
	if pool < 5.0:
		var crack := smoothstep(0.045, 0.0, absf(wn(px + 3.0, pz * 1.1, 0.5) - 0.5)) + smoothstep(0.035, 0.0, absf(wn(px * 1.3, pz + 30.0, 0.62) - 0.47))
		var ice := Color(0.21, 0.40, 0.545).lerp(Color(0.62, 0.80, 0.92), minf(crack, 1.0) * 0.8)
		var c := ice.lerp(SNOW, smoothstep(3.7, 5.0, pool))
		return Color(c.r * b, c.g * b, c.b * b, 1.0)
	# 踏み跡
	var d := 9.0
	for i in Pass.TRAIL.size() - 1:
		d = minf(d, Geometry2D.get_closest_point_to_segment(p, Pass.TRAIL[i], Pass.TRAIL[i + 1]).distance_to(p))
	d += (wn(px, pz + 13.0, 0.8) - 0.5) * 0.9
	var c := TRACK.lerp(SNOW, smoothstep(0.35, 1.05, d))
	return Color(c.r * b, c.g * b, c.b * b, 1.0)


# --- つり橋 --------------------------------------------------------------------

## 縄の手すり。ところどころに布の切れはしが結んである
func _rope_rail(g: Geo, p: Vector3, along: Vector3, i: int, _legs: float) -> void:
	var a := p - along * 0.5
	var sag := func(t: float) -> float: return 0.86 - 0.13 * sin(PI * fposmod(t, 1.0))
	g.rod(a + Vector3(0, -0.1, 0), a + Vector3(0, 0.90, 0), 0.055, Geo.dim(TIMBER, 0.8), 5)
	g.ball(Transform3D(Basis.IDENTITY, a + Vector3(0, 0.92, 0)), Vector3(0.085, 0.06, 0.085), 6, SNOW)
	for k in 4:
		var t0 := k / 4.0
		var t1 := (k + 1) / 4.0
		var q0: Vector3 = a + along * t0 + Vector3(0, sag.call(t0), 0)
		var q1: Vector3 = a + along * t1 + Vector3(0, 0.86 if k == 3 else sag.call(t1), 0)
		g.rod(q0, q1, 0.03, ROPE, 4)
		if k in [1, 2]:
			g.rod(q0, Vector3(q0.x, a.y, q0.z), 0.016, Geo.dim(ROPE, 0.75), 3)
	if i % 2 == 0:
		var q := a + along * 0.5 + Vector3(0, 0.72, 0)
		var c: Color = CLOTH[(i / 2) % 3]
		var e := along * 0.10
		for s in [1.0, -1.0]:
			g.quad(q - e * s, q + e * s, q + e * s + Vector3(0.05, -0.30, 0.05), q - e * s + Vector3(0.05, -0.36, 0.05), Geo.dim(c, 1.0 if s > 0 else 0.8))


# --- 凍った滝 ------------------------------------------------------------------

func _crag(g: Geo, b: Transform3D, w: float, h: float) -> void:
	# ごつごつした岩の柱。段の上に雪がのる
	var n := 9
	var rows := [[0.0, 1.0], [0.16, 0.97], [0.21, 0.84], [0.40, 0.82], [0.45, 0.68], [0.64, 0.64], [0.69, 0.48], [0.85, 0.42], [0.93, 0.24], [1.0, 0.07]]
	var ring: Array = []
	var bias: Array[float] = []
	for i in n:
		bias.append(r(0.80, 1.12))
	for q in rows:
		var line: Array[Vector3] = []
		for i in n:
			var a := TAU * i / n
			var d: float = w * q[1] * bias[i] * r(0.90, 1.08)
			line.append(b * Vector3(sin(a) * d, h * q[0] + r(-0.035, 0.035) * h * (1.0 if q[0] > 0.0 else 0.0), cos(a) * d * 0.9))
		ring.append(line)
	for k in rows.size() - 1:
		for i in n:
			var j := (i + 1) % n
			for q in [[ring[k][i], ring[k][j], ring[k + 1][j]], [ring[k][i], ring[k + 1][j], ring[k + 1][i]]]:
				var up: float = (q[1] - q[0]).cross(q[2] - q[0]).normalized().y
				var c := Geo.dim(ROCK, r(0.78, 1.15)).lerp(Geo.dim(SNOW, r(0.88, 1.02)), smoothstep(0.30, 0.52, up))
				g.tri(q[0], q[1], q[2], c)
	for i in n:
		g.tri(ring[-1][i], ring[-1][(i + 1) % n], b * Vector3(0, h * 1.03, 0), SNOW)


func _fall() -> void:
	var g := _g(tower, 0, 0)
	var m := Geo.at(Pass.TOWER.x, 1.5, Pass.TOWER.y, PI / 4)
	# 両わきと奥の岩山
	for q in [[-9.0, -1.4, 4.2, 25.0], [9.2, -1.6, 4.4, 28.0], [-13.6, 0.4, 3.8, 17.0], [14.0, 0.0, 3.8, 19.0], [-6.8, 1.8, 2.3, 13.0], [7.0, 1.9, 2.4, 11.0], [-11.0, 3.2, 2.6, 8.5], [11.4, 3.0, 2.8, 9.5], [-4.0, -7.0, 5.0, 29.0], [4.6, -7.4, 5.2, 31.0], [-7.2, 4.2, 1.5, 4.2], [7.6, 4.3, 1.6, 4.6]]:
		_crag(g, m * Geo.at(q[0], -1.6, q[1], r(0, 1)), q[2], q[3] + 1.6)
	# 滝の足もとの雪
	g.lathe(m * Geo.at(0, -5.6, 0.2, 0.2), [Vector2(8.6, 0.0), Vector2(8.2, 3.4)], 13, Geo.dim(ROCK, 0.9), null, 0.8)
	g.lathe(m * Geo.at(0, -5.6, 0.2, 0.2), [Vector2(8.2, 3.4), Vector2(6.8, 4.6), Vector2(0, 5.0)], 13, Geo.dim(SNOW, 0.8), null, 0.8)
	# 氷の段: 上の縁の高さ、下の高さ、奥行き、半分の幅
	var tiers := [[25.5, 15.6, -2.4, 4.4], [16.4, 7.4, -0.6, 5.3], [8.2, -0.6, 1.4, 6.0]]
	for t in tiers:
		var hi: float = t[0]
		var lo: float = t[1]
		var z: float = t[2]
		var w: float = t[3]
		# 裏の青い氷
		g.quad(m * Vector3(-w, lo - 1.0, z - 0.9), m * Vector3(w, lo - 1.0, z - 0.9), m * Vector3(w, hi, z - 0.9), m * Vector3(-w, hi, z - 0.9), Color(0.14, 0.34, 0.52, 0.10))
		var x := -w
		while x < w:
			var rad := r(0.34, 0.86)
			var top := hi + r(-0.5, 0.5) - absf(x) * 0.10
			var foot := lo + r(-1.6, 1.2)
			var bright := r(0.0, 1.0)
			var c := ICE.lerp(Color(0.80, 0.92, 0.98, 0), bright * 0.75)
			c.a = 0.05 + 0.13 * pow(r(0.0, 1.0), 2.0) + (0.07 if absf(x) < 1.6 else 0.0)
			var len := top - foot
			# 上は丸く盛り上がり、下へ細くなって垂れる
			g.lathe(m * Geo.at(x + rad * 0.4, foot, z + r(-0.45, 0.45), r(0, 1)), [Vector2(0.0, -r(0.6, 2.0)), Vector2(rad * 0.42, len * 0.10), Vector2(rad * r(0.65, 0.9), len * 0.38), Vector2(rad * r(0.85, 1.05), len * 0.72), Vector2(rad * 1.05, len * 0.94), Vector2(rad * 0.4, len)], 7, c, Color(c.r * 1.08, c.g * 1.05, c.b * 1.02, c.a * 0.7))
			x += rad * r(0.75, 1.15)
		# 段のへりの雪と、つらら
		for i in 15:
			var u := lerpf(-w - 0.4, w + 0.4, (i + 0.5) / 15.0)
			g.ball(m * Geo.at(u, hi - absf(u) * 0.10 + 0.1, z - 0.15), Vector3(r(0.6, 0.85), r(0.3, 0.5), r(0.7, 1.0)), 7, Geo.dim(SNOW, r(0.92, 1.05)))
		for i in 24:
			var u := r(-w - 0.6, w + 0.6)
			var h := r(0.8, 2.8)
			g.lathe(m * Geo.at(u, hi - 0.3 - h, z + r(0.55, 0.95)), [Vector2(0, 0), Vector2(r(0.09, 0.2), h)], 5, Color(0.70, 0.86, 0.95, 0.10))
	# 滝つぼにできた、氷の盛り上がり
	for i in 26:
		var a := r(-1.45, 1.45)
		var d := r(2.6, 4.8)
		var s := r(0.5, 1.25)
		g.lathe(m * Geo.at(sin(a) * d * 1.45, -0.4, 1.0 + cos(a) * d, r(0, 3), r(-0.12, 0.2)), [Vector2(s * 0.8, 0.0), Vector2(s * 0.72, s * 0.7), Vector2(s * 0.35, s * 1.5), Vector2(0, s * 1.9)], 6, ICE.lerp(SNOW, r(0.1, 0.8)) + Color(0, 0, 0, 0.05))


# --- 置き物 --------------------------------------------------------------------

func _tree(g: Geo, b: Transform3D, s: float) -> void:
	g.cyl(b, 0.13 * s, 0.09 * s, 0.7 * s, 6, Geo.dim(TIMBER, 0.6))
	var y := 0.45 * s
	for k in 4:
		var w := (0.92 - k * 0.19) * s
		var h := (0.86 - k * 0.06) * s
		var t := b * Geo.at(r(-0.03, 0.03), y, r(-0.03, 0.03), r(0, 2), r(-0.05, 0.05))
		var c := Geo.dim(PINE, r(0.85, 1.25))
		g.lathe(t, [Vector2(0.1 * s, 0.06 * s), Vector2(w, 0.0), Vector2(w * 0.12, h)], 8, c)
		# 枝にのった雪
		g.lathe(t * Geo.at(0.02, 0.035 * s, 0.02), [Vector2(w * r(0.74, 0.92), h * 0.13), Vector2(w * 0.13, h * 1.0), Vector2(0, h * 1.03)], 8, Geo.dim(SNOW, r(0.88, 1.02)))
		y += h * 0.58


## 棚のまわりの雪の上に、松を散らす
func _woods() -> void:
	var put: Array[Vector2] = []
	for t in 3200:
		var p := Vector2(r(2, W - 2), r(6, H - 2))
		if L.at(roundi(p.x), roundi(p.y)) != Layout.VOID or p.distance_to(Pass.TOWER) < 14.0:
			continue
		var y := land_at(p.x, p.y)
		if y < -3.0 or absf(land_at(p.x + 0.7, p.y) - y) + absf(land_at(p.x, p.y + 0.7) - y) > 1.5:
			continue
		var s := r(1.0, 1.7)
		if y + s * 2.4 > _clear(p.x, p.y) + 0.3:
			continue
		var near := false
		for q in put:
			near = near or q.distance_to(p) < 1.25
		if near:
			continue
		put.append(p)
		_tree(_g(solids, p.x, p.y), Geo.at(p.x, y - 0.12, p.y), s)
		if put.size() > 70:
			break


func _prop(p: Dictionary) -> void:
	var x: float = p["x"]
	var z: float = p["z"]
	var g := _g(solids, x, z)
	var b := Geo.at(x, _foot(x, z), z, p["a"])
	if _common(p, g, b):
		if p["kind"] in ["crates", "barrel"]:
			# 上に積もった雪
			var h: float = 0.84 * p["n"] if p["kind"] == "crates" else 0.93
			g.lathe(b * Geo.at(0, h, 0), [Vector2(0.40, 0.0), Vector2(0.33, 0.09), Vector2(0, 0.12)], 7, SNOW)
		return
	match p["kind"]:
		"boulder":
			_boulder(g, b, p["s"], Geo.dim(ROCK, r(1.1, 1.3)))
			g.lathe(b * Geo.at(0, p["s"] * 0.72, 0), [Vector2(p["s"] * 0.86, 0.0), Vector2(p["s"] * 0.62, p["s"] * 0.32), Vector2(0, p["s"] * 0.5)], 7, SNOW)
		"pine":
			_tree(g, b, p["s"] * 1.25)
		"cairn":
			var s: float = p["s"]
			var y := 0.0
			for k in 6:
				var w := (0.50 - k * 0.065) * s
				g.lathe(b * Geo.at(r(-0.05, 0.05) * s, y, r(-0.05, 0.05) * s, r(0, 2), r(-0.07, 0.07), r(-0.07, 0.07)), [Vector2(w * 0.8, 0.0), Vector2(w, 0.10 * s), Vector2(w * 0.8, 0.21 * s), Vector2(0, 0.22 * s)], 7, Geo.dim(ROCK, r(1.2, 1.7)))
				y += 0.195 * s
			g.lathe(b * Geo.at(0, y, 0), [Vector2(0.17 * s, 0.0), Vector2(0.11 * s, 0.10 * s), Vector2(0, 0.13 * s)], 7, SNOW)
		"flag":
			# 道しるべの旗。風に流れる細長い布
			g.lathe(b, [Vector2(0.24, 0.0), Vector2(0.15, 0.14), Vector2(0, 0.18)], 7, SNOW)
			g.rod(b.origin, b * Vector3(0, 2.75, 0), 0.045, TIMBER, 5)
			var c: Color = CLOTH[p["k"]]
			var way := Vector3(-0.72, 0, 0.55).normalized()
			for j in 5:
				var u0 := j * 0.26
				var u1 := u0 + 0.26
				var dy := func(u: float) -> float: return 2.62 - 0.10 * u + 0.07 * sin(u * 6.0)
				var q0 := b.origin + way * u0 + Vector3(0, dy.call(u0), 0.10 * sin(u0 * 5.0))
				var q1 := b.origin + way * u1 + Vector3(0, dy.call(u1), 0.10 * sin(u1 * 5.0))
				var h0 := 0.46 - u0 * 0.12
				var h1 := 0.46 - u1 * 0.12
				var k := 1.15 if j % 2 else 0.85
				g.quad(q0 - Vector3(0, h0, 0), q1 - Vector3(0, h1, 0), q1, q0, Geo.dim(c, k))
				g.quad(q1 - Vector3(0, h1, 0), q0 - Vector3(0, h0, 0), q0, q1, Geo.dim(c, k))
		"hut":
			# 丸太の見張り小屋。窓に灯り、屋根に雪
			for j in 7:
				var y := 0.14 + j * 0.25
				for d in [-1, 1]:
					g.rod(b * Vector3(-1.35, y, d * 1.1), b * Vector3(1.35, y, d * 1.1), 0.145, Geo.dim(TIMBER, r(0.75, 1.05)), 6)
					g.rod(b * Vector3(d * 1.2, y + 0.06, -1.25), b * Vector3(d * 1.2, y + 0.06, 1.25), 0.145, Geo.dim(TIMBER, r(0.7, 1.0)), 6)
			g.box(b * Geo.at(-0.55, 0.78, 1.24), Vector3(0.72, 1.5, 0.10), Geo.dim(TIMBER, 0.55))
			g.box(b * Geo.at(0.62, 1.10, 1.24), Vector3(0.62, 0.55, 0.10), FIRE)
			g.box(b * Geo.at(0.62, 1.10, 1.30), Vector3(0.06, 0.55, 0.05), WOOD_DARK)
			g.box(b * Geo.at(0.62, 1.10, 1.30), Vector3(0.62, 0.06, 0.05), WOOD_DARK)
			g.box(b * Geo.at(1.36, 1.10, 0.1), Vector3(0.10, 0.5, 0.6), FIRE)
			for s in [-1, 1]:
				var e := [Vector3(s * 1.75, 1.72, 1.6), Vector3(s * 1.75, 1.72, -1.6), Vector3(0, 2.75, -1.6), Vector3(0, 2.75, 1.6)]
				var up := Vector3(0, 0.22, 0)
				if s == 1:
					g.quad(b * (e[0] + up), b * (e[1] + up), b * (e[2] + up), b * (e[3] + up), SNOW)
				else:
					g.quad(b * (e[3] + up), b * (e[2] + up), b * (e[1] + up), b * (e[0] + up), SNOW)
				# 軒の厚み
				if s == 1:
					g.quad(b * e[0], b * (e[1]), b * (e[1] + up), b * (e[0] + up), Geo.dim(SNOW, 0.85))
				var v := [b * e[0], b * e[3], b * (e[3] + up), b * (e[0] + up)]
				if s == 1:
					g.quad(v[1], v[0], v[3], v[2], Geo.dim(SNOW, 0.92))
				else:
					g.quad(v[0], v[1], v[2], v[3], Geo.dim(SNOW, 0.92))
			g.tri(b * Vector3(-1.4, 1.8, 1.18), b * Vector3(1.4, 1.8, 1.18), b * Vector3(0, 2.72, 1.18), Geo.dim(TIMBER, 0.75))
			g.box(b * Geo.at(0.85, 2.75, -0.7), Vector3(0.5, 1.3, 0.5), Geo.dim(ROCK, 1.3))
			g.box(b * Geo.at(0.85, 3.44, -0.7), Vector3(0.58, 0.12, 0.58), SNOW)
		"logs":
			for k in [[-0.3, 0.16], [0.0, 0.16], [0.3, 0.16], [-0.15, 0.42], [0.15, 0.42], [0.0, 0.68]]:
				g.rod(b * Vector3(-0.85, k[1], k[0]), b * Vector3(0.85, k[1], k[0]), 0.155, Geo.dim(TIMBER, r(0.75, 1.15)), 7)
			g.lathe(b * Geo.at(0, 0.76, 0), [Vector2(0.5, 0.0), Vector2(0.36, 0.1), Vector2(0, 0.13)], 7, SNOW, null, 0.35)
		"sled":
			for d in [-1, 1]:
				g.rod(b * Vector3(d * 0.34, 0.06, -0.85), b * Vector3(d * 0.34, 0.06, 0.65), 0.04, Geo.dim(TIMBER, 0.8), 4)
				g.rod(b * Vector3(d * 0.34, 0.06, 0.65), b * Vector3(d * 0.34, 0.36, 0.95), 0.04, Geo.dim(TIMBER, 0.8), 4)
				for zz in [-0.6, 0.4]:
					g.rod(b * Vector3(d * 0.34, 0.06, zz), b * Vector3(d * 0.3, 0.3, zz), 0.035, TIMBER, 4)
			for k in 4:
				g.box(b * Geo.at(-0.27 + k * 0.18, 0.33, -0.1), Vector3(0.155, 0.05, 1.5), Geo.dim(TIMBER, r(0.85, 1.15)))
			g.box(b * Geo.at(0.02, 0.55, -0.35, 0.15), Vector3(0.5, 0.4, 0.5), Geo.dim(SACK, 0.8))
			g.lathe(b * Geo.at(0.02, 0.75, -0.35), [Vector2(0.33, 0.0), Vector2(0.24, 0.08), Vector2(0, 0.1)], 6, SNOW)
		"fire":
			for k in 9:
				var a := TAU * k / 9.0
				_boulder(g, b * Geo.at(sin(a) * 0.46, 0, cos(a) * 0.46), 0.15, Geo.dim(ROCK, 1.2))
			for k in 4:
				var a := TAU * k / 4.0 + 0.4
				g.rod(b * Vector3(sin(a) * 0.38, 0.05, cos(a) * 0.38), b * Vector3(-sin(a) * 0.05, 0.42, -cos(a) * 0.05), 0.06, WOOD_DARK, 5)
			for k in 8:
				var a := TAU * k / 8.0
				var d := 0.16 if k % 2 else 0.05
				g.lathe(b * Geo.at(sin(a) * d, 0.12, cos(a) * d), [Vector2(0.13, 0.0), Vector2(0.1, r(0.15, 0.25)), Vector2(0, r(0.45, 0.8))], 5, Color(1.0, r(0.38, 0.62), 0.16, 0.95))
		"tent":
			var c: Color = p["col"]
			var A := Vector3(0, 1.55, 0.95)
			var B := Vector3(0, 1.55, -0.95)
			for s in [-1, 1]:
				var e0 := Vector3(s * 1.05, 0.0, 1.05)
				var e1 := Vector3(s * 1.05, 0.0, -1.05)
				var mid0 := e0.lerp(A, 0.5) + Vector3(-s * 0.06, -0.06, 0)
				var mid1 := e1.lerp(B, 0.5) + Vector3(-s * 0.06, -0.06, 0)
				for q in [[e0, e1, mid1, mid0, 0.9], [mid0, mid1, B, A, 1.1]]:
					if s == 1:
						g.quad(b * q[0], b * q[1], b * q[2], b * q[3], Geo.dim(c, q[4]))
					else:
						g.quad(b * q[3], b * q[2], b * q[1], b * q[0], Geo.dim(c, q[4]))
				# 肩の雪
				var w0: Vector3 = mid0.lerp(A, 0.45) + Vector3(s * 0.05, 0.05, 0)
				var w1: Vector3 = mid1.lerp(B, 0.35) + Vector3(s * 0.05, 0.05, 0)
				var up := Vector3(0, 0.07, 0)
				if s == 1:
					g.quad(b * w0, b * w1, b * (B + up), b * (A + up), SNOW)
				else:
					g.quad(b * (A + up), b * (B + up), b * w1, b * w0, SNOW)
				g.tri(b * (Vector3(s * 1.05, 0, 1.03) if s == -1 else Vector3(0.22, 0, 1.0)), b * (Vector3(-0.22, 0, 1.0) if s == -1 else Vector3(1.05, 0, 1.03)), b * Vector3(0, 1.5, 0.93), Geo.dim(c, 0.7))
			g.tri(b * Vector3(-0.24, 0.01, 0.90), b * Vector3(0.24, 0.01, 0.90), b * Vector3(0, 1.45, 0.88), Color(0.30, 0.13, 0.05, 0.12))
			g.rod(b * Vector3(0, 0, 1.0), b * Vector3(0, 1.8, 0.98), 0.04, TIMBER, 5)
		"shards":
			var s: float = p["s"]
			for k in 6:
				var a := TAU * k / 6.0 + r(-0.3, 0.3)
				var h := s * r(0.7, 1.5) * (1.35 if k == 0 else 1.0)
				var c := ICE.lerp(Color(0.8, 0.92, 0.98, 0), r(0.0, 0.7))
				c.a = r(0.04, 0.14)
				g.lathe(b * Geo.at(sin(a) * s * 0.26, -0.05, cos(a) * s * 0.26, a, 0.32 if k else 0.0), [Vector2(s * 0.19, 0.0), Vector2(s * 0.22, h * 0.55), Vector2(0, h)], 5, c)
			g.lathe(b, [Vector2(s * 0.62, 0.0), Vector2(s * 0.4, s * 0.14), Vector2(0, s * 0.18)], 8, SNOW)
		"bones":
			# 雪に埋もれた大きな獣のあばら
			var c := Color(0.62, 0.62, 0.56, 0)
			g.rod(b * Vector3(-0.8, 0.12, 0), b * Vector3(0.75, 0.2, 0), 0.075, c, 5)
			for k in 5:
				for d in [-1, 1]:
					var x0 := -0.6 + k * 0.28
					var s := 1.0 - absf(k - 2) * 0.14
					g.rod(b * Vector3(x0, 0.16, 0), b * Vector3(x0, 0.52 * s, d * 0.34 * s), 0.04, c, 4)
					g.rod(b * Vector3(x0, 0.52 * s, d * 0.34 * s), b * Vector3(x0 + 0.05, 0.86 * s, d * 0.16 * s), 0.03, c, 4)
			g.lathe(b, [Vector2(0.9, 0.0), Vector2(0.6, 0.1), Vector2(0, 0.13)], 8, SNOW, null, 0.5)
		"brazier":
			g.cyl(b, 0.34, 0.2, 0.18, 8, IRON)
			g.cyl(b * Geo.at(0, 0.18, 0), 0.08, 0.08, 0.5, 6, IRON)
			g.lathe(b * Geo.at(0, 0.66, 0), [Vector2(0.14, 0.0), Vector2(0.44, 0.34), Vector2(0.48, 0.36), Vector2(0.36, 0.30)], 9, Geo.dim(IRON, 1.3))
			for k in 9:
				var a := TAU * k / 9.0
				var d := 0.2 if k % 2 else 0.08
				g.lathe(b * Geo.at(sin(a) * d, 0.9, cos(a) * d), [Vector2(0.12, 0.0), Vector2(0.09, r(0.12, 0.2)), Vector2(0, r(0.35, 0.62))], 5, Color(1.0, r(0.38, 0.62), 0.16, 0.95))


func _litter() -> void:
	# 雪からのぞく小石と、足跡
	for t in 420:
		var x := r(8, W - 4)
		var z := r(8, H - 4)
		if L.at(roundi(x), roundi(z)) != Layout.FLOOR or L.on_ramp(Vector2(x, z)) or Vector2(x, z).distance_to(Pass.PLAZA) < 5.4:
			continue
		var y := L.level_at(roundi(x), roundi(z))
		_boulder(_g(solids, x, z), Geo.at(x, y - 0.02, z), r(0.04, 0.10), Geo.dim(ROCK, 1.4) if t % 3 == 0 else Geo.dim(SNOW, 0.95))
