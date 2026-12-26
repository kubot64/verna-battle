extends RefCounted
## 港の地下倉庫の間取り（scenes/walk/warehouse_layout.gd）から、立体と灯りを作る。
## tools/bake_warehouse.gd から使う。ゲームの中では動かさず、できたものだけを読み込む。

const Geo = preload("res://scenes/walk/geo.gd")
const Shapes = preload("res://scenes/walk/shapes.gd")
const Layout = preload("res://scenes/walk/warehouse_layout.gd")
const W := Layout.W
const H := Layout.H
const SUB := Layout.SUB
const CHUNK := 14

const WOOD := Shapes.WOOD
const WOOD_DARK := Color(0.22, 0.155, 0.105, 0)
const IRON := Color(0.17, 0.175, 0.19, 0)
const ROPE := Color(0.50, 0.40, 0.24, 0)
const STONE := Color(0.385, 0.40, 0.43, 0)
const PAVE := Color(0.36, 0.375, 0.40, 0)
const SACK := Color(0.47, 0.40, 0.28, 0)
const BLACK := Color(0.06, 0.06, 0.085, 0)
const MARK := Shapes.MARK
const GOLD := Color(0.85, 0.58, 0.16, 0)

var L: Layout
var heights: PackedFloat32Array
var rng := RandomNumberGenerator.new()
var noise := FastNoiseLite.new()
var solids: Dictionary = {}
var floors: Dictionary = {}


func _init(layout: Layout) -> void:
	L = layout
	heights = L.height_grid()
	rng.seed = 4242
	noise.seed = 7
	noise.frequency = 1.0


func wn(x: float, y: float, f: float) -> float:
	return clampf(noise.get_noise_2d(x * f, y * f) * 0.9 + 0.5, 0.0, 1.0)


func r(a: float, b: float) -> float:
	return rng.randf_range(a, b)


func _g(store: Dictionary, x: float, z: float) -> Geo:
	var key := Vector2i(int(x) / CHUNK, int(z) / CHUNK)
	if not store.has(key):
		store[key] = Geo.new()
	return store[key]


func build() -> void:
	_stone()
	_water_edges()
	for p in L.props:
		_prop(p)
	_litter()


# --- 石 ------------------------------------------------------------------

## 石の色。床に近いところは潮で濡れて、暗く苔むす
func _stone_col(x: float, y: float, z: float, k: float = 1.0) -> Color:
	var b := k * r(0.76, 1.12) * (0.82 + 0.36 * wn(x + y * 0.7, z + y * 0.4, 0.3))
	var tide := 1.0 - smoothstep(0.35, 0.95, y + (wn(x, z, 0.8) - 0.5) * 0.5)
	var moss := tide * smoothstep(0.35, 0.7, wn(x + 9.0, z + y, 0.55))
	var c := Color(STONE.r * b, STONE.g * b, STONE.b * b, 0)
	c = c.lerp(Color(c.r * 0.55, c.g * 0.62, c.b * 0.66, 0), tide)
	return c.lerp(Color(0.12, 0.19, 0.105, 0), moss * 0.75)


## 切り石を積んだ壁の面。horizontal なら南向き（z = line）、でなければ東向き（x = line）
func _face(horizontal: bool, line: float, s: float, e: float, y0: float, y1: float) -> void:
	var dark := Geo.dim(STONE, 0.18)
	var mid := (s + e) * 0.5
	var g := _g(solids, mid if horizontal else line, line if horizontal else mid)
	if horizontal:
		g.quad(Vector3(s, y0, line), Vector3(e, y0, line), Vector3(e, y1, line), Vector3(s, y1, line), dark)
	else:
		g.quad(Vector3(line, y0, e), Vector3(line, y0, s), Vector3(line, y1, s), Vector3(line, y1, e), dark)
	var y := y0
	while y < y1 - 0.05:
		var ch := r(0.40, 0.56)
		if y + ch > y1 - 0.2:
			ch = y1 - y
		var q := s
		while q < e - 0.02:
			var w := r(0.6, 1.3)
			if q + w > e - 0.32:
				w = e - q
			var d := 0.008 if rng.randf() < 0.05 else r(0.03, 0.105)
			var gap := 0.018
			var c := _stone_col(q if horizontal else line, y, line if horizontal else q)
			var a := Vector3(q + gap, y + gap, line - 0.06) if horizontal else Vector3(line - 0.06, y + gap, q + gap)
			var b := Vector3(q + w - gap, y + ch - gap, line + d) if horizontal else Vector3(line + d, y + ch - gap, q + w - gap)
			_block(g, a, b, c, 0.014)
			q += w
		y += ch


