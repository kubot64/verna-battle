extends "res://tools/walk_build.gd"
## 沈んだ運河通り: 水の底の通り、沈んだ建物と屋上、奥の大市場

const Canal = preload("res://scenes/walk/canal_layout.gd")
const BED := Canal.BED
const ROCKC := Color(0.27, 0.295, 0.33, 0)
const WALLS: Array[Color] = [Color(0.56, 0.42, 0.25, 0), Color(0.55, 0.31, 0.25, 0), Color(0.36, 0.44, 0.36, 0), Color(0.55, 0.50, 0.40, 0), Color(0.42, 0.36, 0.40, 0)]
const TILE := Color(0.40, 0.165, 0.10, 0)
const SLATE := Color(0.17, 0.215, 0.23, 0)
const ALGAE := Color(0.085, 0.17, 0.095, 0)
const BRASS := Color(0.50, 0.36, 0.13, 0)
const PALE := Color(0.50, 0.49, 0.43, 0)
const CLOTH: Array[Color] = [Color(0.55, 0.13, 0.10, 0), Color(0.13, 0.33, 0.36, 0), Color(0.55, 0.40, 0.12, 0), Color(0.22, 0.38, 0.20, 0)]


func build() -> void:
	_bed()
	for z in H:
		for x in W:
			if L.at(x, z) == Layout.FLOOR and not L.on_ramp(Vector2(x, z)):
				_floor(x, z)
	_edges()
	_boats_and_planks()
	_steps()
	for i in Canal.HOUSES.size():
		var h: Array = Canal.HOUSES[i]
		_house(h[0], h[1], h[2], h[3], h[4], h[5], i)
	for q in Canal.ROOFS:
		_low_roof(q[0], q[1], q[2], q[3], q[4])
	_hall()
	for p in L.props:
		_prop(p)
	_litter()


# --- 水の底 ------------------------------------------------------------------

## 沈んだ通りの石畳と、そこに残った物
func _bed() -> void:
	var s := 2.0
	var x := -16.0
	while x < W + 14:
		var z := -16.0
		while z < H + 14:
			var g := _g(solids, clampf(x, 0, W), clampf(z, 0, H))
			for u in 2:
				for v in 2:
					var a := Vector3(x + u * s / 2 + 0.03, BED + r(-0.05, 0.05), z + v * s / 2 + 0.03)
					var e := s / 2 - 0.06
					var c := Geo.dim(STONE, r(0.75, 1.15) * (0.7 + 0.6 * wn(x + u, z + v, 0.3)))
					g.quad(a + Vector3(0, 0, e), a + Vector3(e, 0, e), a + Vector3(e, 0, 0), a, c.lerp(ALGAE, smoothstep(0.45, 0.8, wn(x + u + 30, z + v, 0.25))))
			g.quad(Vector3(x, BED - 0.12, z + s), Vector3(x + s, BED - 0.12, z + s), Vector3(x + s, BED - 0.12, z), Vector3(x, BED - 0.12, z), Geo.dim(STONE, 0.3))
			z += s
		x += s
	# 水草と、通りに残された物
	for t in 260:
		var px := r(4, W - 2)
		var pz := r(6, H - 2)
		if height_at(px, pz) > BED + 0.2 or height_at(px + 0.8, pz + 0.8) > BED + 0.2:
			continue
		var g := _g(solids, px, pz)
		if t % 7 == 0:
			crate(g, Geo.at(px, BED, pz, r(0, 3), r(-0.2, 0.2)), 0.8, false)
		elif t % 11 == 0:
			barrel(g, Geo.at(px, BED + 0.3, pz, r(0, 3), PI / 2))
		elif t % 13 == 0:
			g.box(Geo.at(px, BED + 0.35, pz, r(0, 3)), Vector3(1.4, 0.1, 0.4), Geo.dim(WOOD, 0.9))
			g.box(Geo.at(px, BED + 0.15, pz, r(0, 3)), Vector3(1.0, 0.3, 0.1), IRON)
		else:
			for k in 5:
				var o := Vector3(px + r(-0.4, 0.4), BED, pz + r(-0.4, 0.4))
				var h := r(0.8, 2.4)
				var lean := Vector3(r(-0.35, 0.35), 0, r(-0.35, 0.35))
				var side := Vector3(0.09, 0, -0.09)
				var c := Geo.dim(Color(0.10, 0.26, 0.10, 0), r(0.7, 1.5))
				var m := o + lean * 0.4 + Vector3(0, h * 0.55, 0)
				g.quad(o - side, o + side, m + side * 1.2, m - side * 1.2, c)
				g.tri(m - side * 1.2, m + side * 1.2, o + lean + Vector3(0, h, 0), Geo.dim(c, 1.25))


# --- 屋上 --------------------------------------------------------------------

## 屋上ごとの敷石の色
func _floor_col(px: float, pz: float, x: int, z: int) -> Color:
	var o := super(px, pz, x, z)
	var t := Color(1, 1, 1)
	if z >= 55:
		t = Color(1.25, 1.14, 0.96)
	elif z >= 41:
		t = Color(1.62, 0.98, 0.78)
	elif x >= 34:
		t = Color(1.34, 1.16, 0.84)
	elif z >= 26:
		t = Color(1.22, 1.20, 1.04)
	else:
		t = Color(1.28, 1.30, 1.20)
	return Color(o.r * t.r, o.g * t.g, o.b * t.b, 0)


## 床の縁: 明るい縁石と、水の中まで下りる建物の壁（窓と店先のひさし付き）
func _edges() -> void:
	for z in H:
		for x in W:
			if L.at(x, z) != Layout.FLOOR:
				continue
			var y := L.level_at(x, z)
			for q in [Vector2i(0, 1), Vector2i(1, 0), Vector2i(0, -1), Vector2i(-1, 0)]:
				if L.at(x + q.x, z + q.y) != Layout.WATER:
					continue
				var c := Vector2(x, z) + Vector2(q) * 0.42
				var ry := y if not L.on_ramp(Vector2(x, z)) else L.ground(Vector2(x, z))
				if not L.on_ramp(Vector2(x, z)):
					for k in 2:
						var off := -0.25 + k * 0.5
						var at := c + (Vector2(off, 0) if q.x == 0 else Vector2(0, off))
						_g(solids, x, z).box(Geo.at(at.x, ry + 0.05, at.y, r(-0.02, 0.02)), Vector3(0.48 if q.x == 0 else 0.26, 0.22 + r(0, 0.03), 0.48 if q.y == 0 else 0.26), Geo.dim(PALE, r(0.95, 1.2)))
				if q.x + q.y < 0:
					continue
				# 壁。camera の側だけ
				var m := Geo.at(x, 0, z, 0.0 if q.y == 1 else PI / 2) * Geo.at(0, 0, 0.5)
				var wall := Geo.dim(WALLS[(int(x / 12.0) + int(z / 11.0)) % WALLS.size()], r(0.86, 1.0))
				_wall_cell(_g(solids, x, z), m, BED, ry, wall, (x + z) % 3)


