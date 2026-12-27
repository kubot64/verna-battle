extends "res://tools/land_build.gd"
## 封じられた古い採掘場: 段々に掘り下げた切り羽、光る結晶、起重機、奥の封印の大扉

const Quarry = preload("res://scenes/walk/quarry_layout.gd")
const ROCK := Color(0.335, 0.315, 0.420, 0)
const DUST := Color(0.450, 0.425, 0.520, 0)
const CUT := Color(0.500, 0.480, 0.590, 0)
const TIMBER := Color(0.34, 0.245, 0.175, 0)
const GEM := Color(0.30, 0.72, 0.95, 0)
const RUNE := Color(0.30, 0.80, 1.0, 0.75)
const CLOTH := Color(0.55, 0.12, 0.13, 0)
## 段の高さ
const TIER := 1.8


func build() -> void:
	rough = 0.12
	_land()
	_ground()
	_steps()
	_door()
	for p in L.props:
		_prop(p)
	_seams()
	_litter()


# --- 切り羽 --------------------------------------------------------------------

func _wild(x: float, z: float) -> float:
	# 奥と右は段々に高く、左手前は底の見えない深みへ
	var wall := maxf(maxf(15.0 - z, minf(x - 48.5, 41.0 - z)), (23.0 - x - z) * 0.72)
	if wall > 0.0:
		# 間取りの右の端は、段のまま深みへ下ろす
		return lerpf(-14.0, 0.4 + wall * 1.25, smoothstep(W + 5.0, W - 4.0, x + 2.0 * wn(x, z, 0.2)))
	var pit := maxf(maxf(minf(36.5 - x, z - 24.5), z - 51.0), x - 60.5)
	return -1.2 - maxf(pit, 0.0) * 1.35


func _shape(y: float, x: float, z: float) -> float:
	# 大きな段に切りそろえる。段ごとに少しずれる
	var q := y + (wn(x * 0.35, z * 0.35, 0.6) - 0.5) * 0.9
	var k := floorf(q / TIER)
	return k * TIER + smoothstep(0.86, 1.0, q / TIER - k) * TIER


## 床の縁も、段を切りながら上がり下がりする
func _rise(d: float) -> float:
	return floorf(d / 0.95) * TIER + smoothstep(0.55, 0.95, fposmod(d, 0.95)) * TIER


func _drop(d: float) -> float:
	return floorf(d / 1.15) * TIER + smoothstep(0.0, 0.40, fposmod(d, 1.15)) * TIER if d > 0.02 else 0.0


func _skip(x: float, z: float) -> bool:
	return Vector2(x, z).distance_to(Quarry.TOWER) < 5.6


func _land_col(x: float, y: float, z: float, up: float) -> Color:
	var k := r(0.90, 1.08) * (0.80 + 0.40 * wn(x, z, 0.5))
	if up > 0.75:
		return Geo.dim(DUST, k * 0.92)
	# 切り出しのあとの、横の筋
	var line := 0.86 + 0.20 * float(int(floorf(y / 0.6)) % 2 == 0)
	return Geo.dim(ROCK, k * line)


func _step_col(x: float, z: float) -> Color:
	return Geo.dim(CUT, r(0.72, 0.95) * (0.85 + 0.3 * wn(x, z, 0.7)))


func _floor_col(px: float, pz: float, x: int, z: int) -> Color:
	var p := Vector2(px, pz)
	var b := 0.78 + 0.42 * wn(px + 40.0, pz, 0.33)
	var c := DUST.lerp(CUT, smoothstep(0.45, 0.75, wn(px, pz + 13.0, 0.4)) * 0.7)
	for d in [[1, 0], [-1, 0], [0, 1], [0, -1]]:
		if L.at(x + d[0], z + d[1]) == Layout.VOID:
			b *= 0.90
	# 大扉の前には、封印の輪が刻んである
	var q := p.distance_to(Quarry.PLAZA)
	if q < 5.6:
		b *= 0.86
	return Color(c.r * b, c.g * b, c.b * b, 0.55)