## 見える3つの面（南・東・上）だけの石
func _block(g: Geo, a: Vector3, b: Vector3, c: Color, j: float, only_top: bool = false) -> void:
	var o := func() -> float: return r(-j, j)
	var p := [Vector3(a.x, a.y, b.z), Vector3(b.x + o.call(), a.y, b.z + o.call()), Vector3(b.x + o.call(), b.y + o.call(), b.z + o.call()),
		Vector3(a.x + o.call(), b.y + o.call(), b.z + o.call()), Vector3(b.x + o.call(), a.y, a.z), Vector3(b.x + o.call(), b.y + o.call(), a.z), Vector3(a.x, b.y + o.call(), a.z)]
	if not only_top:
		g.quad(p[0], p[1], p[2], p[3], c)
		g.quad(p[1], p[4], p[5], p[2], c)
	g.quad(p[3], p[2], p[5], p[6], Geo.dim(c, 1.08))


func _is_wall(x: int, z: int) -> bool:
	return L.at(x, z) == Layout.VOID and L.wall_at(x, z) > 0.0


func _base(x: int, z: int) -> float:
	return -1.0 if L.at(x, z) == Layout.WATER or L.at(x, z) == Layout.BRIDGE else 0.0


func _stone() -> void:
	for z in H:
		var s := -1
		var sh := 0.0
		var sb := 0.0
		for x in W + 1:
			var h := L.wall_at(x, z)
			var on := x < W and _is_wall(x, z) and L.wall_at(x, z + 1) < h - 0.1
			if on and s >= 0 and is_equal_approx(sh, h) and is_equal_approx(sb, _base(x, z + 1)):
				continue
			if s >= 0:
				_face(true, z + 0.5, s - 0.5, x - 0.5, sb if sb < 0.0 else L.wall_at(s, z + 1), sh)
				s = -1
			if on:
				s = x
				sh = h
				sb = _base(x, z + 1)
	for x in W:
		var s := -1
		var sh := 0.0
		var sb := 0.0
		for z in H + 1:
			var h := L.wall_at(x, z)
			var on := z < H and _is_wall(x, z) and L.wall_at(x + 1, z) < h - 0.1
			if on and s >= 0 and is_equal_approx(sh, h) and is_equal_approx(sb, _base(x + 1, z)):
				continue
			if s >= 0:
				_face(false, x + 0.5, s - 0.5, z - 0.5, sb if sb < 0.0 else L.wall_at(x + 1, s), sh)
				s = -1
			if on:
				s = z
				sh = h
				sb = _base(x + 1, z)
	for z in H:
		for x in W:
			if _is_wall(x, z):
				_cap(x, z)
			elif L.at(x, z) == Layout.VOID:
				_rock(x, z)
			elif L.at(x, z) == Layout.FLOOR:
				_floor(x, z)


func _cap(x: int, z: int) -> void:
	var h := L.wall_at(x, z)
	var g := _g(solids, x, z)
	g.quad(Vector3(x - 0.5, h - 0.03, z + 0.5), Vector3(x + 0.5, h - 0.03, z + 0.5), Vector3(x + 0.5, h - 0.03, z - 0.5), Vector3(x - 0.5, h - 0.03, z - 0.5), Geo.dim(STONE, 0.18))
	for u in 2:
		for v in 2:
			var a := Vector3(x - 0.5 + u * 0.5 + 0.015, h - 0.05, z - 0.5 + v * 0.5 + 0.015)
			var b := Vector3(x - 0.5 + (u + 1) * 0.5 - 0.015, h + r(0, 0.07), z - 0.5 + (v + 1) * 0.5 - 0.015)
			_block(g, a, b, _stone_col(x + u, maxf(h, 0.7), z + v, 0.7 if h > 1.0 else 0.88), 0.012, true)