## 幅1マスの壁。水ぎわは藻で緑に、下は沈んだ店先
func _wall_cell(g: Geo, m: Transform3D, y0: float, y1: float, c: Color, i: int) -> void:
	var y := y0
	while y < y1 - 0.01:
		var h := minf(0.52, y1 - y)
		var t := 1.0 - smoothstep(-0.6, 0.35, y - L.water_y)
		var k := Geo.dim(c, r(0.9, 1.08)).lerp(ALGAE, clampf(t, 0.0, 1.0) * r(0.35, 0.7))
		g.quad(m * Vector3(-0.5, y, 0), m * Vector3(0.5, y, 0), m * Vector3(0.5, y + h, 0), m * Vector3(-0.5, y + h, 0), k)
		y += h
	if i == 0:
		# 店の窓とひさし
		g.box(m * Geo.at(0, y0 + 1.3, 0.02), Vector3(0.86, 1.3, 0.1), Geo.dim(WOOD, 0.7))
		g.box(m * Geo.at(0, y0 + 1.3, 0.06), Vector3(0.66, 1.05, 0.08), Color(0.10, 0.28, 0.24, 0.05))
	elif i == 1:
		var k := CLOTH[int(m.origin.x + m.origin.z) % CLOTH.size()]
		for d in 4:
			var u0 := -0.5 + d * 0.25
			g.quad(m * Vector3(u0, y0 + 2.1, 0.7), m * Vector3(u0 + 0.25, y0 + 2.1, 0.7), m * Vector3(u0 + 0.25, y0 + 2.5, 0.0), m * Vector3(u0, y0 + 2.5, 0.0), k if d % 2 else PALE)


## 小舟をつないだ橋と、板の橋
func _boats_and_planks() -> void:
	for z in H:
		for x in W:
			if L.at(x, z) != Layout.BRIDGE:
				continue
			var y := L.level_at(x, z)
			var along_x: bool = L.at(x - 1, z) != Layout.WATER and L.at(x + 1, z) != Layout.WATER and x < 34
			var g := _g(solids, x, z)
			for k in 4:
				var o := -0.375 + k * 0.25
				g.box(Geo.at(x + (o if along_x else 0.0), y - 0.03 + r(-0.015, 0.015), z + (0.0 if along_x else o), r(-0.03, 0.03)), Vector3(0.225 if along_x else 1.02, 0.07, 1.02 if along_x else 0.225), Geo.dim(WOOD, r(1.0, 1.45)))
			for d in [-1, 1]:
				if along_x and L.at(x, z + d) == Layout.WATER:
					g.box(Geo.at(x, y - 0.12, z + d * 0.46), Vector3(1.02, 0.16, 0.12), WOOD_DARK)
					g.cyl(Geo.at(x - 0.45, BED, z + d * 0.46), 0.1, 0.08, y - BED + 0.6, 6, WOOD_DARK)
					var a := Vector3(x - 0.45, y + 0.5, z + d * 0.46)
					g.rod(a, a + Vector3(0.5, -0.14, 0), 0.03, ROPE)
					g.rod(a + Vector3(0.5, -0.14, 0), a + Vector3(1, 0, 0), 0.03, ROPE)
				elif not along_x and L.at(x + d, z) == Layout.WATER:
					g.box(Geo.at(x + d * 0.46, y - 0.12, z), Vector3(0.12, 0.16, 1.02), WOOD_DARK)
	for z in [51.4, 53.6]:
		for x in [40.0]:
			_barge(_g(solids, x, z), Geo.at(x, L.water_y - 0.02, z, PI / 2))


## 橋を支える平たい荷舟
func _barge(g: Geo, b: Transform3D) -> void:
	for k in 10:
		var t0 := k / 10.0 * 2.0 - 1.0
		var t1 := (k + 1) / 10.0 * 2.0 - 1.0
		var f := func(t: float) -> Array:
			var w := 0.62 * pow(maxf(1.0 - pow(absf(t), 3.4), 0.0), 0.5) + 0.04
			var y := 0.34 + 0.42 * pow(absf(t), 3.0)
			return [Vector3(-w, y, t * 2.7), Vector3(-w * 0.8, -0.2, t * 2.4), Vector3(w * 0.8, -0.2, t * 2.4), Vector3(w, y, t * 2.7)]
		var p: Array = f.call(t0)
		var q: Array = f.call(t1)
		for i in 3:
			g.quad(b * p[i], b * q[i], b * q[i + 1], b * p[i + 1], Geo.dim(WOOD, 0.6))
			g.quad(b * p[i + 1], b * q[i + 1], b * q[i], b * p[i], Geo.dim(CLOTH[1], 0.8 if k % 2 else 0.95))
		for i in [0, 3]:
			g.rod(b * p[i], b * q[i], 0.06, Geo.dim(WOOD, 1.3))


# --- 建物 --------------------------------------------------------------------