## 大扉の前の床に刻んだ、うすく光る輪
func _rings() -> void:
	var g := _g(solids, Quarry.PLAZA.x, Quarry.PLAZA.y)
	var c := Vector3(Quarry.PLAZA.x, 0.012, Quarry.PLAZA.y)
	var ring := func(r0: float, r1: float, n: int, gap: float, col: Color) -> void:
		for i in n:
			var a0 := TAU * i / n
			var a1 := TAU * (i + 1.0 - gap) / n
			var u := Vector3(sin(a0), 0, cos(a0))
			var v := Vector3(sin(a1), 0, cos(a1))
			g.quad(c + u * r1, c + v * r1, c + v * r0, c + u * r0, col)
	var low := Color(0.12, 0.34, 0.48, 0.20)
	ring.call(4.35, 4.47, 48, 0.0, low)
	ring.call(3.62, 3.70, 40, 0.0, low)
	ring.call(3.80, 4.22, 24, 0.55, Color(0.12, 0.30, 0.44, 0.12))
	for k in 8:
		var a := TAU * k / 8.0 + PI / 8
		var u := Vector3(sin(a), 0, cos(a))
		var s := Vector3(u.z, 0, -u.x) * 0.045
		g.quad(c + u * 3.6 + s, c + u * 3.6 - s, c + u * 1.5 - s, c + u * 1.5 + s, low)


# --- 結晶 ----------------------------------------------------------------------

func _gems(g: Geo, b: Transform3D, s: float, glow: float) -> void:
	for k in 7:
		var a := TAU * k / 6.0 + r(-0.3, 0.3)
		var h := s * (r(0.55, 1.05) if k < 6 else 1.75)
		var w := s * (r(0.11, 0.17) if k < 6 else 0.21)
		var t := b * (Geo.at(sin(a) * s * 0.24, -0.06, cos(a) * s * 0.24, a, r(0.25, 0.6)) if k < 6 else Geo.at(0, -0.06, 0, 0.4, 0.06))
		var c := GEM.lerp(Color(0.68, 0.62, 0.98, 0), r(0.0, 0.5))
		c.a = glow * r(0.55, 1.1)
		g.lathe(t, [Vector2(w * 0.8, 0.0), Vector2(w, h * 0.7), Vector2(0, h)], 6, c, Color(c.r, c.g, c.b, c.a * 1.25))


## 切り羽の壁や、深みの段に顔を出した結晶。灯りは持たず、うすく光る
func _seams() -> void:
	var put: Array[Vector2] = []
	for t in 5000:
		var p := Vector2(r(1, W - 1), r(1, H - 1))
		if L.at(roundi(p.x), roundi(p.y)) != Layout.VOID or p.distance_to(Quarry.TOWER) < 8.5:
			continue
		var y := land_at(p.x, p.y)
		if y < -8.0 or absf(land_at(p.x + 0.5, p.y) - y) + absf(land_at(p.x, p.y + 0.5) - y) > 0.8:
			continue
		var s := r(0.45, 1.1) if y < 0.0 else r(0.35, 0.8)
		if y + s * 1.6 > _clear(p.x, p.y) + 0.3:
			continue
		var near := false
		for q in put:
			near = near or q.distance_to(p) < 2.6
		if near:
			continue
		put.append(p)
		if t % 4 == 0:
			_slab(_g(solids, p.x, p.y), Geo.at(p.x, y, p.y, r(0, 3)), 1)
		else:
			_gems(_g(solids, p.x, p.y), Geo.at(p.x, y, p.y, r(0, 3)), s, 0.20)
		if put.size() > 90:
			break


# --- 封印の大扉 ----------------------------------------------------------------

## 角をすこし落とした石。まわりが見えてもよいように全部の面を作る
func _stone_box(g: Geo, b: Transform3D, size: Vector3, c: Color) -> void:
	g.box(b, size, c)
	g.box(b, Vector3(size.x - 0.16, size.y + 0.10, size.z - 0.16), Geo.dim(c, 1.10))


