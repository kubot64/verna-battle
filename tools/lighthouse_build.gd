extends "res://tools/walk_build.gd"
## 霧の灯台: 岬の岩場、海、灯台の塔と、その置き物

const Light = preload("res://scenes/walk/lighthouse_layout.gd")
const PLASTER := Color(0.56, 0.57, 0.56, 0)
const RED := Color(0.42, 0.095, 0.075, 0)
const ROCKC := Color(0.27, 0.295, 0.33, 0)
const GRASS := Color(0.135, 0.20, 0.125, 0)
const EARTH := Color(0.265, 0.225, 0.175, 0)
const BRASS := Color(0.50, 0.36, 0.13, 0)
const GLASS := Color(0.20, 0.32, 0.36, 0.05)


func build() -> void:
	_coast()
	for z in H:
		for x in W:
			if L.at(x, z) == Layout.FLOOR and not L.on_ramp(Vector2(x, z)) and L.level_at(x, z) < Light.TOP:
				_floor(x, z)
	_bridge()
	_steps()
	_tower()
	for p in L.props:
		_prop(p)
	_litter()


# --- 岬の岩 ------------------------------------------------------------------

## 床のない所の岩の高さ。床の縁から海へ、でこぼこに落ちていく
func _rock_height(x: float, z: float) -> float:
	var best := -9.0
	var cx := roundi(x)
	var cz := roundi(z)
	for a in range(-4, 5):
		for b in range(-4, 5):
			if L.at(cx + a, cz + b) != Layout.FLOOR:
				continue
			var d := Vector2(maxf(absf(x - cx - a) - 0.5, 0.0), maxf(absf(z - cz - b) - 0.5, 0.0)).length()
			var y: float = minf(L.ground(Vector2(cx + a, cz + b)), 1.5)
			best = maxf(best, y - 0.03 - d * 0.42 - d * d * 0.42)
	if best < -5.0:
		return best
	var n := (wn(x + 20.0, z, 0.55) - 0.5) * 1.5 + (wn(x, z + 9.0, 1.4) - 0.5) * 0.55
	return best + n * smoothstep(0.0, 1.2, _edge(x, z))


func _edge(x: float, z: float) -> float:
	var e := 9.0
	for a in range(-2, 3):
		for b in range(-2, 3):
			if L.at(roundi(x) + a, roundi(z) + b) == Layout.FLOOR:
				e = minf(e, Vector2(maxf(absf(x - roundi(x) - a) - 0.5, 0.0), maxf(absf(z - roundi(z) - b) - 0.5, 0.0)).length())
	return e


func _coast() -> void:
	var step := 0.5
	var nx := int((W + 6) / step)
	var nz := int((H + 6) / step)
	var hh := PackedFloat32Array()
	hh.resize((nx + 1) * (nz + 1))
	for j in nz + 1:
		for i in nx + 1:
			hh[j * (nx + 1) + i] = _rock_height(-3.5 + i * step, -3.5 + j * step)
	for j in nz:
		for i in nx:
			var x := -3.5 + i * step
			var z := -3.5 + j * step
			if L.at(roundi(x + 0.25), roundi(z + 0.25)) == Layout.FLOOR:
				continue
			var a := hh[j * (nx + 1) + i]
			var b := hh[j * (nx + 1) + i + 1]
			var c := hh[(j + 1) * (nx + 1) + i]
			var d := hh[(j + 1) * (nx + 1) + i + 1]
			if maxf(maxf(a, b), maxf(c, d)) < L.water_y - 0.15:
				continue
			var g := _g(solids, clampf(x, 0, W), clampf(z, 0, H))
			var P := [Vector3(x, c, z + step), Vector3(x + step, d, z + step), Vector3(x + step, b, z), Vector3(x, a, z)]
			g.tri(P[0], P[1], P[2], _rock_col(x, (c + d + b) / 3.0, z, P[0], P[1], P[2]))
			g.tri(P[0], P[2], P[3], _rock_col(x + 0.2, (c + b + a) / 3.0, z, P[0], P[2], P[3]))
	# 床の縁の、海へ落ちる面
	for z in H:
		for x in W:
			if L.at(x, z) != Layout.FLOOR or L.level_at(x, z) >= Light.TOP:
				continue
			for q in [Vector2i(0, 1), Vector2i(1, 0)]:
				if L.at(x + q.x, z + q.y) == Layout.FLOOR and absf(L.level_at(x + q.x, z + q.y) - L.level_at(x, z)) < 0.05:
					continue
				var y := L.level_at(x, z)
				var c := Geo.dim(ROCKC, r(0.6, 0.9))
				var g := _g(solids, x, z)
				if q.y == 1:
					g.quad(Vector3(x - 0.5, L.water_y - 0.5, z + 0.5), Vector3(x + 0.5, L.water_y - 0.5, z + 0.5), Vector3(x + 0.5, y, z + 0.5), Vector3(x - 0.5, y, z + 0.5), c)
				else:
					g.quad(Vector3(x + 0.5, L.water_y - 0.5, z + 0.5), Vector3(x + 0.5, L.water_y - 0.5, z - 0.5), Vector3(x + 0.5, y, z - 0.5), Vector3(x + 0.5, y, z + 0.5), c)