## 水から立つ、背の高い建物。手前の2つの面（+z と +x）だけ作る
func _house(x0: float, z0: float, x1: float, z1: float, top: float, tone: int, seed_: int) -> void:
	var c := WALLS[tone]
	var g := _g(solids, clampf((x0 + x1) / 2.0, 0, W), clampf((z0 + z1) / 2.0, 0, H))
	_front(g, Geo.at((x0 + x1) / 2.0, 0, z1), x1 - x0, top, c, seed_ * 7)
	_front(g, Geo.at(x1, 0, (z0 + z1) / 2.0, PI / 2), z1 - z0, top, Geo.dim(c, 0.92), seed_ * 7 + 3)
	# 角の石
	var y := BED
	while y < top:
		g.box(Geo.at(x1 - 0.12, y + 0.24, z1 - 0.12), Vector3(0.62 if int(y * 2) % 2 else 0.42, 0.46, 0.42 if int(y * 2) % 2 else 0.62), Geo.dim(PALE, r(0.8, 1.05)).lerp(ALGAE, 0.6 * (1.0 - smoothstep(-0.8, 0.6, y))))
		y += 0.5
	# 軒と、瓦の寄棟屋根
	g.box(Geo.at((x0 + x1) / 2.0 + 0.1, top + 0.1, (z0 + z1) / 2.0 + 0.1), Vector3(x1 - x0 + 0.6, 0.3, z1 - z0 + 0.6), Geo.dim(PALE, 0.95))
	_hip(g, x0 - 0.3, z0 - 0.3, x1 + 0.45, z1 + 0.45, top + 0.25, 2.1, TILE if seed_ % 2 == 0 else SLATE)
	for k in 2:
		var px := lerpf(x0, x1, 0.3 + k * 0.35)
		var pz := lerpf(z0, z1, 0.35 + k * 0.3)
		g.box(Geo.at(px, top + 1.9, pz), Vector3(0.75, 2.4, 0.75), Geo.dim(TILE, 0.75))
		g.box(Geo.at(px, top + 3.1, pz), Vector3(0.95, 0.2, 0.95), Geo.dim(PALE, 0.7))


func _hip(g: Geo, x0: float, z0: float, x1: float, z1: float, y: float, rise: float, c: Color) -> void:
	var cx := (x0 + x1) / 2.0
	var cz := (z0 + z1) / 2.0
	var k := minf(x1 - x0, z1 - z0) * 0.5
	var rx := maxf((x1 - x0) / 2.0 - k, 0.0)
	var rz := maxf((z1 - z0) / 2.0 - k, 0.0)
	var top := [Vector3(cx - rx, y + rise, cz + rz), Vector3(cx + rx, y + rise, cz + rz), Vector3(cx + rx, y + rise, cz - rz), Vector3(cx - rx, y + rise, cz - rz)]
	var eave := [Vector3(x0, y, z1), Vector3(x1, y, z1), Vector3(x1, y, z0), Vector3(x0, y, z0)]
	for side in 4:
		var a: Vector3 = eave[side]
		var b: Vector3 = eave[(side + 1) % 4]
		var d: Vector3 = top[(side + 1) % 4]
		var e: Vector3 = top[side]
		var rows := 5
		var n := maxi(int(a.distance_to(b) / 0.95), 3)
		# すき間から下が見えないように、もう1枚敷く
		var under := Vector3(0, -0.06, 0)
		g.quad(a + under, b + under, d + under, e + under, Geo.dim(c, 0.45))
		for j in rows:
			var v0 := float(j) / rows
			var v1 := float(j + 1) / rows
			for i in n:
				var u0 := float(i) / n
				var u1 := float(i + 1) / n
				var p := a.lerp(b, u0).lerp(e.lerp(d, u0), v0)
				var q := a.lerp(b, u1).lerp(e.lerp(d, u1), v0)
				var s := a.lerp(b, u1).lerp(e.lerp(d, u1), v1)
				var t := a.lerp(b, u0).lerp(e.lerp(d, u0), v1)
				var lift := Vector3(0, 0.07 * (i % 2), 0)
				var k2 := Geo.dim(c, 1.7 * r(0.76, 1.12)).lerp(ALGAE, smoothstep(0.62, 0.9, wn(p.x, p.z, 0.6)) * 0.6)
				g.quad(p + lift, q + lift, s + lift, t + lift, k2)
	g.rod(top[0], top[2], 0.12, Geo.dim(c, 1.3), 5)


## 建物の正面。階ごとに窓、水の下には沈んだ店先
func _front(g: Geo, m: Transform3D, w: float, top: float, c: Color, sd: int) -> void:
	var y := BED
	while y < top - 0.01:
		var h := minf(0.85, top - y)
		var n := maxi(int(w / 1.7), 1)
		for i in n:
			var u0 := -w / 2.0 + w * i / n
			var u1 := -w / 2.0 + w * (i + 1) / n
			var wet := 1.0 - smoothstep(-0.5, 1.5, y - L.water_y + (wn(m.origin.x + u0, y + sd, 0.8) - 0.5) * 1.6)
			var k := Geo.dim(c, r(0.93, 1.05) * (0.8 + 0.36 * wn(u0 + sd * 3.0, y, 0.35))).lerp(ALGAE, wet * 0.72)
			# はがれた漆喰の下の煉瓦
			if wn(u0 * 1.3 + sd * 5.0, y * 1.3, 0.55) > 0.74:
				k = Geo.dim(TILE, r(0.7, 0.95))
			g.quad(m * Vector3(u0, y, 0), m * Vector3(u1, y, 0), m * Vector3(u1, y + h, 0), m * Vector3(u0, y + h, 0), k)
		y += h
	var cols := maxi(int(w / 1.75), 2)
	var gap := w / cols
	var floor_h := 2.75
	var yy := BED + 3.9
	g.box(m * Geo.at(0, BED + 3.35, 0.06), Vector3(w, 0.22, 0.2), Geo.dim(PALE, 0.8))
	# 沈んだ店先: 入口、窓、しま模様のひさし、看板
	for i in cols:
		var u := -w / 2.0 + gap * (i + 0.5)
		var k := CLOTH[(sd + i) % CLOTH.size()]
		if (i + sd) % 3 == 0:
			g.box(m * Geo.at(u, BED + 1.15, 0.03), Vector3(1.05, 2.3, 0.1), WOOD_DARK)
		else:
			g.box(m * Geo.at(u, BED + 1.35, 0.03), Vector3(1.4, 1.5, 0.1), Geo.dim(WOOD, 0.7))
			g.box(m * Geo.at(u, BED + 1.35, 0.07), Vector3(1.16, 1.26, 0.08), Color(0.10, 0.30, 0.25, 0.06))
		for d in 6:
			var a := u - gap * 0.46 + d * gap * 0.92 / 6.0
			var b := a + gap * 0.92 / 6.0
			g.quad(m * Vector3(a, BED + 2.35, 1.1), m * Vector3(b, BED + 2.35, 1.1), m * Vector3(b, BED + 2.95, 0.05), m * Vector3(a, BED + 2.95, 0.05), k if d % 2 else PALE)
	while yy + 1.9 < top:
		for i in cols:
			var u := -w / 2.0 + gap * (i + 0.5)
			var lit := (i * 7 + int(yy * 3.0) + sd * 5) % 7 in [0, 3]
			_window(g, m * Geo.at(u, yy, 0), lit, CLOTH[(sd + 1) % CLOTH.size()], (i + int(yy) + sd) % 5)
		yy += floor_h
		if yy + 1.0 < top:
			g.box(m * Geo.at(0, yy - 0.42, 0.05), Vector3(w, 0.16, 0.16), Geo.dim(PALE, 0.85))
	# 突き出し看板
	var u := -w / 2.0 + gap * (0.5 + (sd % cols))
	_board(g, m * Geo.at(u + gap * 0.5, 2.5, 0.0), sd)


