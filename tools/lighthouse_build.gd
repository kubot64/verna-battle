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
			if L.at(x, z) == Layout.FLOOR and not L.on_ramp(Vector2(x, z)) and L.zone(Vector2(x, z)) == 0:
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
			if L.at(cx + a, cz + b) != Layout.FLOOR or L.zone(Vector2(cx + a, cz + b)) != 0:
				continue
			var d := Vector2(maxf(absf(x - cx - a) - 0.5, 0.0), maxf(absf(z - cz - b) - 0.5, 0.0)).length()
			var y: float = minf(L.ground(Vector2(cx + a, cz + b)), 1.5)
			best = maxf(best, y - 0.03 - d * 0.42 - d * d * 0.42)
	# 塔の立つ岩
	var t := maxf(Vector2(x, z).distance_to(Light.TOWER) - Light.FOOT_R - 0.7, 0.0)
	best = maxf(best, 1.3 - t * 0.35 - t * t * 0.32)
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
			if L.at(roundi(x + 0.25), roundi(z + 0.25)) == Layout.FLOOR and L.zone(Vector2(x + 0.25, z + 0.25)) == 0:
				continue
			# 塔の真下は岩を張らない（塔を遠くに見せているあいだ、岩のうしろに隠れないように）
			if Vector2(x + 0.25, z + 0.25).distance_to(Light.TOWER) < Light.FOOT_R - 0.5:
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
			if L.at(x, z) != Layout.FLOOR or L.zone(Vector2(x, z)) != 0:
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
	var grass := smoothstep(0.72, 0.93, up) * smoothstep(-0.55, 0.0, y) * (1.0 if x > 33.0 else 0.3)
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
		var n := int(ceil(drop / 0.19))
		var dz := rect.size.y / n
		var parts := 4
		var pw := rect.size.x / parts
		for i in n:
			var z := rect.position.y + (i + 0.5) * dz
			var y: float = q["from"] - drop * (i + 0.5) / n
			var g := _g(solids, rect.get_center().x, z)
			for k in parts:
				var h := y - L.water_y + 0.6
				g.box(Geo.at(rect.position.x + (k + 0.5) * pw, y - h / 2.0 + r(-0.012, 0.012), z), Vector3(pw - 0.02, h, dz + 0.02), _stone_col(rect.position.x + k, 1.6, z, 0.8))


# --- 灯台の塔 ----------------------------------------------------------------

func _ring_pt(a: float, rad: float, y: float) -> Vector3:
	return Vector3(Light.TOWER.x + sin(a) * rad, y, Light.TOWER.y + cos(a) * rad)


## 高さ y での塔の半径。根もとが太く、首へ向かってすぼまる
func _girth(y: float) -> float:
	return lerpf(Light.NECK_R, Light.FOOT_R - 0.45, pow(1.0 - clampf(y / 24.5, 0.0, 1.0), 1.6))


## こちらを向いた側だけに、石を1段ならべる
func _course(y0: float, y1: float, r0: float, r1: float, w0: float, col: Callable, depth: float = 0.05) -> void:
	var a0 := PI / 4 - deg_to_rad(100.0)
	var a1 := PI / 4 + deg_to_rad(100.0)
	var g := _g(tower, 0, 0)
	var back := Geo.dim(PLASTER, 0.2)
	var a := a0 + r(0.0, w0 / r0)
	while a < a1:
		var w := w0 / r0 * r(0.75, 1.25)
		var d := r(0.0, depth)
		var c: Color = col.call(a + w / 2.0, (y0 + y1) / 2.0)
		g.quad(_ring_pt(a, r0 - 0.06, y0), _ring_pt(a + w, r0 - 0.06, y0), _ring_pt(a + w, r1 - 0.06, y1), _ring_pt(a, r1 - 0.06, y1), back)
		var e := 0.018 / r0
		g.quad(_ring_pt(a + e, r0 + d, y0 + 0.018), _ring_pt(a + w - e, r0 + d, y0 + 0.018), _ring_pt(a + w - e, r1 + d, y1 - 0.018), _ring_pt(a + e, r1 + d, y1 - 0.018), c)
		a += w