func _rock_col(x: float, y: float, z: float, a: Vector3, b: Vector3, c: Vector3) -> Color:
	var up := (b - a).cross(c - a).normalized().y
	var k := r(0.78, 1.14) * (0.78 + 0.44 * wn(x, z, 0.6))
	var col := Geo.dim(ROCKC, k)
	# 平らで海から離れた所は草、波の届く所は暗く濡れる
	var grass := smoothstep(0.72, 0.93, up) * smoothstep(-0.55, 0.0, y) * (1.0 if z > 26.5 else 0.35)
	col = col.lerp(Geo.dim(GRASS, r(0.8, 1.2)), grass)
	return col.lerp(Color(col.r * 0.42, col.g * 0.50, col.b * 0.56, 0), 1.0 - smoothstep(L.water_y + 0.1, L.water_y + 0.8, y))


func _track(p: Vector2) -> float:
	var d := 9.0
	for i in Light.TRACK.size() - 1:
		d = minf(d, p.distance_to(Geometry2D.get_closest_point_to_segment(p, Light.TRACK[i], Light.TRACK[i + 1])))
	return d


func _floor_col(px: float, pz: float, x: int, z: int) -> Color:
	if L.turf(x, z) < 0.5:
		var o := super(px, pz, x, z)
		return Color(o.r * 0.95, o.g, o.b * 1.03, 0)
	var t := 1.0 - smoothstep(0.55, 1.25, _track(Vector2(px, pz)) + (wn(px, pz, 0.9) - 0.5) * 1.1)
	var b := 0.72 + 0.5 * wn(px + 40.0, pz, 0.35)
	var c := GRASS.lerp(EARTH, t)
	return Color(c.r * b, c.g * b, c.b * b, 1.0)


func _bridge() -> void:
	for z in H:
		for x in W:
			if L.at(x, z) != Layout.BRIDGE:
				continue
			var y := L.level_at(x, z)
			var g := _g(solids, x, z)
			for k in 4:
				g.box(Geo.at(x - 0.375 + k * 0.25, y - 0.03 + r(-0.015, 0.015), z, r(-0.03, 0.03)), Vector3(0.225, 0.07, 1.02), Geo.dim(WOOD, r(0.7, 1.1)))
			for d in [-1, 1]:
				if L.at(x, z + d) == Layout.BRIDGE:
					continue
				g.box(Geo.at(x, y - 0.1, z + d * 0.46), Vector3(1.02, 0.14, 0.12), WOOD_DARK)
				g.cyl(Geo.at(x - 0.45, L.water_y - 0.5, z + d * 0.46), 0.09, 0.07, y - L.water_y + 1.1, 6, WOOD_DARK)
				var a := Vector3(x - 0.45, y + 0.5, z + d * 0.46)
				g.rod(a, a + Vector3(0.5, -0.14, 0), 0.025, ROPE)
				g.rod(a + Vector3(0.5, -0.14, 0), a + Vector3(1, 0, 0), 0.025, ROPE)
			if L.at(x + 1, z) != Layout.BRIDGE and L.at(x, z + 1) != Layout.BRIDGE:
				g.cyl(Geo.at(x + 0.55, L.water_y - 0.5, z + 0.46), 0.09, 0.07, y - L.water_y + 1.1, 6, WOOD_DARK)