func _door() -> void:
	_rings()
	var g := _g(tower, 0, 0)
	var m := Geo.at(Quarry.TOWER.x, 0, Quarry.TOWER.y, PI / 4)
	# 両わきと上の、切り立った岩。大きな段に切ってある
	for d in [-1, 1]:
		for q in [[8.2, 0.0, 4.6, 27.0, -1.6], [12.2, 0.0, 4.4, 21.0, -0.6], [16.0, 0.0, 4.2, 14.5, 0.4], [19.4, 0.0, 3.6, 8.5, 1.4]]:
			var h: float = q[3] + r(-1.0, 1.0) + (1.5 if d == 1 else 0.0)
			var y := -4.0
			while y < h:
				var s := minf(r(2.2, 3.2), h - y)
				_stone_box(g, m * Geo.at(d * q[0] + r(-0.18, 0.18), y + s / 2.0, q[4] + r(-0.22, 0.22)), Vector3(q[2], s - 0.06, 5.0), Geo.dim(ROCK, r(0.78, 1.0)))
				y += s
	_stone_box(g, m * Geo.at(0, 27.6, -1.8), Vector3(14.0, 3.0, 5.0), Geo.dim(ROCK, 0.9))
	_stone_box(g, m * Geo.at(-2.0, 30.0, -2.4), Vector3(8.0, 2.2, 4.0), Geo.dim(ROCK, 1.0))
	# 扉の前の石段
	for k in 4:
		_stone_box(g, m * Geo.at(0, -0.55 + k * 0.32 - 0.6, 3.6 - k * 0.55), Vector3(13.6 - k * 0.9, 1.5, 2.4), Geo.dim(CUT, 0.72 + k * 0.05))
	# 2枚の扉。大きな石の板を鋲で留めてある
	for d in [-1, 1]:
		for j in 6:
			var y := 0.6 + j * 4.0
			_stone_box(g, m * Geo.at(d * 2.68, y + 1.95, 0.8), Vector3(5.2, 3.9, 0.9), Geo.dim(CUT, r(0.66, 0.80)))
			for e in [0.55, 4.6]:
				g.ball(m * Geo.at(d * e, y + 0.5, 1.32), Vector3(0.20, 0.20, 0.12), 6, Geo.dim(IRON, 2.0))
				g.ball(m * Geo.at(d * e, y + 3.4, 1.32), Vector3(0.20, 0.20, 0.12), 6, Geo.dim(IRON, 2.0))
		# わきの柱。古い言葉の刻みが光る
		for j in 9:
			var y := 0.2 + j * 2.7
			_stone_box(g, m * Geo.at(d * 6.1, y + 1.3, 1.3), Vector3(1.7, 2.6, 1.9), Geo.dim(CUT, r(0.86, 1.02)))
			_rune(g, m * Geo.at(d * 6.1, y + 1.3, 2.27), 0.62, j * 2 + (d + 1) / 2)
		_stone_box(g, m * Geo.at(d * 6.1, 0.1, 1.5), Vector3(2.3, 1.6, 2.6), CUT)
		_stone_box(g, m * Geo.at(d * 6.1, 24.8, 1.5), Vector3(2.3, 1.2, 2.6), CUT)
	# まぐさ石
	_stone_box(g, m * Geo.at(0, 25.4, 1.4), Vector3(14.6, 2.2, 2.4), Geo.dim(CUT, 0.95))
	for k in 7:
		_rune(g, m * Geo.at(-4.5 + k * 1.5, 25.4, 2.62), 0.62, k * 3 + 1)
	# 扉の合わせ目からもれる光
	g.box(m * Geo.at(0, 12.4, 1.22), Vector3(0.12, 23.6, 0.12), Color(0.35, 0.85, 1.0, 0.55))
	_seal(m)
	# 四すみから封印へ張った鎖
	for q in [[-6.0, 23.4, -3.3, 16.6], [6.0, 23.4, 3.3, 16.6], [-6.0, 2.6, -3.3, 9.4], [6.0, 2.6, 3.3, 9.4]]:
		_chain(g, m * Vector3(q[0], q[1], 2.5), m * Vector3(q[2], q[3], 2.5))
		g.torus(m * Geo.at(q[0], q[1], 2.4, 0, PI / 2), 0.55, 0.16, 10, 5, Geo.dim(IRON, 1.9))
	# 根もとに吹き出した結晶
	for q in [[-7.4, 3.4, 2.2], [7.6, 3.6, 2.6], [-5.0, 4.0, 1.2], [5.4, 4.4, 1.4], [-9.6, 3.4, 1.6], [10.2, 3.2, 1.7]]:
		_gems(g, m * Geo.at(q[0], 0.0, q[1], q[0]), q[2], 0.42)