func _window(g: Geo, m: Transform3D, lit: bool, k: Color, style: int) -> void:
	g.box(m * Geo.at(0, 0.8, 0.02), Vector3(0.98, 1.66, 0.12), Geo.dim(PALE, 0.95))
	g.box(m * Geo.at(0, 0.8, 0.06), Vector3(0.74, 1.42, 0.1), Color(1.0, 0.60, 0.25, 0.78) if lit else Color(0.045, 0.075, 0.08, 0))
	g.box(m * Geo.at(0, 0.8, 0.12), Vector3(0.06, 1.42, 0.04), Geo.dim(WOOD, 0.7))
	g.box(m * Geo.at(0, 1.05, 0.12), Vector3(0.74, 0.06, 0.04), Geo.dim(WOOD, 0.7))
	g.box(m * Geo.at(0, -0.06, 0.1), Vector3(1.16, 0.12, 0.26), Geo.dim(PALE, 1.1))
	if style < 3:
		for d in [-1, 1]:
			if style == 2 and d == 1:
				continue
			g.box(m * Geo.at(d * 0.68, 0.8, 0.07, d * 0.16), Vector3(0.36, 1.5, 0.06), Geo.dim(k, r(0.7, 1.0)))
	elif style == 3:
		# 鉄の手すりの小さな張り出し
		g.box(m * Geo.at(0, -0.1, 0.32), Vector3(1.4, 0.1, 0.62), Geo.dim(PALE, 0.9))
		for i in 7:
			g.rod(m * Vector3(-0.66 + i * 0.22, -0.05, 0.6), m * Vector3(-0.66 + i * 0.22, 0.55, 0.6), 0.022, IRON, 3)
		g.rod(m * Vector3(-0.68, 0.55, 0.6), m * Vector3(0.68, 0.55, 0.6), 0.035, IRON, 4)
	else:
		g.box(m * Geo.at(0, 0.08, 0.2), Vector3(0.9, 0.2, 0.22), Geo.dim(TILE, 0.9))
		for i in 6:
			g.ball(m * Geo.at(-0.36 + i * 0.145, 0.26, 0.22), Vector3(0.1, 0.11, 0.1), 5, Color(0.12, 0.28, 0.10, 0) if i % 3 else Color(0.6, 0.18, 0.16, 0))


## 店の絵看板。鉄の腕から下がる（魚・鍵・杯・靴）
func _board(g: Geo, m: Transform3D, i: int) -> void:
	g.rod(m * Vector3(0, 0.6, 0), m * Vector3(0, 0.6, 1.25), 0.035, IRON, 4)
	g.rod(m * Vector3(0, 1.0, 0), m * Vector3(0, 0.6, 0.8), 0.025, IRON, 4)
	var b := m * Geo.at(0, 0.05, 0.75, PI / 2)
	g.box(b, Vector3(0.9, 0.8, 0.08), Geo.dim(WOOD, 1.0))
	var f := b * Geo.at(0, 0, 0.05)
	_picture(g, f, i % 4, Color(0.82, 0.66, 0.34, 0.06))


func _picture(g: Geo, f: Transform3D, i: int, c: Color) -> void:
	match i:
		0:
			g.ball(f, Vector3(0.24, 0.13, 0.03), 8, c)
			g.tri(f * Vector3(-0.18, 0, 0.02), f * Vector3(-0.36, -0.14, 0.02), f * Vector3(-0.36, 0.14, 0.02), c)
			g.tri(f * Vector3(-0.18, 0, 0.02), f * Vector3(-0.36, 0.14, 0.02), f * Vector3(-0.36, -0.14, 0.02), c)
		1:
			g.torus(f * Geo.at(-0.18, 0, 0, 0, PI / 2), 0.11, 0.035, 8, 4, c)
			g.box(f * Geo.at(0.12, 0, 0), Vector3(0.42, 0.06, 0.04), c)
			g.box(f * Geo.at(0.26, -0.08, 0), Vector3(0.06, 0.14, 0.04), c)
		2:
			g.lathe(f * Geo.at(0, -0.24, 0), [Vector2(0.12, 0.0), Vector2(0.03, 0.05), Vector2(0.03, 0.2), Vector2(0.17, 0.3), Vector2(0.18, 0.48)], 8, c, null, 0.2)
		_:
			g.box(f * Geo.at(-0.08, 0.06, 0), Vector3(0.17, 0.38, 0.04), c)
			g.box(f * Geo.at(0.04, -0.15, 0), Vector3(0.4, 0.13, 0.04), c)


## 屋根だけが水の上に出た建物
func _low_roof(x: float, z: float, w: float, d: float, ridge: float) -> void:
	var g := _g(solids, clampf(x, 0, W), clampf(z, 0, H))
	var y := L.water_y - 0.5
	var c := WALLS[int(x + z) % WALLS.size()]
	for m in [[Geo.at(x, 0, z + d / 2.0 - 0.3), w - 0.6], [Geo.at(x + w / 2.0 - 0.3, 0, z, PI / 2), d - 0.6]]:
		var n := int(m[1] / 1.0)
		for i in n:
			_wall_cell(g, m[0] * Geo.at(-m[1] / 2.0 + (i + 0.5) * m[1] / n, 0, 0) * Transform3D(Basis.from_scale(Vector3(m[1] / n, 1, 1)), Vector3.ZERO), BED, y, c, i % 3)
	_hip(g, x - w / 2.0, z - d / 2.0, x + w / 2.0, z + d / 2.0, y, ridge - y, TILE if int(x) % 2 else SLATE)
	g.box(Geo.at(x - w * 0.18, ridge + 0.3, z), Vector3(0.6, 1.5, 0.6), Geo.dim(TILE, 1.5))
	g.box(Geo.at(x - w * 0.18, ridge + 1.1, z), Vector3(0.8, 0.16, 0.8), PALE)


# --- 大市場 ------------------------------------------------------------------