## 坂を石段にする
func _steps() -> void:
	for q in L.ramps:
		var rect: Rect2 = q["rect"]
		var drop: float = q["from"] - q["to"]
		var grand: bool = q["from"] >= Light.TOP
		var n := int(ceil(drop / (0.20 if grand else 0.19)))
		var dz := rect.size.y / n
		var parts := 4
		var pw := rect.size.x / parts
		for i in n:
			var z := rect.position.y + (i + 0.5) * dz
			var y: float = q["from"] - drop * (i + 0.5) / n
			var g := _g(solids, rect.get_center().x, z)
			for k in parts:
				var h := y - (0.0 if grand else L.water_y) + 0.6
				var c := _stone_col(rect.position.x + k, 1.6, z, 1.05 if grand else 0.8)
				g.box(Geo.at(rect.position.x + (k + 0.5) * pw, y - h / 2.0 + r(-0.012, 0.012), z), Vector3(pw - 0.02, h, dz + 0.02), c)
		if grand:
			# 両わきの石の手すり
			for d in [-1, 1]:
				for i in n:
					var z := rect.position.y + (i + 0.5) * dz
					var y: float = q["from"] - drop * (i + 0.5) / n
					_g(solids, 14, z).box(Geo.at(Light.TOWER.x + d * 1.76, y / 2.0 + 0.2, z), Vector3(0.36, y + 0.85, dz + 0.01), Geo.dim(PLASTER, r(0.82, 1.0)))
				_g(solids, 14, 18).ball(Geo.at(Light.TOWER.x + d * 1.76, 2.5, 18.35), Vector3(0.24, 0.24, 0.24), 8, Geo.dim(STONE, 0.9))


# --- 灯台の塔 ----------------------------------------------------------------

func _ring_pt(a: float, rad: float, y: float) -> Vector3:
	return Vector3(Light.TOWER.x + sin(a) * rad, y, Light.TOWER.y + cos(a) * rad)