## 灯台。岩の上の石の根もと、赤い帯の入った白い胴、張り出しと、その奥に灯室
func _tower() -> void:
	var top: float = Light.TOP
	var R: float = Light.TOWER_R
	var g := _g(tower, 0, 0)
	# 根もと
	var stone := func(a: float, y: float) -> Color: return _stone_col(a * 5.0, y - 0.7, a * 3.0, 0.95)
	var y := -1.6
	while y < 2.9:
		_course(y, y + 0.62, Light.FOOT_R + 0.12, Light.FOOT_R + 0.05, 1.15, stone, 0.09)
		y += 0.62
	_course(y, y + 0.3, Light.FOOT_R + 0.3, Light.FOOT_R + 0.3, 1.4, func(_a, _y): return Geo.dim(STONE, r(1.0, 1.2)))
	_shelf(Light.FOOT_R + 0.3, 5.3, y + 0.3, Geo.dim(STONE, 1.0))
	# 胴: 白い漆喰と、赤い帯が2本
	y += 0.3
	var wall := func(a: float, yy: float) -> Color:
		var red := (yy > 8.6 and yy < 12.9) or (yy > 17.2 and yy < 21.0)
		var c := Geo.dim(RED if red else PLASTER, (1.25 if red else 1.38) * r(0.92, 1.06) * (0.86 + 0.26 * wn(a * 4.0, yy * 0.5, 0.8)))
		# 潮と雨の筋
		var stain := smoothstep(0.62, 0.9, wn(a * 11.0, yy * 0.12, 0.9)) * 0.45 + (1.0 - smoothstep(2.8, 6.5, yy + (wn(a * 6.0, yy, 0.9) - 0.5) * 2.5)) * 0.55
		return c.lerp(Color(0.17, 0.20, 0.18, 0), stain)
	while y < 24.4:
		_course(y, y + 0.58, _girth(y), _girth(y + 0.58), 1.0, wall, 0.035)
		y += 0.58
	# 張り出しを支える持ち送り
	var flare := [[y, Light.NECK_R], [25.6, 4.35], [26.6, 5.1], [27.3, 5.95], [27.6, R + 0.02], [top + 0.02, R + 0.02]]
	for k in flare.size() - 1:
		var dark := 0.62 if k in [1, 2, 3] else 0.95
		_course(flare[k][0], flare[k + 1][0], flare[k][1], flare[k + 1][1], 1.05, func(_a, _y): return Geo.dim(STONE, r(0.85, 1.05) * dark), 0.03)
	for k in 13:
		var a := PI / 4 + deg_to_rad(-96.0 + k * 16.0)
		var m := Geo.at(Light.TOWER.x, 0, Light.TOWER.y, a)
		g.box(m * Geo.at(0, 26.55, 4.95, 0, 0.62), Vector3(0.34, 2.1, 0.5), Geo.dim(STONE, 0.9))
	# 窓。灯りのともった小さな窓が、螺旋の階段に沿ってのぼる
	for k in 7:
		var yy := 5.4 + k * 2.75
		var a := PI / 4 + deg_to_rad([34.0, 2.0, -36.0, 30.0, -4.0, -38.0, 14.0][k])
		var m := Geo.at(Light.TOWER.x, yy, Light.TOWER.y, a) * Geo.at(0, 0, _girth(yy + 0.5))
		g.box(m * Geo.at(0, 0.5, 0.0), Vector3(0.86, 1.3, 0.22), Geo.dim(STONE, 0.85))
		g.box(m * Geo.at(0, 0.5, 0.05), Vector3(0.5, 0.94, 0.18), Color(1.0, 0.60, 0.24, 0.85))
		g.box(m * Geo.at(0, 0.5, 0.13), Vector3(0.06, 0.94, 0.06), WOOD_DARK)
		g.box(m * Geo.at(0, 0.55, 0.13), Vector3(0.5, 0.06, 0.06), WOOD_DARK)
		g.box(m * Geo.at(0, -0.2, 0.08), Vector3(1.0, 0.13, 0.3), Geo.dim(STONE, 1.1))
	_porch()
	_gallery(top, R)
	_lamp_room()


## 輪の形の平らな棚
func _shelf(r0: float, r1: float, y: float, c: Color) -> void:
	var g := _g(tower, 0, 0)
	for i in 40:
		var b0 := TAU * i / 40
		var b1 := TAU * (i + 1) / 40
		g.quad(_ring_pt(b0, r0, y), _ring_pt(b1, r0, y), _ring_pt(b1, r1, y), _ring_pt(b0, r1, y), c)