## 奥にそびえる大市場。大顎のように口をあけた門と、止まった大時計、鉄と硝子の割れた丸屋根
func _hall() -> void:
	var g := _g(solids, 8, 8)
	var m := Geo.at(Canal.HALL.x, 0, Canal.HALL.y, PI / 4)
	var half := 11.0
	var top := 14.5
	var AR := 4.7
	var ay := 3.6
	var stone := Color(0.53, 0.50, 0.42, 0)
	# 正面の壁。門の口をあけて石を積む
	g.quad(m * Vector3(-half, BED, -0.12), m * Vector3(-AR - 0.4, BED, -0.12), m * Vector3(-AR - 0.4, top, -0.12), m * Vector3(-half, top, -0.12), Geo.dim(stone, 0.2))
	g.quad(m * Vector3(AR + 0.4, BED, -0.12), m * Vector3(half, BED, -0.12), m * Vector3(half, top, -0.12), m * Vector3(AR + 0.4, top, -0.12), Geo.dim(stone, 0.2))
	g.quad(m * Vector3(-AR - 0.4, ay + AR - 0.2, -0.12), m * Vector3(AR + 0.4, ay + AR - 0.2, -0.12), m * Vector3(AR + 0.4, top, -0.12), m * Vector3(-AR - 0.4, top, -0.12), Geo.dim(stone, 0.2))
	var y := BED
	var row := 0
	while y < top - 0.05:
		var h := 0.62
		var u := -half - (0.5 if row % 2 else 0.0)
		while u < half:
			var w := r(0.95, 1.35)
			var a := maxf(u, -half)
			var b := minf(u + w, half)
			u += w
			var mid := Vector2((a + b) / 2.0, y + h / 2.0)
			var inside := absf(mid.x) < AR + 0.15 if mid.y < ay else mid.distance_to(Vector2(0, ay)) < AR + 0.15
			if inside or b - a < 0.1:
				continue
			var d := r(0.0, 0.05)
			var wet := 1.0 - smoothstep(-0.6, 2.4, y - L.water_y + (wn(a, y, 0.6) - 0.5) * 2.4)
			var c := Geo.dim(stone, r(0.84, 1.08) * (0.8 + 0.35 * wn(a + 11, y, 0.3))).lerp(ALGAE, wet * 0.75)
			g.quad(m * Vector3(a + 0.02, y + 0.02, d), m * Vector3(b - 0.02, y + 0.02, d), m * Vector3(b - 0.02, y + h - 0.02, d), m * Vector3(a + 0.02, y + h - 0.02, d), c)
		y += h
		row += 1
	# 門の輪の石と、奥の暗がり
	for k in 19:
		var a := PI * k / 18.0
		var q := m * Geo.at(cos(a) * (AR + 0.42), ay + sin(a) * (AR + 0.42), 0.1, 0, 0, a)
		g.box(q, Vector3(1.0 if k % 2 else 1.2, 0.8, 0.5), Geo.dim(PALE, r(0.95, 1.15)))
	g.box(m * Geo.at(0, ay + AR + 0.85, 0.25), Vector3(1.3, 1.7, 0.8), Geo.dim(PALE, 1.15))
	for d in [-1, 1]:
		y = BED
		while y < ay - 0.1:
			g.box(m * Geo.at(d * (AR + 0.42), y + 0.3, 0.1), Vector3(1.1, 0.58, 0.5), Geo.dim(PALE, r(0.9, 1.1)).lerp(ALGAE, 0.7 * (1.0 - smoothstep(-0.8, 1.0, y))))
			y += 0.6
	g.quad(m * Vector3(-AR - 1, BED, -5.0), m * Vector3(AR + 1, BED, -5.0), m * Vector3(AR + 1, ay + AR + 1, -5.0), m * Vector3(-AR - 1, ay + AR + 1, -5.0), Color(0.05, 0.13, 0.10, 0.10))
	for d in [-1, 1]:
		# 奥へ続く柱の列
		for k in 3:
			g.cyl(m * Geo.at(d * (AR - 0.7 - k * 0.75), BED, -1.4 - k * 1.3), 0.34, 0.30, ay - BED + 2.6, 8, Geo.dim(stone, 0.55 - k * 0.12))
	# 上がりかけの鉄の格子が、牙のように残る
	for k in 13:
		var x := -AR + 0.45 + k * (AR * 2 - 0.9) / 12.0
		var up := ay + sqrt(maxf(AR * AR - x * x, 0.0))
		var len: float = [2.6, 1.9, 2.9, 2.2, 1.3, 2.4, 1.7, 2.6, 1.2, 2.3, 3.0, 2.0, 2.7][k]
		g.box(m * Geo.at(x, up - len / 2.0, -0.35), Vector3(0.2, len, 0.2), Geo.dim(IRON, 1.5))
		g.lathe(m * Geo.at(x, up - len, -0.35, 0, PI), [Vector2(0.2, 0.0), Vector2(0.24, 0.12), Vector2(0, 0.75)], 5, Geo.dim(IRON, 1.9))
	g.box(m * Geo.at(0, ay + AR - 1.25, -0.35), Vector3(AR * 1.4, 0.18, 0.24), Geo.dim(IRON, 1.5))
	# 柱形と、わきの小さな門・丸窓
	for x in [-half + 0.5, -AR - 1.7, AR + 1.7, half - 0.5]:
		y = BED
		while y < top - 0.4:
			g.box(m * Geo.at(x, y + 0.45, 0.2), Vector3(0.95, 0.88, 0.5), Geo.dim(PALE, r(0.86, 1.04)).lerp(ALGAE, 0.7 * (1.0 - smoothstep(-0.8, 1.6, y))))
			y += 0.9
		g.box(m * Geo.at(x, top - 0.6, 0.3), Vector3(1.3, 0.5, 0.75), Geo.dim(PALE, 1.1))
	for d in [-1, 1]:
		for q in [[2.2, 1.45], [7.4, 1.25]]:
			var c := m * Geo.at(d * 8.4, q[0], 0.12)
			if q[0] < 5.0:
				g.box(c * Geo.at(0, -1.4, 0), Vector3(2.5, 4.4, 0.14), Color(0.03, 0.06, 0.055, 0))
				g.cyl(c * Geo.at(0, 0.8, -0.07, 0, PI / 2), 1.25, 1.25, 0.14, 16, Color(0.03, 0.06, 0.055, 0))
				for k in 11:
					var a := PI * k / 10.0
					g.box(c * Geo.at(cos(a) * 1.4, 0.8 + sin(a) * 1.4, 0.05, 0, 0, a), Vector3(0.4, 0.46, 0.3), Geo.dim(PALE, r(0.9, 1.1)))
			else:
				g.cyl(c * Geo.at(0, 0, -0.05, 0, PI / 2), 1.0, 1.0, 0.12, 14, Color(1.0, 0.62, 0.28, 0.42) if d == 1 else Color(0.04, 0.08, 0.08, 0))
				g.torus(c * Geo.at(0, 0, 0.08, 0, PI / 2), 1.08, 0.15, 14, 5, PALE)
				for k in 3:
					g.box(c * Geo.at(0, 0, 0.1, 0, 0, PI * k / 3.0), Vector3(2.0, 0.09, 0.08), IRON)
	# 軒の帯と、時計をのせた破風
	g.box(m * Geo.at(0, top + 0.05, 0.25), Vector3(half * 2 + 1.0, 0.5, 1.1), Geo.dim(PALE, 1.1))
	g.box(m * Geo.at(0, top - 1.2, 0.12), Vector3(half * 2, 0.24, 0.4), PALE)
	var cy := top + 2.1
	for k in 6:
		var w := 9.4 - k * 1.15 if k < 5 else 3.4
		g.box(m * Geo.at(0, top + 0.55 + k * 0.72, 0.0), Vector3(w, 0.7, 0.7), Geo.dim(stone, r(0.95, 1.1)))
	var clock := m * Geo.at(0, cy, 0.42)
	g.cyl(clock * Geo.at(0, 0, -0.1, 0, PI / 2), 1.75, 1.75, 0.2, 24, Color(0.72, 0.80, 0.62, 0.34))
	g.torus(clock * Geo.at(0, 0, 0.1, 0, PI / 2), 1.82, 0.2, 24, 6, Geo.dim(BRASS, 1.1))
	for k in 12:
		var a := TAU * k / 12.0
		g.box(clock * Geo.at(sin(a) * 1.42, cos(a) * 1.42, 0.13, 0, 0, -a), Vector3(0.1, 0.34 if k % 3 == 0 else 0.2, 0.05), IRON)
	g.box(clock * Geo.at(0, 0, 0.16, 0, 0, 0.5) * Geo.at(0, 0.42, 0), Vector3(0.15, 0.95, 0.05), IRON)
	g.box(clock * Geo.at(0, 0, 0.18, 0, 0, -2.0) * Geo.at(0, 0.6, 0), Vector3(0.11, 1.3, 0.05), IRON)
	g.ball(m * Geo.at(0, top + 5.2, 0), Vector3(0.4, 0.4, 0.4), 8, BRASS)
	g.rod(m * Vector3(0, top + 5.2, 0), m * Vector3(0, top + 7.0, 0), 0.07, IRON)
	# 正面のうしろの平らな屋根
	for i in 11:
		for j in 8:
			var a := -half + i * 2.0
			g.quad(m * Vector3(a, top + 0.1, -j * 2.0), m * Vector3(a + 2.0, top + 0.1, -j * 2.0), m * Vector3(a + 2.0, top + 0.1, -j * 2.0 - 2.0), m * Vector3(a, top + 0.1, -j * 2.0 - 2.0), Geo.dim(SLATE, r(0.85, 1.2)))
	# うしろの丸屋根: 鉄の骨と、割れ残った硝子
	var dome := m * Geo.at(0, top - 0.6, -8.0)
	var DR := 8.2
	var n := 20
	for i in n:
		var a0 := TAU * i / n
		var a1 := TAU * (i + 1) / n
		for j in 5:
			var b0 := PI / 2 * j / 5.0
			var b1 := PI / 2 * (j + 1) / 5.0
			var p := func(a: float, b: float, rr: float) -> Vector3: return dome * Vector3(sin(a) * cos(b) * rr, sin(b) * rr * 1.05, cos(a) * cos(b) * rr)
			g.rod(p.call(a0, b0, DR), p.call(a0, b1, DR), 0.13, Geo.dim(IRON, 1.3), 4)
			g.rod(p.call(a0, b0, DR), p.call(a1, b0, DR), 0.09, Geo.dim(IRON, 1.3), 4)
			if wn(i * 1.7, j * 1.9, 0.9) < 0.62:
				g.quad(p.call(a0, b0, DR - 0.1), p.call(a1, b0, DR - 0.1), p.call(a1, b1, DR - 0.1), p.call(a0, b1, DR - 0.1), Geo.dim(Color(0.12, 0.27, 0.24, 0.10), r(0.7, 1.2)))
	g.lathe(dome * Geo.at(0, DR * 1.04, 0), [Vector2(1.1, 0.0), Vector2(1.0, 1.1), Vector2(1.3, 1.2), Vector2(0, 2.4)], 10, Geo.dim(BRASS, 0.8))
	# 側の低い棟
	for d in [-1, 1]:
		_front(g, m * Geo.at(d * (half + 4.2), 0, -1.6), 8.0, 8.2, WALLS[3 if d == 1 else 0], 5 + d)
		g.box(m * Geo.at(d * (half + 4.2), 8.3, -1.4), Vector3(8.6, 0.4, 1.2), PALE)