func _tower() -> void:
	var R: float = Light.TOWER_R
	var top: float = Light.TOP
	# 壁: 白い漆喰に赤い帯。こちらを向いた側だけ
	var y := L.water_y - 0.3
	var a0 := deg_to_rad(-62.0)
	var a1 := deg_to_rad(152.0)
	while y < top - 0.05:
		var ch := minf(0.46, top - y)
		if y + ch > top - 0.2:
			ch = top - y
		var a := a0 + r(0.0, 0.05)
		while a < a1:
			var w := r(0.12, 0.2)
			var d := r(0.0, 0.05)
			var band := y > 2.35 and y < 3.25
			var stain := 1.0 - smoothstep(-0.8, 1.6, y + (wn(a * 6.0, y, 0.9) - 0.5) * 1.6)
			var c := Geo.dim(RED if band else PLASTER, r(0.86, 1.08))
			c = c.lerp(Color(0.17, 0.20, 0.17, 0), stain * 0.75)
			var mid := _ring_pt(a + w / 2.0, R, y)
			var g := _g(solids, clampf(mid.x, 0, W), clampf(mid.z, 0, H))
			g.quad(_ring_pt(a, R - 0.05, y), _ring_pt(a + w, R - 0.05, y), _ring_pt(a + w, R - 0.05, y + ch), _ring_pt(a, R - 0.05, y + ch), Geo.dim(c, 0.35))
			g.quad(_ring_pt(a + 0.004, R + d, y + 0.015), _ring_pt(a + w - 0.004, R + d, y + 0.015), _ring_pt(a + w - 0.004, R + d, y + ch - 0.015), _ring_pt(a + 0.004, R + d, y + ch - 0.015), c)
			a += w
		y += ch
	# 縁の石と、床の石畳（中心から輪に並べる）
	var n := 48
	for i in n:
		var b0 := TAU * i / n
		var b1 := TAU * (i + 1) / n
		var gate_side := absf(wrapf((b0 + b1) / 2.0, -PI, PI)) < 0.30
		var g := _g(solids, Light.TOWER.x, Light.TOWER.y)
		if not gate_side:
			var c := _stone_col(i, 2.0, i * 0.7, 1.15)
			g.quad(_ring_pt(b0, R + 0.16, top - 0.22), _ring_pt(b1, R + 0.16, top - 0.22), _ring_pt(b1, R + 0.16, top + 0.12), _ring_pt(b0, R + 0.16, top + 0.12), c)
			g.quad(_ring_pt(b0, R + 0.16, top + 0.12), _ring_pt(b1, R + 0.16, top + 0.12), _ring_pt(b1, R - 0.32, top + 0.12), _ring_pt(b0, R - 0.32, top + 0.12), Geo.dim(c, 1.1))
			g.quad(_ring_pt(b1, R - 0.32, top - 0.02), _ring_pt(b0, R - 0.32, top - 0.02), _ring_pt(b0, R - 0.32, top + 0.12), _ring_pt(b1, R - 0.32, top + 0.12), Geo.dim(c, 0.7))
		var f := _g(floors, Light.TOWER.x, Light.TOWER.y)
		for k in 8:
			var r0 := R * k / 8.0
			var r1 := R * (k + 1) / 8.0
			for t in [[_ring_pt(b0, r1, top), _ring_pt(b1, r1, top), _ring_pt(b1, r0, top)], [_ring_pt(b0, r1, top), _ring_pt(b1, r0, top), _ring_pt(b0, r0, top)]]:
				for v in [t[0], t[2], t[1]]:
					f.verts.append(v)
					f.norms.append(Vector3.UP)
					var s := 0.78 + 0.4 * wn(v.x, v.z, 0.5)
					# 足もとの鉄の輪の模様
					if k == 6:
						s *= 0.55
					f.cols.append(Color(PAVE.r * s, PAVE.g * s, PAVE.b * s, 0))
	# 手前は低い鉄の柵、奥は割れた窓の枠
	var m := 24
	for i in m:
		var b0 := TAU * i / m
		var b1 := TAU * (i + 1) / m
		var mid := wrapf((b0 + b1) / 2.0, -PI, PI)
		var g := _g(solids, Light.TOWER.x, Light.TOWER.y)
		var rr := R - 0.08
		var back := mid > deg_to_rad(128.0) or mid < deg_to_rad(-38.0)
		if back:
			var p0 := _ring_pt(b0, rr, top)
			var p1 := _ring_pt(b1, rr, top)
			g.rod(p0, p0 + Vector3(0, 3.1, 0), 0.075, IRON, 6)
			for yy in [0.55, 1.75, 3.05]:
				g.rod(p0 + Vector3(0, yy, 0), p1 + Vector3(0, yy, 0), 0.05 if yy < 3.0 else 0.1, IRON, 5)
			# 腰板と、ところどころ残った硝子
			g.quad(p1, p0, p0 + Vector3(0, 0.55, 0), p1 + Vector3(0, 0.55, 0), Geo.dim(PLASTER, r(0.6, 0.8)))
			g.quad(p0, p1, p1 + Vector3(0, 0.55, 0), p0 + Vector3(0, 0.55, 0), Geo.dim(PLASTER, r(0.6, 0.8)))
			if i % 3 != 1:
				var cut := r(0.5, 1.15)
				g.tri(p0 + Vector3(0, 0.6, 0), p1 + Vector3(0, 0.6, 0), p0 + Vector3(0, 0.6 + cut, 0), GLASS)
				g.tri(p1 + Vector3(0, 0.6, 0), p0 + Vector3(0, 0.6, 0), p0 + Vector3(0, 0.6 + cut, 0), GLASS)
				g.tri(p0 + Vector3(0, 3.0, 0), p1 + Vector3(0, 3.0, 0), p1 + Vector3(0, 3.0 - cut, 0), GLASS)
				g.tri(p1 + Vector3(0, 3.0, 0), p0 + Vector3(0, 3.0, 0), p1 + Vector3(0, 3.0 - cut, 0), GLASS)
		elif absf(mid) > 0.36:
			var p0 := _ring_pt(b0, rr, top)
			var p1 := _ring_pt(b1, rr, top)
			for t in 3:
				var q := p0.lerp(p1, t / 3.0)
				g.rod(q, q + Vector3(0, 0.62, 0), 0.03 if t else 0.05, IRON, 4)
			g.rod(p0 + Vector3(0, 0.62, 0), p1 + Vector3(0, 0.62, 0), 0.045, IRON, 4)


# --- 置き物 ------------------------------------------------------------------