## 部屋の外の岩。暗がりへ消える
func _rock(x: int, z: int) -> void:
	var d := 9.0
	for a in range(-4, 5):
		for b in range(-4, 5):
			if L.at(x + a, z + b) != Layout.VOID:
				d = minf(d, Vector2(a, b).length())
	if d > 4.3:
		return
	var k := smoothstep(4.4, 1.2, d) * 0.5
	var g := _g(solids, x, z)
	var y := func(u: float, v: float) -> float: return 0.24 + wn(u, v, 0.9) * 0.34
	for u in 2:
		for v in 2:
			var X := x - 0.5 + u * 0.5
			var Z := z - 0.5 + v * 0.5
			var c := Geo.dim(STONE, k * (0.6 + 0.6 * wn(X, Z, 1.7)))
			g.quad(Vector3(X, y.call(X, Z + 0.5), Z + 0.5), Vector3(X + 0.5, y.call(X + 0.5, Z + 0.5), Z + 0.5), Vector3(X + 0.5, y.call(X + 0.5, Z), Z), Vector3(X, y.call(X, Z), Z), c)


func _floor_col(px: float, pz: float, x: int, z: int) -> Color:
	# 壁ぎわほど暗く、ところどころ苔
	var o := 1.0
	for d in [[1, 0], [-1, 0], [0, 1], [0, -1]]:
		if _is_wall(x + d[0], z + d[1]):
			var dist: float = 0.5 - (px - x) * d[0] if d[0] != 0 else 0.5 - (pz - z) * d[1]
			o = minf(o, 0.52 + dist * 0.9)
	var m := smoothstep(0.55, 0.85, wn(px, pz, 0.42)) * 0.7
	var b := o * (0.76 + 0.46 * wn(px + 40.0, pz, 0.23))
	return Color(lerpf(PAVE.r, 0.15, m) * b, lerpf(PAVE.g, 0.21, m) * b, lerpf(PAVE.b, 0.13, m) * b, 0)


func _floor(x: int, z: int) -> void:
	var g := _g(floors, x, z)
	for u in 2:
		for v in 2:
			var X := x - 0.5 + u * 0.5
			var Z := z - 0.5 + v * 0.5
			var q := [Vector2(X, Z + 0.5), Vector2(X + 0.5, Z + 0.5), Vector2(X + 0.5, Z), Vector2(X, Z)]
			for i in [0, 2, 1, 0, 3, 2]:
				g.verts.append(Vector3(q[i].x, 0, q[i].y))
				g.norms.append(Vector3.UP)
				g.cols.append(_floor_col(q[i].x, q[i].y, x, z))


