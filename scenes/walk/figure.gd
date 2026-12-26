extends Node3D
## 歩く者1人（1匹）。仲間・敵・木箱を、小さな立体を組み合わせて作り、歩く動きを付ける。
## 正面は +z。大きさは人の背が約1.3。

const Geo = preload("res://scenes/walk/geo.gd")
const Shapes = preload("res://scenes/walk/shapes.gd")
const SKIN := Color(0.72, 0.50, 0.36, 0)
const LEATHER := Color(0.27, 0.17, 0.10, 0)
const IRON := Color(0.17, 0.175, 0.19, 0)
const STEEL := Color(0.55, 0.58, 0.62, 0)
const BLACK := Color(0.085, 0.085, 0.115, 0)

## 影の太さと背の高さ
var radius := 0.3
var tall := 1.3
var beast := false
var still := false
## 動き方: ""（人かネズミ）、"bat"、"doll"
var kind := ""
var _mat: Material
var _body: Node3D
var _limbs: Array[Node3D] = []
var _tail: Array[Node3D] = []
var _phase := 0.0
var _pace := 0.0
var _lift := 0.0
var _flap := 0.0


## id は party.json / enemies.json の ID。col はその色
func setup(id: String, col: Color, mat: Material) -> void:
	_mat = mat
	_phase = randf() * TAU
	var c := Color(col.r * 0.62, col.g * 0.62, col.b * 0.62, 0)
	match id:
		"sewer_rat":
			_rat(c)
		"fog_bat":
			_bat(c)
		"lamp_doll":
			_doll(c)
		"crate":
			var g := Geo.new()
			var q := RandomNumberGenerator.new()
			q.seed = 5
			Shapes.crate(g, Transform3D.IDENTITY, 0.82, true, q)
			_part(self, g, Vector3.ZERO)
			still = true
			radius = 0.45
			tall = 0.85
		_:
			_human(id, c)