func _prop(p: Dictionary) -> void:
	var x: float = p["x"]
	var z: float = p["z"]
	var a: float = p["a"]
	var g := _g(solids, x, z)
	var b := Geo.at(x, L.ground(Vector2(x, z)), z, a)
	if _common(p, g, b):
		return
	match p["kind"]:
		"hook":
			# 羊飼いの杖のような鉄の柱に、船のランタン
			g.cyl(b, 0.13, 0.09, 0.14, 6, IRON)
			g.rod(b * Vector3(0, 0.1, 0), b * Vector3(0, 1.9, 0), 0.038, IRON, 5)
			var q := Vector3(0, 1.9, 0)
			for k in 6:
				var t := PI * (k + 1) / 7.0
				var e := Vector3(0, 1.9 + sin(t) * 0.21, 0.21 - cos(t) * 0.21)
				g.rod(b * q, b * e, 0.034, IRON, 5)
				q = e
			g.rod(b * q, b * Vector3(0, 1.86, 0.42), 0.012, IRON, 3)
			Shapes.lantern(g, b * Geo.at(0, 1.45, 0.42))
		"boulder":
			var s: float = p["s"]
			for k in 3:
				var o := Vector3(r(-0.4, 0.4) * s, s * 0.25 - k * 0.05, r(-0.4, 0.4) * s) if k else Vector3(0, s * 0.35, 0)
				var m := b * Transform3D(Basis.from_euler(Vector3(r(-0.4, 0.4), r(0, 3), r(-0.4, 0.4))), o)
				g.ball(m, Vector3(s, s * 0.75, s * 0.85) * (1.0 if k == 0 else r(0.4, 0.6)), 6, Geo.dim(ROCKC, r(0.85, 1.2)))
		"jetty":
			# 小舟を着けた桟橋。陸から海へ
			for k in 9:
				g.box(Geo.at(x + r(-0.02, 0.02), -0.09 + r(-0.012, 0.012), z - 0.6 + k * 0.27, r(-0.03, 0.03)), Vector3(1.5, 0.07, 0.24), Geo.dim(WOOD, r(0.7, 1.05)))
			for d in [-1, 1]:
				for k in 3:
					g.cyl(Geo.at(x + d * 0.75, L.water_y - 0.5, z - 0.5 + k * 1.05), 0.1, 0.08, 1.7 + (0.35 if k == 2 else 0.0), 6, WOOD_DARK)
			_dinghy(g, Geo.at(x - 1.75, L.water_y, z + 0.9, 0.12))
			g.rod(Vector3(x - 0.75, 0.0, z + 1.6), Vector3(x - 1.5, L.water_y + 0.4, z + 2.2), 0.02, ROPE)
		"sign":
			g.box(b * Geo.at(0, 0.55, 0), Vector3(0.1, 1.1, 0.1), WOOD_DARK)
			g.box(b * Geo.at(0.12, 0.95, 0.06, 0, 0, 0.05), Vector3(0.8, 0.24, 0.05), WOOD)
			g.box(b * Geo.at(-0.08, 0.68, 0.06, 0, 0, -0.08), Vector3(0.62, 0.2, 0.05), Geo.dim(WOOD, 0.85))
		"ruin":
			var len: float = p["len"]
			var q := -len / 2.0
			while q < len / 2.0:
				var w := r(0.38, 0.6)
				var top: float = p["h"] * (0.45 + 0.55 * wn(q + x, z, 1.1))
				var y := 0.0
				while y < top:
					var h := r(0.2, 0.3)
					g.box(b * Geo.at(q + w / 2.0, y + h / 2.0, r(-0.03, 0.03), r(-0.05, 0.05)), Vector3(w - 0.03, h - 0.02, r(0.38, 0.46)), _stone_col(x + q, y + 0.5, z, 1.0))
					y += h
				q += w
		"cottage":
			_cottage(g, b)
		"woodpile":
			for k in 11:
				var row := 0 if k < 5 else (1 if k < 9 else 2)
				var i := k if k < 5 else (k - 5 if k < 9 else k - 9)
				g.cyl(b * Geo.at((i - 2.0 + row * 0.5) * 0.27, 0.13 + row * 0.23, -0.4, 0, PI / 2), 0.125, 0.125, 0.8, 7, Geo.dim(WOOD, r(0.6, 1.0)))
		"net":
			for d in [-1, 1]:
				g.rod(b * Vector3(d * 1.0, 0, 0), b * Vector3(d * 1.0, 1.45, 0), 0.05, WOOD_DARK, 5)
			g.rod(b * Vector3(-1.15, 1.42, 0), b * Vector3(1.15, 1.42, 0), 0.04, WOOD, 5)
			for i in 9:
				for j in 5:
					var c0 := Vector3(-0.95 + i * 0.21, 1.4 - j * 0.23, 0.04 + 0.05 * sin(i + j))
					g.rod(b * c0, b * (c0 + Vector3(0.21, -0.23, 0.02)), 0.012, Geo.dim(ROPE, 0.85), 3)
					g.rod(b * (c0 + Vector3(0.21, 0, 0)), b * (c0 + Vector3(0, -0.23, 0.02)), 0.012, Geo.dim(ROPE, 0.85), 3)
			for i in 4:
				g.ball(b * Geo.at(-0.8 + i * 0.5, 0.24, 0.08), Vector3(0.09, 0.09, 0.09), 6, Color(0.42, 0.17, 0.11, 0))
		"bell":
			for d in [-1, 1]:
				g.box(b * Geo.at(d * 0.68, 0.95, 0, 0, 0, d * 0.06), Vector3(0.14, 1.9, 0.16), WOOD_DARK)
				g.box(b * Geo.at(d * 0.7, 0.08, 0), Vector3(0.24, 0.16, 0.7), WOOD_DARK)
			g.box(b * Geo.at(0, 1.92, 0), Vector3(1.75, 0.15, 0.2), WOOD)
			g.lathe(b * Geo.at(0, 0.98, 0), [Vector2(0.36, 0.0), Vector2(0.31, 0.1), Vector2(0.24, 0.35), Vector2(0.2, 0.55), Vector2(0.09, 0.68), Vector2(0, 0.7)], 12, BRASS)
			g.cyl(b * Geo.at(0, 0.84, 0), 0.06, 0.05, 0.22, 6, IRON)
			g.rod(b * Vector3(0, 1.66, 0), b * Vector3(0, 1.9, 0), 0.04, IRON)
			g.rod(b * Vector3(0, 0.86, 0), b * Vector3(0.16, 0.35, 0.1), 0.018, ROPE)
		"cog":
			# 霧灯の回転仕掛けから外れた歯車
			var m := b * Geo.at(0, 0.12, 0, 0, 0.12)
			g.torus(m, 0.42, 0.07, 14, 5, Geo.dim(BRASS, 0.75))
			for k in 10:
				g.box(m * Geo.at(0, 0, 0, TAU * k / 10.0) * Geo.at(0, 0, 0.52), Vector3(0.12, 0.12, 0.13), Geo.dim(BRASS, 0.7))
			for k in 3:
				g.box(m * Geo.at(0, 0, 0, PI * k / 3.0), Vector3(0.07, 0.07, 0.8), Geo.dim(BRASS, 0.6))
			g.cyl(m * Geo.at(0, -0.08, 0), 0.12, 0.12, 0.18, 8, IRON)
		"tools":
			g.rod(b * Vector3(-0.3, 0.04, 0), b * Vector3(0.35, 0.04, 0.1), 0.035, IRON)
			g.box(b * Geo.at(0.1, 0.12, -0.35), Vector3(0.5, 0.22, 0.26), Geo.dim(RED, 0.8))
			g.rod(b * Vector3(-0.1, 0.3, -0.35), b * Vector3(0.3, 0.3, -0.35), 0.025, IRON)
		"lens":
			_lens(g, b)