# --- 置き物 ------------------------------------------------------------------

func _prop(p: Dictionary) -> void:
	var x: float = p["x"]
	var z: float = p["z"]
	var a: float = p["a"]
	var g := _g(solids, x, z)
	var y := L.ground(Vector2(x, z)) if L.walkable(roundi(x), roundi(z)) else BED
	var b := Geo.at(x, y, z, a)
	if _common(p, g, b):
		return
	match p["kind"]:
		"dinghy":
			_dinghy(g, Geo.at(x, L.water_y, z, a))
			g.rod(Vector3(x - 1.2, L.water_y + 0.45, z), Vector3(x - 1.9, 0.5, z - 0.7), 0.02, ROPE)
		"pole":
			# 舟をつなぐ、しま模様の杭
			for k in 12:
				g.cyl(Geo.at(x, BED + k * 0.5, z), 0.1, 0.1, 0.5, 8, Geo.dim(CLOTH[0], 1.05) if k % 2 else PALE)
			g.ball(Geo.at(x, BED + 6.05, z), Vector3(0.16, 0.16, 0.16), 7, BRASS)
		"drowned_lamp":
			# 沈んだ街灯。頭が水面のすぐ下で、緑にともる
			g.cyl(b, 0.22, 0.14, 0.4, 7, IRON)
			g.cyl(b * Geo.at(0, 0.4, 0), 0.07, 0.055, 1.75, 6, Geo.dim(IRON, 1.2))
			g.lathe(b * Geo.at(0, 2.15, 0), [Vector2(0.14, 0.0), Vector2(0.26, 0.4)], 6, Color(0.30, 0.9, 0.5, 0.4))
			g.lathe(b * Geo.at(0, 2.55, 0), [Vector2(0.27, 0.0), Vector2(0.08, 0.2), Vector2(0, 0.3)], 6, IRON)
		"string":
			var e := Vector3(p["bx"], y, p["bz"])
			var s := Vector3(x, y, z)
			for q in [s, e]:
				g.rod(q, q + Vector3(0, 1.55, 0), 0.045, WOOD_DARK, 5)
			var n := maxi(int(s.distance_to(e) / 0.42), 3)
			var prev := s + Vector3(0, 1.5, 0)
			for k in range(1, n + 1):
				var t := float(k) / n
				var q := s.lerp(e, t) + Vector3(0, 1.5 - sin(t * PI) * 0.42, 0)
				g.rod(prev, q, 0.013, IRON, 3)
				if k < n:
					g.ball(Geo.at(q.x, q.y - 0.09, q.z), Vector3(0.065, 0.085, 0.065), 5, [Color(1.0, 0.56, 0.18, 0.62), Color(1.0, 0.26, 0.12, 0.62), Color(0.32, 0.85, 0.36, 0.55)][k % 3])
				prev = q
		"stall":
			# 屋台。しま模様の屋根
			for d in [-1, 1]:
				for e in [-1, 1]:
					g.rod(b * Vector3(d * 0.85, 0, e * 0.5), b * Vector3(d * 0.85, 1.75 + (0.3 if e < 0 else 0.0), e * 0.5), 0.05, WOOD_DARK, 5)
			g.box(b * Geo.at(0, 0.45, 0.1), Vector3(1.75, 0.85, 0.85), Geo.dim(WOOD, 0.9))
			g.box(b * Geo.at(0, 0.9, 0.12), Vector3(1.9, 0.08, 1.0), Geo.dim(WOOD, 1.2))
			for k in 8:
				var u := -1.04 + k * 0.26
				var c: Color = CLOTH[p["c"]] if k % 2 else PALE
				g.quad(b * Vector3(u, 1.72, 0.85), b * Vector3(u + 0.26, 1.72, 0.85), b * Vector3(u + 0.26, 2.15, -0.6), b * Vector3(u, 2.15, -0.6), c)
				g.quad(b * Vector3(u, 1.52, 0.86), b * Vector3(u + 0.26, 1.52, 0.86), b * Vector3(u + 0.26, 1.72, 0.85), b * Vector3(u, 1.72, 0.85), Geo.dim(c, 0.85))
				g.quad(b * Vector3(u + 0.26, 1.72, 0.85), b * Vector3(u, 1.72, 0.85), b * Vector3(u, 2.15, -0.6), b * Vector3(u + 0.26, 2.15, -0.6), Geo.dim(c, 0.5))
			for k in 5:
				g.ball(b * Geo.at(-0.65 + k * 0.32, 1.02, 0.15 + 0.12 * (k % 2)), Vector3(0.11, 0.1, 0.11), 6, [Color(0.6, 0.24, 0.08, 0), Color(0.5, 0.42, 0.12, 0), Color(0.22, 0.36, 0.12, 0)][k % 3])
		"post_sign":
			g.rod(b.origin, b * Vector3(0, 2.3, 0), 0.06, WOOD_DARK, 6)
			g.rod(b * Vector3(0, 2.15, 0), b * Vector3(0.75, 2.15, 0), 0.04, IRON, 4)
			g.box(b * Geo.at(0.45, 1.65, 0), Vector3(0.75, 0.7, 0.07), WOOD)
			_picture(g, b * Geo.at(0.45, 1.65, 0.05), p["i"], Color(0.85, 0.68, 0.34, 0.08))
		"chimney":
			var h := 0.0
			while h < 1.7:
				g.box(b * Geo.at(0, h + 0.13, 0), Vector3(0.86 + r(-0.03, 0.03), 0.25, 0.86 + r(-0.03, 0.03)), Geo.dim(TILE, r(0.72, 1.0)))
				h += 0.26
			g.box(b * Geo.at(0, h + 0.07, 0), Vector3(1.06, 0.16, 1.06), Geo.dim(PALE, 0.9))
			for d in [-1, 1]:
				g.cyl(b * Geo.at(d * 0.22, h + 0.14, 0), 0.15, 0.13, 0.4, 7, Geo.dim(TILE, 1.1))
		"skylight":
			g.box(b * Geo.at(0, 0.18, 0), Vector3(1.2, 0.36, 1.8), Geo.dim(PALE, 0.85))
			var gl := Color(1.0, 0.64, 0.30, 0.34)
			for d in [-1, 1]:
				var p0 := Vector3(d * 0.54, 0.36, 0.84)
				var p1 := Vector3(d * 0.54, 0.36, -0.84)
				var t0 := Vector3(0, 0.78, 0.84)
				var t1 := Vector3(0, 0.78, -0.84)
				if d == 1:
					g.quad(b * p0, b * p1, b * t1, b * t0, gl)
				else:
					g.quad(b * p1, b * p0, b * t0, b * t1, gl)
				for k in 4:
					var u := k / 3.0
					g.rod(b * p0.lerp(p1, u), b * t0.lerp(t1, u), 0.03, IRON, 4)
			g.tri(b * Vector3(-0.54, 0.36, 0.84), b * Vector3(0.54, 0.36, 0.84), b * Vector3(0, 0.78, 0.84), gl)
			g.rod(b * Vector3(0, 0.79, 0.86), b * Vector3(0, 0.79, -0.86), 0.04, IRON, 4)
		"washing":
			for d in [-1, 1]:
				g.rod(b * Vector3(d * 1.25, 0, 0), b * Vector3(d * 1.25, 1.75, 0), 0.05, WOOD_DARK, 5)
			g.rod(b * Vector3(-1.25, 1.7, 0), b * Vector3(1.25, 1.7, 0), 0.014, ROPE, 3)
			for k in 4:
				var u := -1.05 + k * 0.56
				var h := r(0.6, 0.95)
				var c := Geo.dim([PALE, CLOTH[1], PALE, CLOTH[2]][k], 1.05)
				g.quad(b * Vector3(u, 1.7 - h, 0.06), b * Vector3(u + 0.44, 1.7 - h, 0.1), b * Vector3(u + 0.44, 1.69, 0), b * Vector3(u, 1.69, 0), c)
				g.quad(b * Vector3(u + 0.44, 1.7 - h, 0.09), b * Vector3(u, 1.7 - h, 0.05), b * Vector3(u, 1.69, -0.01), b * Vector3(u + 0.44, 1.69, -0.01), Geo.dim(c, 0.7))
		"pots":
			for k in 3:
				var m := b * Geo.at(0, 0, -1.0 + k * 0.62)
				g.lathe(m, [Vector2(0.15, 0.0), Vector2(0.23, 0.34), Vector2(0.25, 0.38), Vector2(0.2, 0.38)], 8, Geo.dim(TILE, 1.15))
				for i in 6:
					var t := TAU * i / 6.0 + k
					g.ball(m * Geo.at(sin(t) * 0.14, 0.5 + 0.08 * (i % 3), cos(t) * 0.14), Vector3(0.13, 0.14, 0.13), 5, Geo.dim(Color(0.12, 0.29, 0.10, 0), r(0.8, 1.4)) if i % 3 else Color(0.62, 0.2, 0.22, 0))
		"chest":
			g.box(b * Geo.at(0, 0.2, 0), Vector3(0.85, 0.4, 0.55), WOOD)
			for d in [-1, 0, 1]:
				g.box(b * Geo.at(d * 0.36, 0.21, 0), Vector3(0.09, 0.44, 0.59), IRON)
			for k in 9:
				g.ball(b * Geo.at(r(-0.3, 0.3), 0.42, r(-0.18, 0.18)), Vector3(0.09, 0.05, 0.09), 5, GOLD)
			g.box(b * Geo.at(0, 0.6, -0.32, 0, -0.5), Vector3(0.85, 0.42, 0.1), Geo.dim(WOOD, 0.9))
		"sluice":
			# 水門のわきの石の柱と、水へ下りる鉄の扉
			g.box(Geo.at(x, (BED + 2.9) / 2.0, z), Vector3(1.0, 2.9 - BED, 1.1), Geo.dim(STONE, 1.0))
			g.box(Geo.at(x, 3.0, z), Vector3(1.3, 0.3, 1.4), Geo.dim(PALE, 1.0))
			var d: int = p["d"]
			for k in 2:
				g.box(Geo.at(x + d * (1.6 + k * 2.0), (BED + 0.9) / 2.0, z), Vector3(1.9, 0.9 - BED, 0.24), Geo.dim(IRON, 1.3))
				g.box(Geo.at(x + d * (1.6 + k * 2.0), 0.85, z), Vector3(2.0, 0.18, 0.4), Geo.dim(IRON, 1.8))
			g.torus(Geo.at(x, 1.7, z + 0.6, 0, PI / 2), 0.42, 0.06, 12, 5, Geo.dim(BRASS, 0.9))
			for k in 3:
				g.box(Geo.at(x, 1.7, z + 0.6, 0, 0, PI * k / 3.0), Vector3(0.84, 0.06, 0.06), Geo.dim(BRASS, 0.8))
		"brazier":
			g.cyl(b, 0.34, 0.24, 0.2, 8, STONE)
			g.cyl(b * Geo.at(0, 0.2, 0), 0.1, 0.1, 0.6, 7, IRON)
			g.lathe(b * Geo.at(0, 0.78, 0), [Vector2(0.14, 0.0), Vector2(0.42, 0.28), Vector2(0.46, 0.34), Vector2(0.36, 0.34)], 9, IRON)
			for k in 6:
				g.lathe(b * Geo.at(r(-0.18, 0.18), 1.05, r(-0.18, 0.18), r(0, 3), r(-0.2, 0.2)), [Vector2(0.13, 0.0), Vector2(0.1, 0.2), Vector2(0, 0.5 + r(0, 0.2))], 5, Color(1.0, 0.45 + 0.08 * k, 0.12, 1.0))
		"column":
			var m := b * Geo.at(0, 0.36, -1.1, 0, PI / 2)
			for k in 4:
				g.cyl(m * Geo.at(r(-0.04, 0.04), k * 0.56, 0), 0.36, 0.36, 0.52, 10, Geo.dim(PALE, r(0.8, 1.0)))
			g.box(b * Geo.at(0, 0.36, -1.35), Vector3(0.95, 0.75, 0.28), PALE)