## 水路の縁石と、水へ落ちる石積み
func _water_edges() -> void:
	for z in H:
		var s := -1
		for x in W + 1:
			var on := x < W and L.at(x, z) == Layout.FLOOR and (L.at(x, z + 1) == Layout.WATER or L.at(x, z + 1) == Layout.BRIDGE)
			if on and s < 0:
				s = x
			elif not on and s >= 0:
				_face(true, z + 0.5, s - 0.5, x - 0.5, -1.0, -0.06)
				s = -1
	for x in W:
		var s := -1
		for z in H + 1:
			var on := z < H and L.at(x, z) == Layout.FLOOR and (L.at(x + 1, z) == Layout.WATER or L.at(x + 1, z) == Layout.BRIDGE)
			if on and s < 0:
				s = z
			elif not on and s >= 0:
				_face(false, x + 0.5, s - 0.5, z - 0.5, -1.0, -0.06)
				s = -1
	for z in H:
		for x in W:
			if L.at(x, z) != Layout.FLOOR:
				continue
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				if L.at(x + d.x, z + d.y) != Layout.WATER:
					continue
				for k in 2:
					var t := -0.25 + k * 0.5
					var c := _stone_col(x, 0.6, z, 1.15)
					var p := Vector3(x + d.x * 0.37 + (t if d.x == 0 else 0.0), -0.02, z + d.y * 0.37 + (t if d.y == 0 else 0.0))
					var size := Vector3(0.47 if d.x == 0 else 0.3, 0.16 + r(0, 0.03), 0.47 if d.y == 0 else 0.3)
					_g(solids, x, z).box(Geo.at(p.x, p.y, p.z, r(-0.02, 0.02)), size, c)
	# 橋
	for z in H:
		for x in W:
			if L.at(x, z) != Layout.BRIDGE:
				continue
			var g := _g(solids, x, z)
			for k in 4:
				g.box(Geo.at(x, 0.0 + r(-0.012, 0.012), z - 0.375 + k * 0.25, r(-0.025, 0.025)), Vector3(1.02, 0.07, 0.225), Geo.dim(WOOD, r(0.72, 1.12)))
			for d in [-1, 1]:
				if L.at(x + d, z) == Layout.WATER:
					g.box(Geo.at(x + d * 0.46, 0.07, z), Vector3(0.12, 0.12, 1.02), WOOD_DARK)
					g.cyl(Geo.at(x + d * 0.46, -0.9, z), 0.09, 0.08, 1.45, 6, WOOD_DARK)
					if L.at(x + d, z + 1) == Layout.WATER and L.at(x, z + 1) == Layout.BRIDGE:
						var a := Vector3(x + d * 0.46, 0.45, z)
						g.rod(a, a + Vector3(0, -0.12, 0.5), 0.025, ROPE)
						g.rod(a + Vector3(0, -0.12, 0.5), a + Vector3(0, 0, 1), 0.025, ROPE)


# --- 置き物 ----------------------------------------------------------------

