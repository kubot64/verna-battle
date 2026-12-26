extends "res://tools/walk_build.gd"
## 港の地下倉庫の置き物


# --- 置き物 ----------------------------------------------------------------

func _prop(p: Dictionary) -> void:
	var x: float = p["x"]
	var z: float = p["z"]
	var a: float = p["a"]
	var g := _g(solids, x, z)
	var b := Geo.at(x, 0, z, a)
	if _common(p, g, b):
		return
	match p["kind"]:
		"sacks":
			for q in [[-0.38, 0.0, 0.1, 0.0], [0.3, 0.05, -0.3, 0.0], [-0.02, -0.02, 0.5, 0.3]]:
				var m: Transform3D = b * Geo.at(q[0], 0.17 + q[3], q[1], q[2])
				var c := Geo.dim(SACK, r(0.8, 1.1))
				g.ball(m, Vector3(0.36, 0.19, 0.25), 8, c)
				g.ball(m * Geo.at(0.36, 0.03, 0), Vector3(0.09, 0.08, 0.08), 5, Geo.dim(c, 0.8))
		"net":
			_net(g, b)
		"planks":
			for k in 3:
				g.box(b * Geo.at(k * 0.16 - 0.2, 0.03 + (0.05 if k == 1 else 0.0), r(-0.1, 0.1), r(-0.25, 0.25)), Vector3(0.14, 0.04, r(1.0, 1.5)), Geo.dim(WOOD, r(0.6, 0.95)))
		"bollard":
			g.cyl(b, 0.16, 0.13, 0.4, 8, IRON)
			g.cyl(b * Geo.at(0, 0.38, 0), 0.2, 0.17, 0.1, 8, Geo.dim(IRON, 1.3))
			g.torus(b * Geo.at(0, 0.16, 0), 0.18, 0.04, 8, 4, ROPE)
			g.torus(b * Geo.at(0, 0.24, 0), 0.17, 0.04, 8, 4, Geo.dim(ROPE, 0.85))
		"boat":
			_boat(g, Geo.at(x, L.water_y, z, a), p["sail"])
		"hoist":
			_hoist(g, b)
		"shelf":
			_shelf(g, b)
		"flag":
			_flag(g, b, 0.95, 1.75)
		"sail":
			_big_sail(g, b)
		"table":
			g.cyl(b * Geo.at(0, 0.62, 0), 0.56, 0.56, 0.07, 10, WOOD)
			g.cyl(b, 0.3, 0.24, 0.62, 8, WOOD_DARK)
			for q in [[0.25, 0.2, 0.3], [-0.05, -0.3, 1.0], [0.12, 0.32, -0.4]]:
				g.box(b * Geo.at(q[0], 0.7, q[1], q[2]), Vector3(0.14, 0.012, 0.2), Color(0.72, 0.68, 0.56, 0))
			g.cyl(b * Geo.at(-0.3, 0.69, 0.18), 0.06, 0.07, 0.15, 6, IRON)
			for k in 3:
				g.cyl(b * Geo.at(cos(k * 2.2) * 0.95, 0, sin(k * 2.2) * 0.95), 0.2, 0.2, 0.4, 8, Geo.dim(WOOD, 0.8))
			Shapes.lantern(g, b * Geo.at(0, 0.69, 0))
		"chest":
			g.box(b * Geo.at(0, 0.2, 0), Vector3(0.82, 0.4, 0.52), WOOD)
			g.box(b * Geo.at(0, 0.5, -0.3, 0, -0.9), Vector3(0.84, 0.12, 0.5), Geo.dim(WOOD, 1.1))
			for d in [-0.3, 0.3]:
				g.box(b * Geo.at(d, 0.2, 0), Vector3(0.07, 0.42, 0.55), IRON)
			for k in 26:
				g.box(b * Geo.at(r(-0.34, 0.34), 0.41 + r(0, 0.07), r(-0.2, 0.2), r(0, 3), r(-0.4, 0.4)), Vector3(0.09, 0.02, 0.09), Geo.dim(GOLD, r(0.7, 1.15)))


func _net(g: Geo, b: Transform3D) -> void:
	# 壁に掛けた網。両端を釘で留め、まんなかが垂れる
	var n := 9
	var m := 7
	var p := func(i: int, j: int) -> Vector3:
		var u := float(i) / n - 0.5
		var v := float(j) / m
		var sag := (0.25 - u * u) * 1.1
		return b * Vector3(u * 2.0 * (1.0 - v * 0.18), 2.35 - sag * (1.0 - v * 0.3) - v * 1.25, 0.12 + sin(v * PI) * 0.1 + 0.03 * sin(i * 2.0 + j))
	for i in n + 1:
		for j in m + 1:
			if i < n and j < m:
				g.rod(p.call(i, j), p.call(i + 1, j + 1), 0.012, Geo.dim(ROPE, 0.8), 3)
				g.rod(p.call(i + 1, j), p.call(i, j + 1), 0.012, Geo.dim(ROPE, 0.8), 3)
			if i < n and j == 0:
				g.rod(p.call(i, 0), p.call(i + 1, 0), 0.03, ROPE)
	for k in 4:
		g.ball(Geo.at(0, 0, 0) * Transform3D(Basis(), p.call(1 + k * 2, m) + Vector3(0, -0.03, 0)), Vector3(0.09, 0.08, 0.08), 6, Color(0.52, 0.2, 0.12, 0))