## 刻まれた文字: この作品だけの、角ばった印
func _rune(g: Geo, b: Transform3D, s: float, k: int) -> void:
	var bars := [[-0.3, 0.0, 0.10, 1.0], [0.3, 0.0, 0.10, 1.0], [0.0, 0.42, 0.7, 0.10], [0.0, -0.42, 0.7, 0.10], [0.0, 0.0, 0.7, 0.10], [0.0, 0.22, 0.10, 0.5], [0.0, -0.22, 0.10, 0.5]]
	var pick := [0b0110101, 0b1001101, 0b0111010, 0b1110100, 0b0101011, 0b1010110, 0b1100110, 0b1101010]
	for i in bars.size():
		if (pick[k % 8] >> i) & 1:
			var q: Array = bars[i]
			g.box(b * Geo.at(q[0] * s, q[1] * s, 0.0), Vector3(q[2] * s, q[3] * s, 0.05), RUNE)


## 扉のまんなかの円い封印。外の輪は歩く場面でゆっくり動く（spin）
func _seal(m: Transform3D) -> void:
	var g := _g(tower, 0, 0)
	var b := m * Geo.at(0, Quarry.SEAL_Y, 1.35, 0, PI / 2)
	g.cyl(b, 4.7, 4.5, 0.55, 32, Geo.dim(CUT, 0.80))
	g.torus(b * Geo.at(0, 0.5, 0), 4.45, 0.24, 36, 5, Geo.dim(IRON, 1.7))
	g.torus(b * Geo.at(0, 0.6, 0), 2.55, 0.13, 30, 4, Color(0.30, 0.80, 1.0, 0.6))
	# まんなかの、大きな結晶の目
	g.lathe(b * Geo.at(0, 0.45, 0), [Vector2(1.55, 0.0), Vector2(1.25, 0.45), Vector2(0.55, 0.85), Vector2(0, 0.95)], 8, Color(0.42, 0.86, 1.0, 0.75), Color(0.75, 0.95, 1.0, 0.95))
	for k in 8:
		var a := TAU * k / 8.0
		g.box(b * Geo.at(sin(a) * 2.05, 0.62, cos(a) * 2.05, a), Vector3(0.12, 0.08, 0.75), RUNE)
	var s := _g(spin, 0, 0)
	for k in 16:
		var a := TAU * k / 16.0
		var t := b * Geo.at(sin(a) * 3.5, 0.62, cos(a) * 3.5, a)
		s.box(t, Vector3(1.18, 0.34, 1.35), Geo.dim(CUT, 0.92 if k % 2 else 1.08))
		_rune(s, t * Geo.at(0, 0.20, 0, 0, -PI / 2), 0.72, k)


func _chain(g: Geo, a: Vector3, b: Vector3) -> void:
	var n := int(a.distance_to(b) / 0.62)
	var d := (b - a).normalized()
	var x := d.cross(Vector3(0.707, 0, 0.707)).normalized()
	for i in n:
		var p := a.lerp(b, (i + 0.5) / n)
		var q := Basis(x, d, x.cross(d)) if i % 2 else Basis(x.cross(d), d, -x)
		g.box(Transform3D(q, p), Vector3(0.42, 0.74, 0.16), Geo.dim(IRON, 2.0 if i % 2 else 1.5))


# --- 置き物 --------------------------------------------------------------------

func _slab(g: Geo, b: Transform3D, n: int) -> void:
	for k in n:
		var t := b * Geo.at(r(-0.06, 0.06) * k, 0.31 + k * 0.62, r(-0.06, 0.06) * k, r(-0.08, 0.08) * k)
		g.box(t, Vector3(1.4, 0.6, 1.05), Geo.dim(CUT, r(0.82, 1.05)))
		# 楔を打ちこんだあと
		for i in 5:
			g.box(t * Geo.at(-0.5 + i * 0.25, 0.20, 0.527), Vector3(0.06, 0.2, 0.01), Geo.dim(ROCK, 0.45))