func _dinghy(g: Geo, b: Transform3D) -> void:
	var n := 9
	var ring := func(k: int) -> Array:
		var t := float(k) / n * 2.0 - 1.0
		var w := 0.55 * pow(maxf(1.0 - pow(absf(t), 2.6), 0.0), 0.6) + 0.03
		var y := 0.32 + 0.2 * t * t
		return [Vector3(-w, y, t * 1.4), Vector3(-w * 0.7, -0.12, t * 1.28), Vector3(w * 0.7, -0.12, t * 1.28), Vector3(w, y, t * 1.4)]
	for k in n:
		var q0: Array = ring.call(k)
		var q1: Array = ring.call(k + 1)
		var c := Geo.dim(WOOD, 0.95 if k % 2 else 0.8)
		for i in 3:
			g.quad(b * q0[i], b * q1[i], b * q1[i + 1], b * q0[i + 1], Geo.dim(c, 0.7))
			g.quad(b * q0[i + 1], b * q1[i + 1], b * q1[i], b * q0[i], c)
		for i in [0, 3]:
			g.rod(b * q0[i], b * q1[i], 0.045, Geo.dim(WOOD, 1.2))
	g.box(b * Geo.at(0, 0.2, 0.2), Vector3(0.95, 0.05, 0.22), WOOD)