## 扉のひさし。石の柱と切妻、奥に灯りのもれる入口（格子は歩く画面の側で作る）
func _porch() -> void:
	var g := _g(tower, 0, 0)
	var m := Geo.at(Light.TOWER.x, 1.5, Light.TOWER.y, PI / 4)
	var z1: float = Light.PORCH
	var z0 := 5.6
	for d in [-1, 1]:
		var y := 0.0
		while y < 3.2:
			g.box(m * Geo.at(d * 1.8, y + 0.26, (z0 + z1) / 2.0), Vector3(0.86 + r(-0.02, 0.03), 0.5, z1 - z0 + r(-0.02, 0.03)), _stone_col(d * 2.0, y + 0.6, y, 1.05))
			y += 0.52
	# 上の壁と切妻
	g.box(m * Geo.at(0, 3.45, (z0 + z1) / 2.0), Vector3(4.5, 0.7, z1 - z0 + 0.06), Geo.dim(STONE, 1.05))
	g.box(m * Geo.at(0, 4.0, (z0 + z1) / 2.0), Vector3(4.9, 0.36, z1 - z0 + 0.3), Geo.dim(STONE, 1.2))
	var f := z1 + 0.05
	g.tri(m * Vector3(-2.3, 4.15, f), m * Vector3(2.3, 4.15, f), m * Vector3(0, 5.7, f), Geo.dim(PLASTER, 0.95))
	for d in [-1, 1]:
		var e := [Vector3(d * 2.6, 4.05, f + 0.22), Vector3(d * 2.6, 4.05, z0 - 0.6), Vector3(0, 5.95, z0 - 0.6), Vector3(0, 5.95, f + 0.22)]
		var c := Color(0.20, 0.215, 0.235, 0)
		if d == 1:
			g.quad(m * e[0], m * e[1], m * e[2], m * e[3], c)
		else:
			g.quad(m * e[3], m * e[2], m * e[1], m * e[0], c)
		g.rod(m * e[0], m * e[3], 0.13, Geo.dim(STONE, 1.1), 5)
	# 奥の入口: 暗がりに、上へ続く石段が灯りに浮かぶ
	g.box(m * Geo.at(0, 1.6, z0 + 0.1), Vector3(2.9, 3.2, 0.1), Color(0.10, 0.06, 0.035, 0.25))
	for k in 6:
		g.box(m * Geo.at(0.1 + k * 0.14, 0.13 + k * 0.3, z0 + 1.0 - k * 0.15), Vector3(2.2 - k * 0.28, 0.28, 0.5), Color(0.42, 0.27, 0.15, 0.10 + k * 0.03))
	g.box(m * Geo.at(0, 0.03, z1 + 0.35), Vector3(3.4, 0.1, 0.9), Geo.dim(STONE, 1.1))
	for d in [-1, 1]:
		Shapes.lantern(g, m * Geo.at(d * 1.8, 2.0, z1 + 0.3))
		g.rod(m * Vector3(d * 1.8, 2.5, z1), m * Vector3(d * 1.8, 2.5, z1 + 0.34), 0.035, IRON)


## 張り出しの床、縁の石、鉄の柵、下りの石段の口
func _gallery(top: float, R: float) -> void:
	var g := _g(tower, 0, 0)
	var f := _g(tower_floor, 0, 0)
	var n := 48
	for k in 4:
		_shelf((R - 0.1) * (4 - k) / 4.0, (R - 0.1) * (3 - k) / 4.0, top - 0.06, Geo.dim(PAVE, 0.8))
	for i in n:
		var b0 := TAU * i / n
		var b1 := TAU * (i + 1) / n
		var c := _stone_col(i, 2.0, i * 0.7, 1.15)
		g.quad(_ring_pt(b0, R + 0.16, top - 0.22), _ring_pt(b1, R + 0.16, top - 0.22), _ring_pt(b1, R + 0.16, top + 0.16), _ring_pt(b0, R + 0.16, top + 0.16), c)
		g.quad(_ring_pt(b0, R + 0.16, top + 0.16), _ring_pt(b1, R + 0.16, top + 0.16), _ring_pt(b1, R - 0.3, top + 0.16), _ring_pt(b0, R - 0.3, top + 0.16), Geo.dim(c, 1.1))
		g.quad(_ring_pt(b1, R - 0.3, top - 0.02), _ring_pt(b0, R - 0.3, top - 0.02), _ring_pt(b0, R - 0.3, top + 0.16), _ring_pt(b1, R - 0.3, top + 0.16), Geo.dim(c, 0.7))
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
	var m := 32
	for i in m:
		var p0 := _ring_pt(TAU * i / m, R - 0.06, top + 0.12)
		var p1 := _ring_pt(TAU * (i + 1) / m, R - 0.06, top + 0.12)
		for t in 3:
			var q := p0.lerp(p1, t / 3.0)
			g.rod(q, q + Vector3(0, 0.75, 0), 0.03 if t else 0.055, IRON, 4)
		for yy in [0.4, 0.75]:
			g.rod(p0 + Vector3(0, yy, 0), p1 + Vector3(0, yy, 0), 0.045 if yy > 0.5 else 0.025, IRON, 4)
	# 上がってきた石段の口
	var b := Geo.at(Light.TOWER.x, top, Light.TOWER.y, PI / 4)
	g.box(b * Geo.at(0, 0.02, 5.35), Vector3(1.7, 0.05, 1.0), Color(0.03, 0.025, 0.02, 0.0))
	for k in 3:
		g.box(b * Geo.at(0, 0.05, 5.05 + k * 0.27), Vector3(1.4, 0.02, 0.2), Color(0.42, 0.26, 0.14, 0.16 - k * 0.05))
	for d in [-1, 1]:
		g.box(b * Geo.at(d * 0.92, 0.12, 5.35), Vector3(0.16, 0.24, 1.15), Geo.dim(STONE, 1.05))
	# わきのランタン
	for d in [-1, 1]:
		var q := b * Geo.at(d * 5.3, 0, 0.8)
		g.cyl(q, 0.12, 0.09, 0.14, 6, IRON)
		g.rod(q * Vector3(0, 0.1, 0), q * Vector3(0, 1.75, 0), 0.04, IRON, 5)
		Shapes.lantern(g, q * Geo.at(0, 1.25, 0.12))