func _boat(g: Geo, b: Transform3D, sail: bool) -> void:
	# 舟の形: 前後がすぼむ輪切りをつなぐ
	var n := 9
	var ring := func(k: int) -> Array:
		var t := float(k) / n * 2.0 - 1.0
		var w := 0.62 * pow(maxf(1.0 - pow(absf(t), 2.6), 0.0), 0.6) + 0.03
		var y := 0.32 + 0.22 * t * t
		return [Vector3(-w, y, t * 1.55), Vector3(-w * 0.7, -0.12, t * 1.42), Vector3(w * 0.7, -0.12, t * 1.42), Vector3(w, y, t * 1.55)]
	var c := Geo.dim(WOOD if not sail else WOOD_DARK, 0.95)
	for k in n:
		var q0: Array = ring.call(k)
		var q1: Array = ring.call(k + 1)
		var cc := Geo.dim(c, 1.0 if k % 2 else 0.88)
		for i in 3:
			g.quad(b * q0[i], b * q1[i], b * q1[i + 1], b * q0[i + 1], Geo.dim(cc, 0.7))
			g.quad(b * q0[i + 1], b * q1[i + 1], b * q1[i], b * q0[i], cc)
		for i in [0, 3]:
			g.rod(b * q0[i], b * q1[i], 0.045, Geo.dim(c, 1.25))
	for t in [-0.6, 0.45]:
		g.box(b * Geo.at(0, 0.2, t), Vector3(1.0, 0.05, 0.24), Geo.dim(WOOD, 1.05))
	if sail:
		g.cyl(b * Geo.at(0, 0, -0.15), 0.06, 0.045, 2.5, 6, WOOD_DARK)
		g.rod(b * Vector3(0, 2.2, -0.15), b * Vector3(0, 2.0, 1.2), 0.035, WOOD)
		# たたんだ黒い帆
		for k in 7:
			g.ball(b * Geo.at(0, 2.08 - k * 0.026, -0.02 + k * 0.19), Vector3(0.1, 0.11 + 0.02 * (k % 2), 0.13), 6, Geo.dim(BLACK, 1.5))
		crate(g, b * Geo.at(0, -0.02, 0.95, 0.2), 0.5, true)
	else:
		g.rod(b * Vector3(-0.3, 0.3, -1.0), b * Vector3(0.25, 0.42, 1.0), 0.03, WOOD)
		g.box(b * Geo.at(-0.34, 0.29, -1.12, 0.27), Vector3(0.17, 0.03, 0.42), WOOD)
		g.rod(b * Vector3(-0.55, 0.42, 1.0), Vector3(34.3, 0.2, 57.2), 0.022, ROPE)


## 荷揚げの起重機。腕が水路の上へ伸び、網に入れた木箱を吊る
func _hoist(g: Geo, b: Transform3D) -> void:
	g.box(b * Geo.at(0, 0.1, 0), Vector3(0.7, 0.2, 0.7), Geo.dim(STONE, 0.75))
	g.box(b * Geo.at(0, 1.5, 0), Vector3(0.24, 2.8, 0.24), WOOD)
	g.box(b * Geo.at(0, 2.75, 0.75), Vector3(0.18, 0.2, 2.3), WOOD)
	g.rod(b * Vector3(0, 1.7, 0.1), b * Vector3(0, 2.68, 1.0), 0.07, WOOD_DARK)
	g.torus(b * Geo.at(0, 2.6, 1.7, 0, 0, PI / 2), 0.12, 0.04, 8, 4, IRON)
	g.rod(b * Vector3(0, 2.5, 1.75), b * Vector3(0, 1.75, 1.75), 0.022, ROPE)
	g.cyl(b * Geo.at(0, 0.75, -0.2, 0, 0, PI / 2) * Geo.at(0, -0.25, 0), 0.13, 0.13, 0.5, 8, ROPE)
	var m := b * Geo.at(0, 0.85, 1.75, 0.5)
	crate(g, m, 0.62, false)
	for d in [[-1, -1], [1, -1], [1, 1], [-1, 1]]:
		g.rod(m * Vector3(d[0] * 0.33, 0.62, d[1] * 0.33), b * Vector3(0, 1.75, 1.75), 0.018, ROPE)
		g.rod(m * Vector3(d[0] * 0.33, 0.62, d[1] * 0.33), m * Vector3(d[0] * 0.33, 0.0, d[1] * 0.33), 0.018, ROPE)