## 灯台守の小屋。石の壁に、苔むした板屋根。窓に灯りがともる
func _cottage(g: Geo, b: Transform3D) -> void:
	var sx := 3.7
	var sz := 2.5
	var h := 1.75
	g.box(b * Geo.at(0, h / 2.0, 0), Vector3(sx - 0.1, h, sz - 0.1), Geo.dim(STONE, 0.25))
	for side in 2:
		var len := sx if side == 0 else sz
		var f := b * (Geo.at(0, 0, sz / 2.0 - 0.05) if side == 0 else Geo.at(sx / 2.0 - 0.05, 0, 0, PI / 2))
		var y := 0.0
		while y < h - 0.02:
			var ch := minf(0.29, h - y)
			var q := -len / 2.0
			while q < len / 2.0 - 0.02:
				var w := minf(r(0.35, 0.7), len / 2.0 - q)
				g.box(f * Geo.at(q + w / 2.0, y + ch / 2.0, r(-0.01, 0.03)), Vector3(w - 0.025, ch - 0.02, 0.12), _stone_col(b.origin.x + q, y + 0.35, b.origin.z, 1.1))
				q += w
			y += ch
		# 窓
		var wx := -1.0 if side == 0 else 0.0
		g.box(f * Geo.at(wx, 1.05, 0.06), Vector3(0.66, 0.62, 0.08), WOOD_DARK)
		g.box(f * Geo.at(wx, 1.05, 0.085), Vector3(0.52, 0.48, 0.06), Color(1.0, 0.58, 0.22, 0.8))
		g.box(f * Geo.at(wx, 1.05, 0.12), Vector3(0.05, 0.5, 0.03), WOOD_DARK)
		g.box(f * Geo.at(wx, 1.05, 0.12), Vector3(0.54, 0.05, 0.03), WOOD_DARK)
	# 戸
	var f := b * Geo.at(0.45, 0, sz / 2.0)
	g.box(f * Geo.at(0, 0.68, 0.0), Vector3(0.82, 1.36, 0.12), WOOD_DARK)
	for k in 4:
		g.box(f * Geo.at(-0.27 + k * 0.18, 0.66, 0.05), Vector3(0.165, 1.26, 0.05), Geo.dim(WOOD, r(0.75, 1.0)))
	g.box(f * Geo.at(0, 0.05, 0.25), Vector3(1.0, 0.1, 0.4), Geo.dim(STONE, 0.9))
	# 三角の屋根（棟は x の向き）
	var rise := 1.05
	var over := 0.28
	for d in [-1, 1]:
		var e0 := Vector3(-sx / 2.0 - over, h - 0.06, d * (sz / 2.0 + over))
		var e1 := Vector3(sx / 2.0 + over, h - 0.06, d * (sz / 2.0 + over))
		var r0 := Vector3(-sx / 2.0 - over, h + rise, 0)
		var r1 := Vector3(sx / 2.0 + over, h + rise, 0)
		for i in 9:
			for j in 5:
				var u0 := i / 9.0
				var u1 := (i + 1) / 9.0
				var v0 := j / 5.0
				var v1 := (j + 1) / 5.0 + 0.03
				var lift := Vector3(0, 0.035 * (1 - (j % 2)) + r(0, 0.03), 0)
				var c := Geo.dim(Color(0.20, 0.215, 0.235, 0), r(0.75, 1.2)).lerp(Color(0.12, 0.19, 0.11, 0), smoothstep(0.55, 0.8, wn(i, j, 0.7)) * 0.7)
				var q0 := e0.lerp(e1, u0).lerp(r0.lerp(r1, u0), v0) + lift
				var q1 := e0.lerp(e1, u1).lerp(r0.lerp(r1, u1), v0) + lift
				var q2 := e0.lerp(e1, u1).lerp(r0.lerp(r1, u1), v1) + lift
				var q3 := e0.lerp(e1, u0).lerp(r0.lerp(r1, u0), v1) + lift
				if d == 1:
					g.quad(b * q0, b * q1, b * q2, b * q3, c)
				else:
					g.quad(b * q1, b * q0, b * q3, b * q2, c)
	g.rod(b * Vector3(-sx / 2.0 - over, h + rise + 0.03, 0), b * Vector3(sx / 2.0 + over, h + rise + 0.03, 0), 0.07, WOOD_DARK)
	# 東の妻壁
	g.tri(b * Vector3(sx / 2.0, h, sz / 2.0), b * Vector3(sx / 2.0, h, -sz / 2.0), b * Vector3(sx / 2.0, h + rise, 0), Geo.dim(STONE, 0.7))
	# 煙突
	g.box(b * Geo.at(-1.1, h + 0.75, -0.35), Vector3(0.5, 1.7, 0.5), Geo.dim(STONE, 0.75))
	g.box(b * Geo.at(-1.1, h + 1.62, -0.35), Vector3(0.62, 0.14, 0.62), Geo.dim(STONE, 0.9))