func _prop(p: Dictionary) -> void:
	var x: float = p["x"]
	var z: float = p["z"]
	var a: float = p["a"]
	var g := _g(solids, x, z)
	var b := Geo.at(x, 0, z, a)
	match p["kind"]:
		"crates":
			var y := 0.0
			for k in int(p["n"]):
				var s := r(0.8, 0.86) - k * 0.03
				crate(g, Geo.at(x + r(-0.03, 0.03), y, z + r(-0.03, 0.03), a + (r(-0.12, 0.12) if k else 0.0)), s, p["mark"] and k == int(p["n"]) - 1)
				y += s
		"barrel":
			barrel(g, b * Geo.at(0, 0.36, -0.42, 0, PI / 2) if p["lying"] else b)
		"sacks":
			for q in [[-0.38, 0.0, 0.1, 0.0], [0.3, 0.05, -0.3, 0.0], [-0.02, -0.02, 0.5, 0.3]]:
				var m: Transform3D = b * Geo.at(q[0], 0.17 + q[3], q[1], q[2])
				var c := Geo.dim(SACK, r(0.8, 1.1))
				g.ball(m, Vector3(0.36, 0.19, 0.25), 8, c)
				g.ball(m * Geo.at(0.36, 0.03, 0), Vector3(0.09, 0.08, 0.08), 5, Geo.dim(c, 0.8))
		"rope", "coil":
			for k in 3:
				g.torus(b * Geo.at(r(-0.02, 0.02), 0.05 + k * 0.08, r(-0.02, 0.02)), 0.3 - k * 0.015, 0.05, 12, 5, Geo.dim(ROPE, 1.0 - k * 0.06 if k % 2 else 0.85))
			if p["kind"] == "coil":
				var q := b * Vector3(0.3, 0.03, 0)
				for k in 6:
					var e := q + b.basis * Vector3(0.22, 0, sin(k * 1.4) * 0.18)
					g.rod(q, e, 0.035, ROPE)
					q = e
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
		"bracket":
			_bracket(g, b)
		"post":
			_post(g, b)
		"boat":
			_boat(g, Geo.at(x, Layout.WATER_Y, z, a), p["sail"])
		"hoist":
			_hoist(g, b)
		"shelf":
			_shelf(g, b)
		"flag":
			_flag(g, b, 0.95, 1.75)
		"sail":
			_big_sail(g, b)
		"gate":
			# 枠だけ。格子は動くので、歩く画面の側で作る
			for d in [-1, 1]:
				g.box(b * Geo.at(d * 1.42, 1.35, 0.75), Vector3(0.26, 2.7, 0.34), WOOD_DARK)
				g.box(b * Geo.at(d * 1.42, 0.16, 0.75), Vector3(0.36, 0.32, 0.44), Geo.dim(STONE, 0.8))
			g.box(b * Geo.at(0, 2.72, 0.75), Vector3(3.4, 0.3, 0.4), WOOD)
			g.box(b * Geo.at(0, 2.94, 0.72), Vector3(2.9, 0.14, 0.34), WOOD_DARK)
			for k in 4:
				g.box(b * Geo.at(-1.05 + k * 0.7, 2.72, 0.75), Vector3(0.07, 0.34, 0.44), IRON)
		"table":
			g.cyl(b * Geo.at(0, 0.62, 0), 0.56, 0.56, 0.07, 10, WOOD)
			g.cyl(b, 0.3, 0.24, 0.62, 8, WOOD_DARK)
			for q in [[0.25, 0.2, 0.3], [-0.05, -0.3, 1.0], [0.12, 0.32, -0.4]]:
				g.box(b * Geo.at(q[0], 0.7, q[1], q[2]), Vector3(0.14, 0.012, 0.2), Color(0.72, 0.68, 0.56, 0))
			g.cyl(b * Geo.at(-0.3, 0.69, 0.18), 0.06, 0.07, 0.15, 6, IRON)
			for k in 3:
				g.cyl(b * Geo.at(cos(k * 2.2) * 0.95, 0, sin(k * 2.2) * 0.95), 0.2, 0.2, 0.4, 8, Geo.dim(WOOD, 0.8))
			Shapes.lantern(g, b * Geo.at(0, 0.69, 0))
		"anchor":
			var m := b * Geo.at(0, 0.06, 0.42, 0, -0.28)
			g.box(m * Geo.at(0, 0.75, 0), Vector3(0.12, 1.5, 0.1), IRON)
			g.box(m * Geo.at(0, 1.32, 0), Vector3(0.7, 0.1, 0.1), WOOD_DARK)
			g.torus(m * Geo.at(0, 1.6, 0, 0, PI / 2), 0.13, 0.035, 8, 4, IRON)
			for d in [-1, 1]:
				g.box(m * Geo.at(d * 0.22, 0.1, 0, 0, 0, d * 0.45), Vector3(0.5, 0.13, 0.11), IRON)
				g.box(m * Geo.at(d * 0.45, 0.32, 0, 0, 0, d * 0.3), Vector3(0.22, 0.26, 0.07), IRON)
		"cart":
			# 荷車
			g.box(b * Geo.at(0, 0.42, 0.05), Vector3(0.72, 0.07, 1.15), WOOD)
			for d in [-1, 1]:
				g.box(b * Geo.at(d * 0.35, 0.56, 0.05), Vector3(0.05, 0.22, 1.15), Geo.dim(WOOD, 0.85))
				g.cyl(b * Geo.at(d * 0.46, 0.3, 0.15, 0, 0, PI / 2) * Geo.at(0, -0.03, 0), 0.3, 0.3, 0.06, 10, WOOD_DARK)
				g.torus(b * Geo.at(d * 0.46, 0.3, 0.15, 0, 0, PI / 2), 0.29, 0.03, 12, 4, IRON)
				g.rod(b * Vector3(d * 0.28, 0.42, -0.5), b * Vector3(d * 0.24, 0.12, -1.25), 0.03, WOOD)
			for q in [[-0.12, 0.3, 0.3], [0.14, -0.15, -0.2], [0.0, 0.1, 0.5]]:
				g.ball(b * Geo.at(q[0], 0.58 + (0.2 if q[2] == 0.5 else 0.0), q[1], q[2]), Vector3(0.24, 0.15, 0.32), 8, Geo.dim(SACK, r(0.8, 1.05)))
		"chest":
			g.box(b * Geo.at(0, 0.2, 0), Vector3(0.82, 0.4, 0.52), WOOD)
			g.box(b * Geo.at(0, 0.5, -0.3, 0, -0.9), Vector3(0.84, 0.12, 0.5), Geo.dim(WOOD, 1.1))
			for d in [-0.3, 0.3]:
				g.box(b * Geo.at(d, 0.2, 0), Vector3(0.07, 0.42, 0.55), IRON)
			for k in 26:
				g.box(b * Geo.at(r(-0.34, 0.34), 0.41 + r(0, 0.07), r(-0.2, 0.2), r(0, 3), r(-0.4, 0.4)), Vector3(0.09, 0.02, 0.09), Geo.dim(GOLD, r(0.7, 1.15)))