## 屋上に散った小物と、広場の石のかけら
func _litter() -> void:
	for t in 220:
		var x := r(8, 46)
		var z := r(10, 64)
		if L.at(roundi(x), roundi(z)) != Layout.FLOOR or L.on_ramp(Vector2(x, z)):
			continue
		var y := L.level_at(roundi(x), roundi(z))
		if height_at(x, z) > y + 0.05:
			continue
		var g := _g(solids, x, z)
		if t % 3 == 0:
			for k in 4:
				var a := r(0, TAU)
				var o := Vector3(x + r(-0.12, 0.12), y, z + r(-0.12, 0.12))
				var tip := o + Vector3(sin(a) * 0.1, r(0.1, 0.24), cos(a) * 0.1)
				var s := Vector3(0.7, 0, -0.7) * 0.03
				var c := Geo.dim(Color(0.13, 0.25, 0.12, 0), r(0.8, 1.5))
				g.tri(o - s, o + s, tip, c)
				g.tri(o + s, o - s, tip, c)
		else:
			var s := r(0.03, 0.09)
			g.box(Geo.at(x, y + s * 0.4, z, r(0, 3)), Vector3(s * 2.4, s, s * 1.8), Geo.dim(TILE if z > 26 else STONE, r(0.8, 1.2)))


func maps() -> Dictionary:
	var out: Dictionary = super()
	# 影のもとの高さで、水の中か床かを見分ける。水の上の明るさは水面の高さで取り直す
	var lm: Image = out["light"]
	# 水面だけを照らさない灯り（dry: 水の底や壁の灯り）は、水面には入れない
	var all := L.lamps
	L.lamps = all.filter(func(l): return not l.has("dry"))
	for z in lm.get_height():
		for x in lm.get_width():
			var px := (x + 0.5) / SUB - 0.5
			var pz := (z + 0.5) / SUB - 0.5
			if L.at(roundi(px), roundi(pz)) == Layout.WATER:
				lm.set_pixel(x, z, encode(light(Vector3(px, L.water_y, pz), Vector3.ZERO, [])))
	L.lamps = all
	return out