## 灯室のレンズ。真鍮の台の上に、硝子の輪を重ねた大きな灯り
func _lens(g: Geo, b: Transform3D) -> void:
	g.cyl(b, 1.05, 0.95, 0.22, 12, IRON)
	g.cyl(b * Geo.at(0, 0.22, 0), 0.6, 0.5, 0.55, 10, Geo.dim(BRASS, 0.8))
	g.cyl(b * Geo.at(0, 0.77, 0), 0.82, 0.82, 0.1, 12, BRASS)
	for k in 7:
		var t := (k - 3) / 3.0
		var rad := 0.68 - 0.22 * t * t
		g.lathe(b * Geo.at(0, 1.02 + k * 0.215, 0), [Vector2(rad - 0.05, 0.0), Vector2(rad + 0.06, 0.09), Vector2(rad - 0.05, 0.19)], 12, Color(1.0, 0.90, 0.66, 0.85 - absf(t) * 0.35))
	for k in 6:
		var a := TAU * k / 6.0
		g.rod(b * Vector3(sin(a) * 0.74, 0.82, cos(a) * 0.74), b * Vector3(sin(a) * 0.74, 2.6, cos(a) * 0.74), 0.035, BRASS)
	g.cyl(b * Geo.at(0, 2.56, 0), 0.8, 0.55, 0.14, 12, BRASS)
	g.cyl(b * Geo.at(0, 2.7, 0), 0.5, 0.08, 0.3, 10, Geo.dim(BRASS, 0.8))


func _litter() -> void:
	for t in 520:
		var x := r(6, 38)
		var z := r(18, 61)
		var cell := L.at(roundi(x), roundi(z))
		if cell != Layout.FLOOR or L.on_ramp(Vector2(x, z)):
			continue
		var y := L.level_at(roundi(x), roundi(z))
		if height_at(x, z) > y + 0.05:
			continue
		var g := _g(solids, x, z)
		if L.turf(roundi(x), roundi(z)) > 0.5 and _track(Vector2(x, z)) > 0.9:
			# 草むら
			var c := Geo.dim(GRASS, r(0.9, 1.7))
			for k in 5:
				var a := r(0, TAU)
				var o := Vector3(x + r(-0.14, 0.14), y, z + r(-0.14, 0.14))
				var tip := o + Vector3(sin(a) * 0.1, r(0.14, 0.3), cos(a) * 0.1)
				var s := Vector3(0.7, 0, -0.7) * 0.035
				g.tri(o - s, o + s, tip, c)
				g.tri(o + s, o - s, tip, c)
		elif t % 4 == 0:
			for k in 3:
				var s := r(0.03, 0.08)
				g.ball(Geo.at(x + r(-0.2, 0.2), y + s * 0.4, z + r(-0.2, 0.2), r(0, 3)), Vector3(s, s * 0.7, s * 1.2), 5, Geo.dim(ROCKC, r(0.9, 1.3)))


## 海の側には、岸の近さ（泡に使う）を入れる
func maps() -> Dictionary:
	var out: Dictionary = super()
	var lm: Image = out["light"]
	for z in lm.get_height():
		for x in lm.get_width():
			var px := (x + 0.5) / SUB - 0.5
			var pz := (z + 0.5) / SUB - 0.5
			if L.at(roundi(px), roundi(pz)) == Layout.FLOOR:
				if L.turf(roundi(px), roundi(pz)) > 0.5:
					var k := lm.get_pixel(x, z)
					k.a *= 0.72
					lm.set_pixel(x, z, k)
				continue
			var c := encode(light(Vector3(px, L.water_y, pz), Vector3.ZERO, []))
			c.a = smoothstep(-1.5, 0.1, _rock_height(px, pz) - L.water_y)
			lm.set_pixel(x, z, c)
	return out