## 灯室: 大きなレンズを、鉄の骨と割れ残った硝子、銅の丸屋根でおおう
func _lamp_room() -> void:
	var g := _g(tower, 0, 0)
	var top: float = Light.TOP
	var b := Geo.at(Light.LENS.x, top, Light.LENS.y, PI / 4)
	var R := 2.15
	g.cyl(b, R + 0.25, R + 0.2, 0.45, 16, Geo.dim(STONE, 1.0))
	g.cyl(b * Geo.at(0, 0.45, 0), 1.0, 0.8, 0.5, 12, Geo.dim(BRASS, 0.8))
	for k in 9:
		var t := (k - 4) / 4.0
		var rad := 1.25 - 0.42 * t * t
		g.lathe(b * Geo.at(0, 1.0 + k * 0.27, 0), [Vector2(rad - 0.08, 0.0), Vector2(rad + 0.1, 0.12), Vector2(rad - 0.08, 0.25)], 14, Color(1.0, 0.90, 0.66, 0.9 - absf(t) * 0.35))
	var n := 10
	for k in n:
		var a := TAU * (k + 0.5) / n
		var c := TAU * (k + 1.5) / n
		var p0 := Vector3(sin(a) * R, 0.45, cos(a) * R)
		var p1 := Vector3(sin(c) * R, 0.45, cos(c) * R)
		g.rod(b * p0, b * (p0 + Vector3(0, 3.3, 0)), 0.07, IRON, 5)
		for yy in [1.65, 3.3]:
			g.rod(b * (p0 + Vector3(0, yy, 0)), b * (p1 + Vector3(0, yy, 0)), 0.05, IRON, 4)
		if k % 3 != 1:
			var cut := r(0.3, 0.7)
			g.tri(b * (p0 + Vector3(0, 0.05, 0)), b * (p1 + Vector3(0, 0.05, 0)), b * (p0 + Vector3(0, cut, 0)), GLASS)
			g.tri(b * (p1 + Vector3(0, 3.25, 0)), b * (p0 + Vector3(0, 3.25, 0)), b * (p1 + Vector3(0, 3.25 - cut, 0)), GLASS)
	var copper := Color(0.16, 0.30, 0.27, 0)
	g.lathe(b * Geo.at(0, 3.72, 0), [Vector2(R + 0.35, 0.0), Vector2(R + 0.35, 0.16), Vector2(R * 0.92, 0.75), Vector2(R * 0.6, 1.3), Vector2(0.28, 1.65), Vector2(0.2, 1.95), Vector2(0, 1.98)], 14, copper, Geo.dim(copper, 0.8))
	g.ball(b * Geo.at(0, 5.85, 0), Vector3(0.22, 0.22, 0.22), 8, BRASS)
	g.rod(b * Vector3(0, 5.9, 0), b * Vector3(0, 7.2, 0), 0.05, IRON)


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


func _litter() -> void:
	for t in 520:
		var x := r(18, 43)
		var z := r(10, 56)
		var cell := L.at(roundi(x), roundi(z))
		if cell != Layout.FLOOR or L.on_ramp(Vector2(x, z)) or L.zone(Vector2(x, z)) != 0:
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
			if Vector2(px, pz).distance_to(Light.TOWER) < Light.FOOT_R:
				c.a = 0.0
			lm.set_pixel(x, z, c)
	return out