func _part(parent: Node3D, g: Geo, pivot: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = g.mesh()
	mi.material_override = _mat
	mi.position = pivot
	parent.add_child(mi)
	return mi


func _human(id: String, c: Color) -> void:
	var big: float = {"harbor_brute": 1.32, "black_sail": 1.42, "storm_keeper": 1.42, "brawler": 1.08, "thug": 1.04}.get(id, 1.0)
	var wide: float = {"harbor_brute": 1.3, "black_sail": 1.12, "storm_keeper": 1.05, "brawler": 1.2}.get(id, 1.0)
	var pants := Color(0.16, 0.15, 0.17, 0)
	var sleeve := c
	var skin := Geo.dim(SKIN, 0.72) if id == "harbor_brute" else SKIN
	_body = Node3D.new()
	add_child(_body)
	scale = Vector3.ONE * big
	radius = 0.27 * big * wide
	tall = 1.3 * big
	# 足
	for d in [-1, 1]:
		var leg := Geo.new()
		leg.box(Geo.at(0, -0.17, 0), Vector3(0.15 * wide, 0.34, 0.16), pants)
		leg.box(Geo.at(0, -0.37, 0.03), Vector3(0.17 * wide, 0.12, 0.25), LEATHER)
		_limbs.append(_part(self, leg, Vector3(d * 0.11 * wide, 0.43, 0)))
	# 胴
	var g := Geo.new()
	g.lathe(Geo.at(0, 0, 0), [Vector2(0.21 * wide, 0.38), Vector2(0.205 * wide, 0.55), Vector2(0.25 * wide, 0.78), Vector2(0.13 * wide, 0.9), Vector2(0, 0.9)], 8, c, null, 0.74)
	g.lathe(Geo.at(0, 0, 0), [Vector2(0.225 * wide, 0.48), Vector2(0.225 * wide, 0.55)], 8, LEATHER, null, 0.76)
	g.box(Geo.at(0, 0.515, 0.17), Vector3(0.09, 0.08, 0.03), Color(0.6, 0.45, 0.16, 0))
	# 頭
	var head := Vector3(0, 1.07, 0.01)
	if id == "harbor_brute":
		head = Vector3(0, 1.02, 0.04)
	g.ball(Geo.at(head.x, head.y, head.z), Vector3(0.21, 0.22, 0.21), 10, skin)
	for d in [-1, 1]:
		g.box(Geo.at(head.x + d * 0.08, head.y + 0.01, head.z + 0.195), Vector3(0.045, 0.06, 0.03), Color(0.03, 0.03, 0.04, 0))
	var hair := func(col: Color, back: float = 0.0) -> void:
		g.lathe(Geo.at(head.x, head.y, head.z - 0.02, 0, -0.25), [Vector2(0.235, -0.02), Vector2(0.23, 0.1), Vector2(0.15, 0.2), Vector2(0, 0.245)], 9, col)
		if back > 0.0:
			g.box(Geo.at(head.x, head.y - back / 2, head.z - 0.17), Vector3(0.36, back + 0.1, 0.12), col)
	match id:
		"courier":
			var red := Color(0.55, 0.10, 0.09, 0)
			g.lathe(Geo.at(head.x, head.y + 0.02, head.z, 0, -0.12), [Vector2(0.228, 0.0), Vector2(0.225, 0.1), Vector2(0.14, 0.19), Vector2(0, 0.225)], 9, red)
			g.box(Geo.at(0.05, head.y + 0.0, head.z - 0.25, 0.4, 0.5), Vector3(0.09, 0.03, 0.2), red)
			g.box(Geo.at(-0.05, head.y - 0.03, head.z - 0.24, -0.3, 0.9), Vector3(0.08, 0.03, 0.18), Geo.dim(red, 0.8))
			# 背負った荷と、腰の刀
			g.box(Geo.at(0, 0.72, -0.25), Vector3(0.32, 0.3, 0.17), LEATHER)
			g.cyl(Geo.at(-0.2, 0.9, -0.25, 0, 0, -PI / 2), 0.07, 0.07, 0.4, 7, Color(0.45, 0.38, 0.27, 0))
			g.rod(Vector3(0.24, 0.62, 0.18), Vector3(0.3, 0.36, -0.42), 0.028, Color(0.1, 0.09, 0.12, 0))
			g.rod(Vector3(0.24, 0.62, 0.18), Vector3(0.22, 0.68, 0.33), 0.03, red)
		"brawler":
			var yel := Color(0.72, 0.52, 0.10, 0)
			g.lathe(Geo.at(head.x, head.y + 0.05, head.z), [Vector2(0.29, 0.0), Vector2(0.25, 0.03), Vector2(0.235, 0.12), Vector2(0.14, 0.21), Vector2(0, 0.235)], 10, yel)
			g.cyl(Geo.at(0, head.y + 0.14, head.z + 0.2, 0, PI / 2), 0.055, 0.055, 0.05, 8, Color(1.0, 0.92, 0.66, 0.8))
			g.box(Geo.at(0, head.y - 0.12, head.z + 0.15), Vector3(0.2, 0.08, 0.1), Color(0.24, 0.13, 0.07, 0))
			sleeve = skin
		"gunner":
			hair.call(Color(0.30, 0.20, 0.12, 0), 0.08)
			for d in [-1, 1]:
				g.cyl(Geo.at(d * 0.09, head.y + 0.1, head.z + 0.17, 0, PI / 2 - 0.3), 0.07, 0.07, 0.06, 8, Color(0.24, 0.24, 0.27, 0))
				g.cyl(Geo.at(d * 0.09, head.y + 0.115, head.z + 0.225, 0, PI / 2 - 0.3), 0.05, 0.05, 0.012, 8, Color(0.35, 0.68, 0.78, 0.12))
			g.rod(Vector3(-0.22, 0.42, -0.2), Vector3(0.24, 1.06, -0.22), 0.035, IRON)
			g.rod(Vector3(-0.27, 0.34, -0.2), Vector3(-0.12, 0.56, -0.2), 0.055, LEATHER)
			g.lathe(Geo.at(0, 0, 0), [Vector2(0.26, 0.2), Vector2(0.225, 0.46)], 8, Geo.dim(c, 0.85), null, 0.8)
		"earth_sage":
			g.lathe(Geo.at(head.x, head.y, head.z - 0.03, 0, -0.2), [Vector2(0.27, -0.16), Vector2(0.265, 0.05), Vector2(0.18, 0.2), Vector2(0, 0.28)], 9, Color(0.27, 0.18, 0.11, 0))
			g.box(Geo.at(0, head.y - 0.17, head.z + 0.16, 0, 0.15), Vector3(0.2, 0.26, 0.09), Color(0.72, 0.72, 0.70, 0))
			g.lathe(Geo.at(0, 0, 0), [Vector2(0.28, 0.08), Vector2(0.21, 0.5)], 8, Geo.dim(c, 0.9), null, 0.85)
		"water_maiden":
			hair.call(Color(0.06, 0.06, 0.10, 0), 0.42)
			g.ball(Geo.at(0.17, head.y + 0.13, head.z + 0.05), Vector3(0.05, 0.05, 0.05), 6, Color(0.45, 0.8, 0.9, 0.15))
			g.lathe(Geo.at(0, 0, 0), [Vector2(0.3, 0.06), Vector2(0.21, 0.5)], 9, Color(0.62, 0.64, 0.66, 0), null, 0.85)
		"fire_dancer":
			hair.call(Color(0.42, 0.08, 0.06, 0), 0.25)
			g.lathe(Geo.at(0, 0, 0), [Vector2(0.3, 0.24), Vector2(0.21, 0.5)], 9, Color(0.62, 0.36, 0.08, 0), null, 0.85)
			sleeve = skin
		"wind_scholar":
			hair.call(Color(0.42, 0.34, 0.2, 0), 0.05)
			var cap := Color(0.14, 0.27, 0.17, 0)
			g.cyl(Geo.at(0, head.y + 0.12, head.z), 0.33, 0.31, 0.03, 10, cap)
			g.cyl(Geo.at(0, head.y + 0.14, head.z), 0.2, 0.16, 0.16, 9, cap)
			g.lathe(Geo.at(0, 0, 0), [Vector2(0.26, 0.16), Vector2(0.215, 0.48)], 8, Geo.dim(c, 0.8), null, 0.82)
		"lancer":
			# 城門を守る騎士: 鉄の兜と青い房、肩当て、背の丸盾
			var plume := Color(0.10, 0.20, 0.52, 0)
			g.lathe(Geo.at(head.x, head.y, head.z - 0.02, 0, -0.15), [Vector2(0.245, -0.06), Vector2(0.245, 0.09), Vector2(0.17, 0.2), Vector2(0, 0.26)], 10, STEEL)
			g.lathe(Geo.at(head.x, head.y, head.z - 0.02, 0, -0.15), [Vector2(0.252, 0.04), Vector2(0.252, 0.075)], 10, Color(0.6, 0.45, 0.16, 0))
			for k in 4:
				g.box(Geo.at(0, head.y + 0.29 - k * k * 0.022, head.z + 0.06 - k * 0.11, 0, -0.25 - k * 0.3), Vector3(0.07, 0.12, 0.14), Geo.dim(plume, 1.0 - k * 0.08))
			for d in [-1, 1]:
				g.ball(Geo.at(d * 0.27, 0.84, 0), Vector3(0.12, 0.09, 0.13), 7, STEEL)
			g.lathe(Geo.at(0, 0, 0), [Vector2(0.27, 0.22), Vector2(0.23, 0.5)], 8, plume, null, 0.82)
			g.cyl(Geo.at(0, 0.7, -0.2, 0, -PI / 2), 0.24, 0.2, 0.05, 10, Geo.dim(STEEL, 0.85))
			g.ball(Geo.at(0, 0.7, -0.26), Vector3(0.07, 0.07, 0.04), 6, Color(0.6, 0.45, 0.16, 0))
			sleeve = Geo.dim(STEEL, 0.8)
		"shadow":
			# 夜回りの影使い: 濃い紫の頭巾と襟巻き、背で交差した2本の短刀
			var hood := Color(0.10, 0.07, 0.17, 0)
			g.lathe(Geo.at(head.x, head.y, head.z - 0.03, 0, -0.22), [Vector2(0.25, -0.17), Vector2(0.255, 0.05), Vector2(0.17, 0.2), Vector2(0, 0.3)], 9, hood)
			g.box(Geo.at(0, head.y - 0.1, head.z + 0.165), Vector3(0.26, 0.13, 0.08), Geo.dim(c, 0.6))
			g.lathe(Geo.at(0, 0, 0), [Vector2(0.23, 0.82), Vector2(0.24, 0.89), Vector2(0.17, 0.94)], 9, c, null, 0.9)
			g.box(Geo.at(0.08, 0.7, -0.25, 0.15, 0.25), Vector3(0.12, 0.42, 0.03), c)
			g.lathe(Geo.at(0, 0, 0), [Vector2(0.25, 0.26), Vector2(0.215, 0.5)], 8, hood, null, 0.82)
			for d in [-1, 1]:
				g.rod(Vector3(d * 0.2, 0.44, -0.2), Vector3(d * -0.12, 0.74, -0.24), 0.026, STEEL)
				g.rod(Vector3(d * 0.2, 0.44, -0.2), Vector3(d * 0.27, 0.37, -0.19), 0.034, LEATHER)
			sleeve = hood
		"thug":
			# 黒帆の下っぱ: 黒い頭巾と腕の布、棍棒
			g.lathe(Geo.at(head.x, head.y + 0.03, head.z, 0, -0.15), [Vector2(0.23, 0.0), Vector2(0.225, 0.1), Vector2(0.14, 0.18), Vector2(0, 0.215)], 9, BLACK)
			g.box(Geo.at(0, head.y - 0.1, head.z + 0.17), Vector3(0.24, 0.1, 0.07), BLACK)
			g.box(Geo.at(0, 0.68, 0.15, 0, 0, 0.7), Vector3(0.07, 0.5, 0.05), LEATHER)
			sleeve = skin
		"harbor_brute":
			g.box(Geo.at(0, head.y - 0.13, head.z + 0.14), Vector3(0.28, 0.14, 0.12), Color(0.14, 0.09, 0.06, 0))
			# 黒い鉢巻
			g.lathe(Geo.at(head.x, head.y + 0.06, head.z, 0, -0.1), [Vector2(0.222, 0.0), Vector2(0.205, 0.09)], 10, BLACK)
			g.box(Geo.at(0.04, head.y + 0.04, head.z - 0.26, 0.3, 0.6), Vector3(0.08, 0.03, 0.22), BLACK)
			for d in [-1, 1]:
				g.box(Geo.at(d * 0.13, 0.68, 0.165), Vector3(0.07, 0.42, 0.04), LEATHER)
				g.ball(Geo.at(d * 0.3, 0.8, 0), Vector3(0.12, 0.11, 0.13), 7, skin)
			sleeve = skin
		"black_sail":
			c = Color(0.085, 0.085, 0.13, 0)
			sleeve = c
			# 長い外套と赤い帯、三角帽、ひげ
			g.lathe(Geo.at(0, 0, 0), [Vector2(0.33, 0.1), Vector2(0.245, 0.5), Vector2(0.29, 0.8), Vector2(0.17, 0.93)], 9, c, null, 0.82)
			g.lathe(Geo.at(0, 0, 0), [Vector2(0.27, 0.46), Vector2(0.27, 0.56)], 9, Color(0.45, 0.07, 0.06, 0), null, 0.84)
			for d in [-1, 1]:
				g.box(Geo.at(d * 0.28, 0.86, 0, 0, 0, d * -0.3), Vector3(0.2, 0.05, 0.22), Color(0.55, 0.40, 0.14, 0))
			var brim := Color(0.06, 0.06, 0.085, 0)
			g.lathe(Geo.at(0, head.y + 0.1, head.z), [Vector2(0.36, 0.05), Vector2(0.23, 0.0), Vector2(0.2, 0.17), Vector2(0, 0.21)], 3, brim)
			g.cyl(Geo.at(0, head.y + 0.1, head.z), 0.21, 0.17, 0.17, 9, brim)
			for k in 3:
				g.box(Geo.at(0, 0, 0, k * TAU / 3 + PI) * Geo.at(0, head.y + 0.19, 0.19, 0, -0.35), Vector3(0.42, 0.15, 0.03), Geo.dim(brim, 1.5))
			Shapes.hook(g, Geo.at(0, head.y + 0.21, head.z + 0.25, 0, -0.35), 0.075, Shapes.MARK)
			g.box(Geo.at(0, head.y - 0.14, head.z + 0.15), Vector3(0.22, 0.2, 0.1), Color(0.05, 0.045, 0.05, 0))
		"storm_keeper":
			# 嵐の灯守り: 色あせた雨合羽と、つばの広い雨よけ帽、白いひげ。目が青白く光る
			g.lathe(Geo.at(0, 0, 0), [Vector2(0.37, 0.06), Vector2(0.25, 0.5), Vector2(0.29, 0.8), Vector2(0.16, 0.95)], 9, Geo.dim(c, 0.72), null, 0.84)
			g.lathe(Geo.at(0, 0, 0), [Vector2(0.33, 0.74), Vector2(0.17, 0.95)], 9, Geo.dim(c, 0.95), null, 0.9)
			g.lathe(Geo.at(0, head.y + 0.05, head.z - 0.02, 0, -0.32), [Vector2(0.33, 0.0), Vector2(0.24, 0.06), Vector2(0.21, 0.19), Vector2(0, 0.26)], 10, Geo.dim(c, 0.6))
			g.box(Geo.at(0, head.y - 0.2, head.z + 0.15, 0, 0.1), Vector3(0.25, 0.32, 0.1), Color(0.60, 0.64, 0.66, 0))
			for d in [-1, 1]:
				g.box(Geo.at(d * 0.08, head.y - 0.0, head.z + 0.205), Vector3(0.055, 0.045, 0.03), Color(0.55, 0.95, 1.0, 1.0))
			for k in 3:
				g.box(Geo.at(0, 0.36 + k * 0.17, 0.235), Vector3(0.05, 0.05, 0.03), Color(0.6, 0.45, 0.16, 0))
			sleeve = Geo.dim(c, 0.8)
	_part(_body, g, Vector3.ZERO)
	# 腕と持ち物
	for d in [-1, 1]:
		var arm := Geo.new()
		var th := 0.055 * (1.35 if id in ["brawler", "harbor_brute"] else 1.0)
		arm.cyl(Geo.at(0, -0.34, 0), th, th * 1.2, 0.36, 6, sleeve)
		var fist := 0.11 if id == "brawler" else 0.075
		arm.ball(Geo.at(0, -0.38, 0), Vector3.ONE * fist, 6, LEATHER if id == "brawler" else skin)
		if id == "thug" and d == 1:
			arm.box(Geo.at(0, -0.14, 0, 0) * Geo.at(0, -0.24, 0.2, 0, PI / 2 - 0.35) * Geo.at(0, 0.1, 0), Vector3(0.09, 0.62, 0.09), Color(0.33, 0.2, 0.11, 0))
		if id == "harbor_brute" and d == 1:
			arm.rod(Vector3(0, -0.38, -0.12), Vector3(0, -0.2, 0.55), 0.05, Shapes.WOOD, 6)
			arm.rod(Vector3(0, -0.24, 0.4), Vector3(0, -0.16, 0.72), 0.12, IRON, 7)
		if id == "black_sail" and d == 1:
			# 鉤縄
			arm.rod(Vector3(0, -0.4, -0.05), Vector3(0, -0.4, 0.3), 0.035, IRON, 5)
			for k in 7:
				var a0 := -PI / 2 + k * 0.62
				var a1 := a0 + 0.62
				arm.rod(Vector3(0, -0.27 + sin(a0) * 0.13, 0.32 + cos(a0) * 0.13), Vector3(0, -0.27 + sin(a1) * 0.13, 0.32 + cos(a1) * 0.13), 0.032, STEEL, 5)
			arm.torus(Geo.at(0.02, -0.1, 0, 0, 0, PI / 2), 0.13, 0.035, 9, 4, Color(0.5, 0.4, 0.24, 0))
		if id == "earth_sage" and d == 1:
			arm.rod(Vector3(0, -0.78, 0.06), Vector3(0, 0.36, 0.06), 0.03, Shapes.WOOD, 5)
			arm.ball(Geo.at(0, 0.38, 0.06), Vector3(0.09, 0.09, 0.09), 5, Color(0.35, 0.32, 0.28, 0))
		if id == "lancer" and d == -1:
			# 左手に立てて持つ長い槍（右手は、先頭を歩くときにランタンを持つ）
			arm.rod(Vector3(0, -0.8, 0.06), Vector3(0, 0.74, 0.06), 0.028, Shapes.WOOD, 5)
			arm.cyl(Geo.at(0, 0.72, 0.06), 0.05, 0.04, 0.05, 6, Color(0.6, 0.45, 0.16, 0))
			arm.lathe(Geo.at(0, 0.77, 0.06), [Vector2(0.03, 0.0), Vector2(0.055, 0.07), Vector2(0, 0.27)], 4, STEEL)
		if id == "storm_keeper" and d == 1:
			# 先に嵐の灯をともした長い竿
			arm.rod(Vector3(0, -0.8, 0.06), Vector3(0, 0.72, 0.06), 0.032, Shapes.WOOD, 5)
			arm.rod(Vector3(0, 0.72, 0.06), Vector3(0.24, 0.76, 0.02), 0.022, IRON, 4)
			arm.cyl(Geo.at(0.24, 0.42, 0.02), 0.12, 0.11, 0.05, 6, IRON)
			arm.cyl(Geo.at(0.24, 0.47, 0.02), 0.09, 0.09, 0.2, 6, Color(0.55, 0.92, 1.0, 1.0))
			arm.cyl(Geo.at(0.24, 0.67, 0.02), 0.13, 0.04, 0.09, 6, IRON)
		_limbs.append(_part(_body, arm, Vector3(d * 0.29 * wide, 0.83, 0)))


## 霧コウモリ: 宙に浮いて羽ばたく
func _bat(c: Color) -> void:
	kind = "bat"
	beast = true
	radius = 0.28
	tall = 1.2
	var fur := Color(c.r * 0.55 + 0.04, c.g * 0.55 + 0.05, c.b * 0.6 + 0.07, 0)
	var skin := Geo.dim(fur, 0.62)
	_body = Node3D.new()
	add_child(_body)
	var g := Geo.new()
	g.ball(Geo.at(0, 0, 0), Vector3(0.15, 0.18, 0.15), 8, fur)
	g.ball(Geo.at(0, 0.17, 0.07), Vector3(0.12, 0.11, 0.12), 8, Geo.dim(fur, 1.15))
	for d in [-1, 1]:
		g.lathe(Geo.at(d * 0.075, 0.24, 0.05, 0, 0, d * -0.25), [Vector2(0.055, 0.0), Vector2(0.045, 0.08), Vector2(0, 0.2)], 5, fur)
		g.ball(Geo.at(d * 0.05, 0.19, 0.175), Vector3(0.026, 0.03, 0.02), 5, Color(1.0, 0.75, 0.2, 1.0))
		g.box(Geo.at(d * 0.035, 0.115, 0.175), Vector3(0.018, 0.05, 0.018), Color(0.75, 0.75, 0.7, 0))
	_part(_body, g, Vector3.ZERO)
	for d in [-1, 1]:
		var inner := Geo.new()
		var outer := Geo.new()
		var wing := func(w: Geo, a: Vector3, b: Vector3, e: Vector3, col: Color) -> void:
			w.tri(a, b, e, col)
			w.tri(a, e, b, col)
		wing.call(inner, Vector3(0, 0.08, 0.06), Vector3(d * 0.34, 0.14, 0.08), Vector3(d * 0.3, -0.02, -0.24), skin)
		wing.call(inner, Vector3(0, 0.08, 0.06), Vector3(d * 0.3, -0.02, -0.24), Vector3(0, -0.02, -0.14), skin)
		inner.rod(Vector3(0, 0.08, 0.06), Vector3(d * 0.34, 0.14, 0.08), 0.02, fur, 4)
		var a := _part(_body, inner, Vector3(d * 0.11, 0.04, 0))
		wing.call(outer, Vector3.ZERO, Vector3(d * 0.38, -0.02, -0.06), Vector3(d * 0.2, -0.13, -0.3), Geo.dim(skin, 0.88))
		wing.call(outer, Vector3.ZERO, Vector3(d * 0.2, -0.13, -0.3), Vector3(d * -0.04, -0.16, -0.32), Geo.dim(skin, 1.1))
		outer.rod(Vector3.ZERO, Vector3(d * 0.38, -0.02, -0.06), 0.016, fur, 4)
		var b := _part(a, outer, Vector3(d * 0.34, 0.14, 0.08))
		_limbs.append(a)
		_limbs.append(b)


## 灯守りの人形: 頭がランタンの、ぜんまい仕掛けの真鍮の人形
func _doll(c: Color) -> void:
	kind = "doll"
	radius = 0.3
	tall = 1.35
	var brass := Color(c.r * 0.85, c.g * 0.85, c.b * 0.85, 0)
	_body = Node3D.new()
	add_child(_body)
	for d in [-1, 1]:
		var leg := Geo.new()
		leg.cyl(Geo.at(0, -0.3, 0), 0.05, 0.05, 0.32, 5, IRON)
		leg.box(Geo.at(0, -0.33, 0.04), Vector3(0.17, 0.1, 0.25), Geo.dim(brass, 0.7))
		_limbs.append(_part(self, leg, Vector3(d * 0.13, 0.38, 0)))
	var g := Geo.new()
	g.lathe(Transform3D.IDENTITY, [Vector2(0.20, 0.36), Vector2(0.29, 0.5), Vector2(0.27, 0.78), Vector2(0.14, 0.88), Vector2(0, 0.88)], 6, brass)
	g.lathe(Transform3D.IDENTITY, [Vector2(0.295, 0.55), Vector2(0.295, 0.62)], 6, Geo.dim(brass, 0.55))
	g.cyl(Geo.at(0, 0.7, 0.22, 0, PI / 2), 0.075, 0.075, 0.04, 8, IRON)
	# 頭のランタン
	g.cyl(Geo.at(0, 0.88, 0), 0.17, 0.15, 0.06, 6, IRON)
	g.cyl(Geo.at(0, 0.94, 0), 0.135, 0.135, 0.24, 6, Color(1.0, 0.72, 0.32, 0.95))
	for k in 6:
		var a := TAU * k / 6.0
		g.rod(Vector3(sin(a) * 0.155, 0.92, cos(a) * 0.155), Vector3(sin(a) * 0.155, 1.19, cos(a) * 0.155), 0.016, IRON, 3)
	g.cyl(Geo.at(0, 1.17, 0), 0.21, 0.05, 0.15, 6, Geo.dim(brass, 0.6))
	g.ball(Geo.at(0, 1.34, 0), Vector3(0.04, 0.04, 0.04), 5, brass)
	_part(_body, g, Vector3.ZERO)
	for d in [-1, 1]:
		var arm := Geo.new()
		arm.ball(Geo.at(0, 0, 0), Vector3(0.075, 0.075, 0.075), 6, IRON)
		arm.cyl(Geo.at(0, -0.36, 0), 0.04, 0.04, 0.36, 5, Geo.dim(brass, 0.75))
		arm.ball(Geo.at(0, -0.4, 0), Vector3(0.085, 0.085, 0.085), 6, Geo.dim(brass, 0.95))
		_limbs.append(_part(_body, arm, Vector3(d * 0.31, 0.76, 0)))
	# 背中のぜんまい
	var key := Geo.new()
	key.rod(Vector3.ZERO, Vector3(0, 0, -0.16), 0.025, IRON, 4)
	for d in [-1, 1]:
		key.torus(Geo.at(d * 0.085, 0, -0.19, 0, PI / 2), 0.07, 0.022, 8, 4, Geo.dim(brass, 1.1))
	_tail.append(_part(_body, key, Vector3(0, 0.66, -0.24)))


func _rat(c: Color) -> void:
	beast = true
	radius = 0.3
	tall = 0.5
	var fur := Color(c.r * 0.55 + 0.07, c.g * 0.55 + 0.05, c.b * 0.55 + 0.06, 0)
	var pink := Color(0.55, 0.30, 0.30, 0)
	_body = Node3D.new()
	add_child(_body)
	var g := Geo.new()
	g.ball(Geo.at(0, 0.27, -0.06), Vector3(0.2, 0.2, 0.34), 9, fur)
	g.ball(Geo.at(0, 0.29, -0.2), Vector3(0.21, 0.21, 0.22), 8, Geo.dim(fur, 0.9))
	g.ball(Geo.at(0, 0.31, 0.29), Vector3(0.135, 0.13, 0.19), 8, Geo.dim(fur, 1.15))
	g.ball(Geo.at(0, 0.28, 0.47), Vector3(0.035, 0.035, 0.035), 5, pink)
	for d in [-1, 1]:
		g.ball(Geo.at(d * 0.11, 0.44, 0.2, 0, -0.3), Vector3(0.075, 0.085, 0.025), 7, pink)
		g.ball(Geo.at(d * 0.085, 0.36, 0.39), Vector3(0.028, 0.032, 0.028), 5, Color(0.9, 0.16, 0.08, 0.9))
	_part(_body, g, Vector3.ZERO)
	for q in [[-0.13, 0.18], [0.13, -0.22], [0.13, 0.18], [-0.13, -0.22]]:
		var leg := Geo.new()
		leg.box(Geo.at(0, -0.07, 0), Vector3(0.06, 0.15, 0.07), Geo.dim(fur, 0.7))
		leg.box(Geo.at(0, -0.145, 0.03), Vector3(0.07, 0.03, 0.11), pink)
		_limbs.append(_part(self, leg, Vector3(q[0], 0.17, q[1])))
	var prev: Node3D = _body
	var at := Vector3(0, 0.24, -0.4)
	for k in 5:
		var t := Geo.new()
		t.rod(Vector3.ZERO, Vector3(0, 0, -0.16), 0.032 - k * 0.005, pink, 5)
		var seg := _part(prev, t, at)
		_tail.append(seg)
		prev = seg
		at = Vector3(0, 0, -0.155)


## 毎コマの動き。speed は今の速さ（歩かなければ 0）
func animate(dt: float, speed: float) -> void:
	if still:
		return
	_pace = lerpf(_pace, clampf(speed / 4.0, 0.0, 1.3), minf(dt * 12.0, 1.0))
	_phase += dt * (2.2 + speed * (3.4 if beast else 2.35))
	var s := sin(_phase)
	var walk := _pace * 0.85
	if kind == "bat":
		_flap += dt * (13.0 + speed * 1.5)
		var f := sin(_flap)
		_body.position.y = 0.92 + sin(_phase * 0.55) * 0.1 - f * 0.045
		_body.rotation.x = 0.15 + 0.12 * _pace
		for i in 2:
			var d := -1.0 if i == 0 else 1.0
			_limbs[i * 2].rotation.z = d * (f * 0.75 + 0.1)
			_limbs[i * 2 + 1].rotation.z = d * (sin(_flap - 0.9) * 0.6 - 0.1)
		return
	if kind == "doll":
		# かくかくと左右に揺れて歩く。背中のぜんまいが回る
		var t := signf(s) * pow(absf(s), 0.5)
		_limbs[0].rotation.x = t * walk * 0.6
		_limbs[1].rotation.x = -t * walk * 0.6
		_limbs[2].rotation.x = -t * walk * 0.5 - 0.15
		_limbs[3].rotation.x = t * walk * 0.5 - 0.15
		_body.rotation.z = t * 0.09 * _pace
		_body.rotation.y = sin(_phase * 0.35) * 0.12 * (1.0 - _pace)
		_tail[0].rotation.z += dt * (0.8 + speed)
		return
	if beast:
		for i in _limbs.size():
			_limbs[i].rotation.x = s * walk * (1.0 if i < 2 else -1.0)
		_body.position.y = absf(s) * 0.04 * _pace + sin(_phase * 0.5) * 0.008
		_body.rotation.x = sin(_phase * 2.0) * 0.06 * _pace
		for i in _tail.size():
			_tail[i].rotation.y = sin(_phase * 0.7 - i * 0.9) * 0.28
			_tail[i].rotation.x = 0.1 if i == 0 else -0.05
		return
	_limbs[0].rotation.x = s * walk
	_limbs[1].rotation.x = -s * walk
	_limbs[2].rotation.x = -s * walk * 0.8
	_limbs[3].rotation.x = s * walk * 0.8 if _lift <= 0.0 else -0.9
	_body.position.y = absf(cos(_phase)) * 0.05 * _pace + sin(_phase * 0.6) * 0.008 * (1.0 - _pace)
	_body.rotation.x = 0.10 * _pace
	_body.rotation.z = s * 0.035 * _pace


## 右手にランタンを提げる（先頭の仲間）。灯りの場所を返すための節を返す
func carry_lantern(glow: Node3D) -> void:
	_lift = 1.0
	var g := Geo.new()
	g.rod(Vector3(0, 0.0, 0), Vector3(0, -0.12, 0), 0.012, IRON, 3)
	Shapes.lantern(g, Geo.at(0, -0.5, 0) * Transform3D(Basis.from_scale(Vector3.ONE * 0.9), Vector3.ZERO))
	var hold := Node3D.new()
	hold.position = Vector3(0, -0.38, 0)
	hold.rotation.x = 0.9
	_limbs[3].add_child(hold)
	_part(hold, g, Vector3.ZERO)
	glow.position = Vector3(0, -0.36, 0)
	hold.add_child(glow)
