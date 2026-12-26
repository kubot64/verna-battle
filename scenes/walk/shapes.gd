extends RefCounted
## 地下倉庫の置き物と、動く者（木箱を抱えた頭目など）の両方で使う形

const Geo = preload("res://scenes/walk/geo.gd")
const WOOD := Color(0.37, 0.255, 0.165, 0)
const IRON := Color(0.17, 0.175, 0.19, 0)
const MARK := Color(0.62, 0.60, 0.55, 0)


## 木箱。底の中心が m。mark なら黒帆の印が付く
static func crate(g: Geo, m: Transform3D, s: float, mark: bool, rng: RandomNumberGenerator) -> void:
	var c := Geo.dim(WOOD, rng.randf_range(0.72, 1.12))
	g.box(m * Geo.at(0, s / 2, 0), Vector3(s - 0.06, s - 0.02, s - 0.06), Geo.dim(c, 0.62))
	# 板の目と、縁の桟
	for side in 2:
		var f := m * Geo.at(0, 0, 0, side * PI / 2)
		for k in 4:
			g.box(f * Geo.at(0, s * (0.16 + k * 0.227), s / 2 - 0.035), Vector3(s - 0.1, s * 0.2, 0.03), Geo.dim(c, rng.randf_range(0.8, 1.05)))
		for d in [-1, 1]:
			g.box(f * Geo.at(d * (s / 2 - 0.05), s / 2, s / 2 - 0.02), Vector3(0.1, s, 0.05), Geo.dim(c, 1.18))
			g.box(f * Geo.at(0, s / 2 + d * (s / 2 - 0.05), s / 2 - 0.02), Vector3(s - 0.2, 0.1, 0.045), Geo.dim(c, 1.12))
		if mark:
			hook(g, f * Geo.at(0, s * 0.5, s / 2 + 0.005), s * 0.27, Geo.dim(MARK, 0.8))
		else:
			g.box(f * Geo.at(0, s / 2, s / 2 - 0.018, 0, 0, 0.72), Vector3(0.09, s * 1.02, 0.035), Geo.dim(c, 1.08))
	for k in 4:
		g.box(m * Geo.at(0, s - 0.01, -s * 0.36 + k * s * 0.24), Vector3(s - 0.03, 0.04, s * 0.215), Geo.dim(c, rng.randf_range(0.92, 1.2)))


## 黒帆の印。曲がった鉤
static func hook(g: Geo, m: Transform3D, s: float, c: Color) -> void:
	var pts: Array[Vector2] = [Vector2(0.15, 1.0), Vector2(0.15, 0.1)]
	for k in 8:
		var a := -0.1 - k * 0.44
		pts.append(Vector2(-0.3 + cos(a) * 0.45, -0.1 + sin(a) * 0.55))
	for k in pts.size() - 1:
		var a := pts[k] * s
		var b := pts[k + 1] * s
		var d := (b - a).normalized()
		var n := Vector2(-d.y, d.x) * s * 0.11
		a -= d * s * 0.05
		b += d * s * 0.05
		g.quad(m * Vector3(a.x - n.x, a.y - n.y, 0.012), m * Vector3(b.x - n.x, b.y - n.y, 0.012), m * Vector3(b.x + n.x, b.y + n.y, 0.012), m * Vector3(a.x + n.x, a.y + n.y, 0.012), c)
		g.quad(m * Vector3(a.x + n.x, a.y + n.y, 0.012), m * Vector3(b.x + n.x, b.y + n.y, 0.012), m * Vector3(b.x - n.x, b.y - n.y, 0.012), m * Vector3(a.x - n.x, a.y - n.y, 0.012), c)
	g.box(m * Geo.at(0.15 * s, s * 1.0, 0.005), Vector3(s * 0.55, s * 0.18, 0.015), c)


## 船用のランタン。底の中心が m。lit なら硝子が光る
static func lantern(g: Geo, m: Transform3D, lit: bool = true) -> void:
	g.cyl(m, 0.12, 0.11, 0.05, 6, IRON)
	g.cyl(m * Geo.at(0, 0.05, 0), 0.085, 0.085, 0.22, 6, Color(1.0, 0.62, 0.26, 1.0) if lit else Color(0.10, 0.11, 0.12, 0.0))
	for k in 6:
		var a := TAU * k / 6.0
		g.rod(m * Vector3(sin(a) * 0.105, 0.04, cos(a) * 0.105), m * Vector3(sin(a) * 0.105, 0.28, cos(a) * 0.105), 0.012, IRON, 3)
	g.cyl(m * Geo.at(0, 0.27, 0), 0.13, 0.04, 0.09, 6, IRON)
	g.torus(m * Geo.at(0, 0.39, 0, 0, PI / 2), 0.045, 0.012, 6, 3, IRON)