func crate(g: Geo, m: Transform3D, s: float, mark: bool) -> void:
	Shapes.crate(g, m, s, mark, rng)


func barrel(g: Geo, m: Transform3D) -> void:
	var c := Geo.dim(WOOD, r(0.75, 1.05))
	g.lathe(m, [Vector2(0.28, 0), Vector2(0.345, 0.2), Vector2(0.37, 0.43), Vector2(0.345, 0.66), Vector2(0.29, 0.86), Vector2(0.25, 0.86), Vector2(0.25, 0.8), Vector2(0, 0.8)], 10, c, Geo.dim(c, 0.86))
	for q in [[0.13, 0.33], [0.62, 0.36], [0.3, 0.366]]:
		g.lathe(m, [Vector2(q[1], q[0]), Vector2(q[1] + 0.012, q[0] + 0.07)], 10, IRON)


## 壁の腕木とランタン。灯りの場所は壁から0.5
func _bracket(g: Geo, b: Transform3D) -> void:
	g.box(b * Geo.at(0, 2.3, 0.09), Vector3(0.16, 0.5, 0.08), IRON)
	g.box(b * Geo.at(0, 2.45, 0.32), Vector3(0.06, 0.06, 0.46), IRON)
	g.rod(b * Vector3(0, 2.18, 0.12), b * Vector3(0, 2.42, 0.42), 0.022, IRON)
	g.rod(b * Vector3(0, 2.43, 0.5), b * Vector3(0, 2.2, 0.5), 0.012, IRON)
	Shapes.lantern(g, b * Geo.at(0, 1.78, 0.5))


func _post(g: Geo, b: Transform3D) -> void:
	g.box(b * Geo.at(0, 0.08, 0), Vector3(0.34, 0.16, 0.34), Geo.dim(STONE, 0.7))
	g.box(b * Geo.at(0, 1.2, 0), Vector3(0.13, 2.3, 0.13), WOOD)
	g.box(b * Geo.at(0, 2.26, 0.26), Vector3(0.09, 0.1, 0.62), WOOD)
	g.rod(b * Vector3(0, 1.9, 0.05), b * Vector3(0, 2.22, 0.36), 0.03, WOOD_DARK)
	g.rod(b * Vector3(0, 2.22, 0.5), b * Vector3(0, 1.98, 0.5), 0.012, IRON)
	Shapes.lantern(g, b * Geo.at(0, 1.58, 0.5))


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


# --- 灯り ------------------------------------------------------------------

func height_at(x: float, z: float) -> float:
	var ix := int((x + 0.5) * SUB)
	var iz := int((z + 0.5) * SUB)
	if ix < 0 or iz < 0 or ix >= W * SUB or iz >= H * SUB:
		return 0.0
	return heights[iz * W * SUB + ix]


## p から灯りまで、さえぎる物がなければ 1
func _open(p: Vector3, l: Vector3) -> float:
	var d := l - p
	var n := int(ceilf(Vector2(d.x, d.z).length() * SUB * 0.8))
	var v := 1.0
	for i in range(1, n):
		var q := p + d * (float(i) / n)
		var over := height_at(q.x, q.z) - q.y
		if over > 0.0:
			v = minf(v, 1.0 - smoothstep(0.0, 0.18, over))
			if v <= 0.0:
				return 0.0
	return v