func _prop(p: Dictionary) -> void:
	var x: float = p["x"]
	var z: float = p["z"]
	var g := _g(solids, x, z)
	var b := Geo.at(x, _foot(x, z), z, p["a"])
	if _common(p, g, b):
		return
	match p["kind"]:
		"crystals":
			_gems(g, b, p["s"], 0.55)
		"slab":
			_slab(g, b, p["n"])
		"ward":
			# 封じの石柱と、そのあいだに渡した切れた縄
			_stone_box(g, b * Geo.at(0, 0.18, 0), Vector3(0.75, 0.36, 0.75), Geo.dim(CUT, 0.8))
			_stone_box(g, b * Geo.at(0, 1.05, 0), Vector3(0.5, 1.5, 0.5), CUT)
			_rune(g, b * Geo.at(0, 1.2, 0.27), 0.36, int(z))
			_rune(g, b * Geo.at(0.27, 1.2, 0, PI / 2), 0.36, int(z) + 3)
			var s := 1.0 if z < 46.0 else -1.0
			var q := b * Vector3(0, 1.55, 0)
			for k in 6:
				var e := q + Vector3(0.02, -0.10 - k * 0.055, s * (0.30 - k * 0.03))
				g.rod(q, e, 0.045, ROPE, 5)
				if k % 2 == 1:
					g.box(Transform3D(Basis.IDENTITY, q + Vector3(0, -0.2, 0)), Vector3(0.02, 0.3, 0.16), CLOTH)
				q = e
		"sign":
			for d in [-1, 1]:
				g.rod(b * Vector3(d * 0.45, 0, 0), b * Vector3(d * 0.45, 1.35, 0), 0.05, Geo.dim(TIMBER, 0.8), 5)
			g.box(b * Geo.at(0, 0.98, 0.04, 0, 0, 0.05), Vector3(1.25, 0.55, 0.07), TIMBER)
			# 立ち入りを禁じる、赤い斜めの印
			for d in [-1, 1]:
				g.box(b * Geo.at(0, 0.98, 0.09, 0, 0, d * 0.6), Vector3(0.75, 0.08, 0.02), CLOTH)
		"crane":
			# 木の起重機。鎖の先に切り石がぶら下がったまま
			for q in [[-0.9, -0.5], [0.9, -0.5], [0.0, 1.0]]:
				g.rod(b * Vector3(q[0], 0, q[1]), b * Vector3(0, 3.4, 0), 0.11, Geo.dim(TIMBER, r(0.85, 1.05)), 6)
			g.rod(b * Vector3(0.55, 2.2, -0.75), b * Vector3(-1.7, 4.5, 1.4), 0.13, TIMBER, 6)
			g.rod(b * Vector3(0, 3.4, 0), b * Vector3(-1.7, 4.5, 1.4), 0.03, ROPE, 3)
			g.torus(b * Geo.at(-1.7, 4.4, 1.4, 0.6, 0, PI / 2), 0.2, 0.06, 9, 4, Geo.dim(IRON, 1.8))
			g.rod(b * Vector3(-1.7, 4.3, 1.4), b * Vector3(-1.7, 2.0, 1.4), 0.03, Geo.dim(IRON, 1.8), 4)
			g.box(b * Geo.at(-1.7, 1.62, 1.4, 0.3), Vector3(1.0, 0.62, 0.8), CUT)
			for d in [-1, 1]:
				g.rod(b * Vector3(-1.7, 2.35, 1.4), b * Vector3(-1.7 + d * 0.5, 1.9, 1.4), 0.025, ROPE, 3)
			g.cyl(b * Geo.at(-0.4, 0.75, -0.55, 0, 0, -PI / 2), 0.17, 0.17, 0.8, 8, Geo.dim(TIMBER, 1.2))
		"wedges":
			_boulder(g, b * Geo.at(0.35, 0, 0), 0.24, ROCK)
			for k in 4:
				g.lathe(b * Geo.at(-0.35 + k * 0.17, 0.04, 0.1, k, PI / 2 + 0.1), [Vector2(0.05, 0.0), Vector2(0.045, 0.2), Vector2(0, 0.34)], 4, Geo.dim(IRON, 2.2))
			g.rod(b * Vector3(-0.4, 0.07, -0.25), b * Vector3(0.3, 0.09, -0.32), 0.03, TIMBER, 5)
			g.box(b * Geo.at(0.32, 0.1, -0.32), Vector3(0.14, 0.15, 0.32), Geo.dim(IRON, 2.0))
		"statue":
			# 彫りかけの石人形。cut が大きいほど仕上がっている
			var cut: int = p["cut"]
			_stone_box(g, b * Geo.at(0, 0.2, 0), Vector3(1.2, 0.4, 1.1), Geo.dim(CUT, 0.75))
			if cut == 0:
				_stone_box(g, b * Geo.at(0, 1.15, 0), Vector3(0.95, 1.5, 0.8), CUT)
				g.ball(b * Geo.at(0, 1.95, 0.1), Vector3(0.3, 0.3, 0.3), 7, Geo.dim(CUT, 1.05))
			else:
				for d in [-1, 1]:
					_stone_box(g, b * Geo.at(d * 0.22, 0.62, 0), Vector3(0.32, 0.5, 0.4), CUT)
					if cut == 2 or d == 1:
						_stone_box(g, b * Geo.at(d * 0.62, 1.15, 0.05), Vector3(0.3, 0.9, 0.36), Geo.dim(CUT, 0.95))
				_stone_box(g, b * Geo.at(0, 1.22, 0), Vector3(0.9, 0.75, 0.6), CUT)
				if cut == 2:
					_stone_box(g, b * Geo.at(0, 1.85, 0.05), Vector3(0.5, 0.42, 0.46), Geo.dim(CUT, 1.05))
					for d in [-1, 1]:
						g.box(b * Geo.at(d * 0.11, 1.88, 0.30), Vector3(0.08, 0.05, 0.02), Geo.dim(ROCK, 0.3))
				else:
					_boulder(g, b * Geo.at(0.7, 0, 0.7), 0.26, CUT)
		"pillar":
			var h: float = p["h"]
			_stone_box(g, b * Geo.at(0, 0.2, 0), Vector3(1.15, 0.4, 1.15), Geo.dim(CUT, 0.8))
			_stone_box(g, b * Geo.at(0, 0.4 + (h - 0.4) / 2.0, 0), Vector3(0.78, h - 0.4, 0.78), Geo.dim(CUT, 0.95))
			_rune(g, b * Geo.at(0, h * 0.55, 0.40), 0.5, int(x))
			_gems(g, b * Geo.at(0, h, 0), 0.5, 0.6)
		"fallen":
			# 倒れた古い柱
			g.rod(b * Vector3(-1.1, 0.3, 0), b * Vector3(0.2, 0.3, 0.05), 0.33, CUT, 9)
			g.rod(b * Vector3(0.45, 0.28, 0.1), b * Vector3(1.2, 0.28, 0.35), 0.33, Geo.dim(CUT, 0.9), 9)
			for i in 6:
				_boulder(g, b * Geo.at(r(-1.0, 1.3), 0, r(0.3, 0.7)), r(0.08, 0.18), CUT)


func _litter() -> void:
	for t in 620:
		var x := r(6, W - 4)
		var z := r(8, H - 4)
		if L.at(roundi(x), roundi(z)) != Layout.FLOOR or L.on_ramp(Vector2(x, z)) or Vector2(x, z).distance_to(Quarry.PLAZA) < 4.8:
			continue
		var y := L.level_at(roundi(x), roundi(z))
		var g := _g(solids, x, z)
		if t % 11 == 0:
			_gems(g, Geo.at(x, y, z, r(0, 3)), 0.16, 0.6)
		else:
			_boulder(g, Geo.at(x, y - 0.01, z), r(0.04, 0.11), Geo.dim(CUT, r(0.8, 1.1)))