func _shelf(g: Geo, b: Transform3D) -> void:
	for d in [-1.4, 0.0, 1.4]:
		for e in [-0.32, 0.32]:
			g.box(b * Geo.at(d, 1.1, e), Vector3(0.09, 2.2, 0.09), WOOD_DARK)
	for y in [0.18, 0.88, 1.58]:
		g.box(b * Geo.at(0, y, 0), Vector3(2.95, 0.06, 0.74), WOOD)
	for q in [[-1.0, 0.21, 0], [-0.4, 0.21, 1], [0.45, 0.21, 0], [1.05, 0.21, 2], [-1.05, 0.91, 2], [-0.45, 0.91, 3], [0.5, 0.91, 1], [1.05, 0.91, 0], [-0.9, 1.61, 1], [0.35, 1.61, 2], [0.95, 1.61, 3]]:
		var m := b * Geo.at(q[0], q[1], r(-0.04, 0.06), r(-0.2, 0.2))
		match q[2]:
			0: crate(g, m, 0.5, false)
			1: g.ball(m * Geo.at(0, 0.15, 0), Vector3(0.3, 0.17, 0.24), 7, SACK)
			2:
				for k in 3:
					var c: Color = [Color(0.16, 0.3, 0.24, 0), Color(0.3, 0.16, 0.12, 0), Color(0.2, 0.26, 0.34, 0)][k]
					g.lathe(m * Geo.at(-0.2 + k * 0.2, 0, r(-0.08, 0.08)), [Vector2(0.075, 0), Vector2(0.08, 0.22), Vector2(0.03, 0.32), Vector2(0.03, 0.4), Vector2(0, 0.4)], 6, c)
			3: g.torus(m * Geo.at(0, 0.08, 0), 0.2, 0.06, 10, 5, ROPE)


## 黒帆の旗。裾が破れ、鉤の印が白く抜けている
func _flag(g: Geo, b: Transform3D, w: float, h: float) -> void:
	g.rod(b * Vector3(-w * 0.62, 2.72, 0.13), b * Vector3(w * 0.62, 2.72, 0.13), 0.035, WOOD)
	_cloth(g, b, w, 2.72, h, 0.13, 0.22)
	Shapes.hook(g, b * Geo.at(0, 2.72 - h * 0.47, 0.215), w * 0.3, MARK)


func _cloth(g: Geo, b: Transform3D, w: float, top: float, h: float, off: float, tear: float) -> void:
	var n := int(w * 9)
	var m := 5
	var cut: Array[float] = []
	for i in n + 1:
		cut.append(h * (1.0 - (r(0.0, tear) if i % 2 else 0.0)))
	var p := func(i: int, j: int) -> Vector3:
		var u := float(i) / n - 0.5
		var v := float(j) / m
		return b * Vector3(u * w, top - v * cut[i], off + sin(i * 1.7) * 0.03 * (0.4 + v) + sin(v * PI) * 0.05)
	for i in n:
		for j in m:
			g.quad(p.call(i, j + 1), p.call(i + 1, j + 1), p.call(i + 1, j), p.call(i, j), Geo.dim(BLACK, 1.0 + 0.5 * (i % 2)))


## ねぐらの奥の壁いっぱいに張った黒い帆
func _big_sail(g: Geo, b: Transform3D) -> void:
	g.rod(b * Vector3(-3.9, 3.1, 0.22), b * Vector3(3.9, 3.1, 0.22), 0.09, WOOD, 6)
	_cloth(g, b, 7.4, 3.08, 2.75, 0.2, 0.16)
	Shapes.hook(g, b * Geo.at(0, 1.75, 0.31), 0.85, MARK)
	for d in [-3.5, -1.75, 0.0, 1.75, 3.5]:
		g.torus(b * Geo.at(d, 3.1, 0.22, 0, 0, PI / 2), 0.11, 0.03, 8, 4, ROPE)
	for d in [-1, 1]:
		g.rod(b * Vector3(d * 3.7, 3.05, 0.3), b * Vector3(d * 4.3, 1.2, 0.2), 0.025, ROPE)


## 床に散った小物
func _litter() -> void:
	for t in 170:
		var x := r(5, 37)
		var z := r(3, 59)
		if L.at(roundi(x), roundi(z)) != Layout.FLOOR or heights[int((z + 0.5) * SUB) * W * SUB + int((x + 0.5) * SUB)] > 0.0:
			continue
		var g := _g(solids, x, z)
		if t % 3 == 0:
			g.box(Geo.at(x, 0.02, z, r(0, 3)), Vector3(0.07, 0.03, r(0.2, 0.5)), Geo.dim(WOOD, r(0.6, 1.0)))
		else:
			for k in 3:
				var s := r(0.03, 0.075)
				g.ball(Geo.at(x + r(-0.2, 0.2), s * 0.4, z + r(-0.2, 0.2), r(0, 3)), Vector3(s, s * 0.7, s * 1.2), 5, _stone_col(x, 1.0, z, 0.9))