## 点 p（向き n）に届く灯りの色。dir には灯りの来る向きを足し込む
func light(p: Vector3, n: Vector3, dir: Array) -> Vector3:
	var sum := Vector3.ZERO
	for l in L.lamps:
		var d := Vector3(l["x"], l["y"], l["z"]) - p
		var dist := d.length()
		var reach: float = l["r"]
		if dist > reach:
			continue
		var u := d / maxf(dist, 0.01)
		var face := 1.0 if n == Vector3.ZERO else maxf(0.12 + 0.95 * n.dot(u), 0.0)
		if face <= 0.0:
			continue
		var k := 1.0 - pow(dist / reach, 2.0)
		var e: float = l["i"] * k * k / (0.6 + dist * dist * 0.42)
		var from := p + (n if n != Vector3.ZERO else Vector3.UP) * 0.1
		# ランタンのすぐ下の台や壁の影で真っ暗にしない
		var v := _open(from, Vector3(l["x"], l["y"], l["z"]))
		e *= 0.1 + 0.9 * v
		var c: Color = l["col"]
		sum += Vector3(c.r, c.g, c.b) * e * face
		if not dir.is_empty():
			dir[0] += u * e
	return sum


static func encode(v: Vector3) -> Color:
	return Color(sqrt(clampf(v.x / 4.0, 0, 1)), sqrt(clampf(v.y / 4.0, 0, 1)), sqrt(clampf(v.z / 4.0, 0, 1)), 1)


## 立体の頂点ごとの灯り
func bake(g: Geo) -> PackedByteArray:
	var out := PackedByteArray()
	out.resize(g.verts.size() * 4)
	for i in g.verts.size():
		var c := encode(light(g.verts[i], g.norms[i], []))
		out.encode_u32(i * 4, c.to_abgr32())
	return out


## 床の灯り（rgb）と水たまり（a）、灯りの向き、影のもとの高さ
func maps() -> Dictionary:
	var w := W * SUB
	var h := H * SUB
	var lm := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var ld := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var hm := Image.create(w, h, false, Image.FORMAT_R8)
	for z in h:
		for x in w:
			var px := (x + 0.5) / SUB - 0.5
			var pz := (z + 0.5) / SUB - 0.5
			hm.set_pixel(x, z, Color(heights[z * w + x] / 4.0, 0, 0))
			var near := false
			for a in range(-1, 2):
				for b in range(-1, 2):
					near = near or L.at(roundi(px) + a, roundi(pz) + b) != Layout.VOID
			if not near:
				continue
			var dir := [Vector3(0, 0.02, 0)]
			var c := encode(light(Vector3(px, 0.05, pz), Vector3.ZERO, dir))
			# 水ぎわほど濡れている。水路から離れても、ところどころに水たまり
			var edge := 9.0
			for a in range(-2, 3):
				for b in range(-2, 3):
					var k := L.at(roundi(px) + a, roundi(pz) + b)
					if k == Layout.WATER or k == Layout.BRIDGE:
						edge = minf(edge, Vector2(maxf(absf(roundi(px) + a - px) - 0.5, 0), maxf(absf(roundi(pz) + b - pz) - 0.5, 0)).length())
			c.a = clampf(maxf(0.62 - edge * 0.16, smoothstep(0.5, 0.82, wn(px + 70, pz, 0.24)) * 0.72), 0, 1)
			lm.set_pixel(x, z, c)
			var u: Vector3 = dir[0].normalized() * 0.5 + Vector3(0.5, 0.5, 0.5)
			ld.set_pixel(x, z, Color(u.x, u.y, u.z, 1))
	return {"light": lm, "dir": ld, "height": hm}


# --- 石の模様（計算で作る） ----------------------------------------------------

func _tile_noise(n: int, sd: int) -> Callable:
	var q := RandomNumberGenerator.new()
	q.seed = sd
	var g := PackedFloat32Array()
	for i in n * n:
		g.append(q.randf())
	return func(u: float, v: float) -> float:
		u = fposmod(u, 1.0) * n
		v = fposmod(v, 1.0) * n
		var x := int(u)
		var y := int(v)
		var fx := smoothstep(0.0, 1.0, u - x)
		var fy := smoothstep(0.0, 1.0, v - y)
		x %= n
		y %= n
		return lerpf(lerpf(g[y * n + x], g[y * n + (x + 1) % n], fx), lerpf(g[(y + 1) % n * n + x], g[(y + 1) % n * n + (x + 1) % n], fx), fy)


## 4x4 ぶんの、大きさのそろわない敷石。r=明るさ g,b=傾き a=高さ
func paving() -> Image:
	var S := 256
	var q := RandomNumberGenerator.new()
	q.seed = 11
	var hh := PackedFloat32Array()
	hh.resize(S * S)
	var al := hh.duplicate()
	var n1 := _tile_noise(8, 1)
	var n2 := _tile_noise(32, 2)
	var n3 := _tile_noise(90, 3)
	var rows := [0.0, 0.24, 0.5, 0.73, 1.0]
	var slabs: Array = []
	for k in 4:
		var cuts: Array = []
		var x := q.randf_range(0, 0.2)
		var x0 := x
		while x < x0 + 1.0 - 0.16:
			cuts.append({"x": fposmod(x, 1.0), "b": q.randf_range(0.72, 1.12), "tx": q.randf_range(-0.12, 0.12), "ty": q.randf_range(-0.12, 0.12)})
			x += q.randf_range(0.22, 0.42)
		cuts.sort_custom(func(a, b): return a["x"] < b["x"])
		slabs.append(cuts)
	for y in S:
		for x in S:
			var u := fposmod(float(x) / S + (n1.call(float(x) / S, float(y) / S) - 0.5) * 0.022, 1.0)
			var v := clampf(float(y) / S + (n1.call(float(y) / S + 0.3, float(x) / S) - 0.5) * 0.022, 0.0, 0.9999)
			var k := 0
			while v > rows[k + 1]:
				k += 1
			var row: Array = slabs[k]
			var i := row.size() - 1
			for t in row.size():
				if u >= row[t]["x"]:
					i = t
			var s: Dictionary = row[i]
			var a := fposmod(u - s["x"], 1.0)
			var b := fposmod(row[(i + 1) % row.size()]["x"] - u, 1.0)
			var e := smoothstep(0.002, 0.02, minf(minf(a, b), minf(v - rows[k], rows[k + 1] - v)))
			var rough: float = (n2.call(float(x) / S, float(y) / S) - 0.5) * 0.3 + (n3.call(float(x) / S, float(y) / S) - 0.5) * 0.22
			hh[y * S + x] = e * (0.8 + s["tx"] * a * 4.0 + s["ty"] * (v - rows[k]) * 4.0) + rough * 0.5
			al[y * S + x] = (0.45 + 0.55 * e) * s["b"] * (0.9 + rough * 0.9)
	return _pack(S, hh, al, 1.5)


func grain() -> Image:
	var S := 128
	var a := _tile_noise(9, 21)
	var b := _tile_noise(24, 22)
	var c := _tile_noise(60, 23)
	var hh := PackedFloat32Array()
	hh.resize(S * S)
	var al := hh.duplicate()
	for y in S:
		for x in S:
			var u := float(x) / S
			var v := float(y) / S
			var n: float = a.call(u, v) * 0.5 + b.call(u, v) * 0.3 + c.call(u, v) * 0.2
			var p := smoothstep(0.72, 0.85, b.call(v + 0.2, u))
			hh[y * S + x] = n - p * 0.35
			al[y * S + x] = 0.62 + n * 0.72 - p * 0.22
	return _pack(S, hh, al, 2.4)


func _pack(S: int, hh: PackedFloat32Array, al: PackedFloat32Array, k: float) -> Image:
	var img := Image.create(S, S, false, Image.FORMAT_RGBA8)
	for y in S:
		for x in S:
			var dx := hh[y * S + (x + S - 1) % S] - hh[y * S + (x + 1) % S]
			var dy := hh[(y + S - 1) % S * S + x] - hh[(y + 1) % S * S + x]
			img.set_pixel(x, y, Color(clampf(al[y * S + x] * 0.706, 0, 1), clampf(0.5 + dx * k * 0.251, 0, 1), clampf(0.5 + dy * k * 0.251, 0, 1), clampf(hh[y * S + x] * 0.784, 0, 1)))
	img.generate_mipmaps()
	return img
