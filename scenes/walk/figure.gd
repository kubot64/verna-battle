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
## 動き方: ""（人かネズミ）、"bat"、"doll"、"crab"、"jaw"、"assembler" など
var kind := ""
var _mat: Material
var _body: Node3D
var _limbs: Array[Node3D] = []
var _tail: Array[Node3D] = []
## 背中のぜんまいの鍵（あれば回りつづける）
var _key: Node3D
var _phase := 0.0
var _pace := 0.0
var _lift := 0.0
var _flap := 0.0
## 向きを変えるとき、体はそのままで頭だけ動かす（大顎の主）
var rooted := false
## 水の中から出てくる度合い。up が目指す値
var up := 1.0
var _risen := 1.0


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
		"canal_crab":
			_crab(c)
		"great_jaw":
			_jaw(c)
		"rock_lizard":
			_lizard(c)
		"cave_spider":
			_spider(c)
		"rock_mole":
			_mole(c)
		"snow_wolf":
			_wolf(c, false)
		"ice_wolf":
			_wolf(c, true)
		"frost_wisp":
			_wisp(c)
		"stone_doll":
			_golem(c, false)
		"seal_sentinel":
			_golem(c, true)
		"crystal_mite":
			_mite(c)
		"stone_guardian":
			_guardian(c)
		"windup_rat":
			_windup(c)
		"assembly_doll":
			_assembled(c)
		"mender":
			_mender(c)
		"stoker":
			_stoker(c)
		"assembler":
			_assembler(c)
		"crystal":
			var g := Geo.new()
			_gems(g, Transform3D.IDENTITY, 1.05, c, 0.75)
			_part(self, g, Vector3.ZERO)
			still = true
			radius = 0.5
			tall = 1.7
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
		"canal_thief":
			# 水路の盗賊: 紫の頭巾と口もとの布、濡れた短い外套
			g.lathe(Geo.at(head.x, head.y, head.z - 0.03, 0, -0.2), [Vector2(0.262, -0.18), Vector2(0.262, 0.05), Vector2(0.18, 0.2), Vector2(0.05, 0.31), Vector2(0, 0.33)], 9, c)
			g.box(Geo.at(0, head.y - 0.1, head.z + 0.135), Vector3(0.3, 0.15, 0.15), Geo.dim(c, 0.55))
			g.lathe(Geo.at(0, 0, -0.03), [Vector2(0.36, 0.3), Vector2(0.27, 0.72), Vector2(0.15, 0.93)], 8, Geo.dim(c, 0.72), null, 0.8)
			g.rod(Vector3(-0.2, 0.52, 0.2), Vector3(0.22, 0.86, 0.17), 0.03, Color(0.5, 0.36, 0.16, 0))
			g.torus(Geo.at(0.24, 0.5, -0.08, 0, PI / 2), 0.13, 0.03, 9, 4, Color(0.5, 0.4, 0.24, 0))
			sleeve = Geo.dim(c, 0.85)
		"mine_bandit":
			# 坑道崩れ: ろうそくを立てた鉄帽、すすけた前掛け、つるはし
			g.lathe(Geo.at(head.x, head.y + 0.05, head.z), [Vector2(0.285, 0.0), Vector2(0.24, 0.03), Vector2(0.225, 0.11), Vector2(0.13, 0.2), Vector2(0, 0.225)], 9, Geo.dim(STEEL, 0.55))
			g.cyl(Geo.at(0, head.y + 0.12, head.z + 0.21), 0.04, 0.04, 0.09, 6, Color(0.7, 0.66, 0.55, 0))
			g.lathe(Geo.at(0, head.y + 0.21, head.z + 0.21), [Vector2(0.03, 0.0), Vector2(0.035, 0.04), Vector2(0, 0.12)], 5, Color(1.0, 0.62, 0.2, 1.0))
			g.box(Geo.at(0, head.y - 0.13, head.z + 0.14), Vector3(0.27, 0.15, 0.13), Color(0.13, 0.08, 0.05, 0))
			g.box(Geo.at(0, 0.6, 0.155), Vector3(0.3, 0.42, 0.05), Geo.dim(LEATHER, 0.8))
			g.lathe(Geo.at(0, 0, 0), [Vector2(0.27, 0.24), Vector2(0.225, 0.5)], 8, Geo.dim(c, 0.6), null, 0.82)
			g.torus(Geo.at(-0.02, 0.72, 0, 0.0, 0.15, 0.85), 0.27, 0.035, 10, 4, Color(0.5, 0.4, 0.24, 0))
			sleeve = Geo.dim(c, 0.8)
		"pass_bandit":
			# 峠の山賊: 毛皮の帽子と肩掛け、口もとの布、背のかんじき
			var fur := Color(0.50, 0.44, 0.38, 0)
			g.lathe(Geo.at(head.x, head.y + 0.03, head.z - 0.01), [Vector2(0.285, -0.03), Vector2(0.295, 0.08), Vector2(0.22, 0.13)], 9, fur)
			g.lathe(Geo.at(head.x, head.y + 0.12, head.z - 0.01), [Vector2(0.225, 0.0), Vector2(0.17, 0.12), Vector2(0, 0.17)], 9, Geo.dim(c, 0.8))
			for d in [-1, 1]:
				g.box(Geo.at(d * 0.225, head.y - 0.06, head.z), Vector3(0.07, 0.2, 0.15), Geo.dim(fur, 0.85))
			g.box(Geo.at(0, head.y - 0.11, head.z + 0.145), Vector3(0.27, 0.13, 0.13), Geo.dim(c, 1.15))
			g.lathe(Geo.at(0, 0, 0), [Vector2(0.37, 0.62), Vector2(0.36, 0.72), Vector2(0.2, 0.93)], 9, fur, null, 0.85)
			g.lathe(Geo.at(0, 0, 0), [Vector2(0.30, 0.2), Vector2(0.23, 0.5)], 8, Geo.dim(c, 0.75), null, 0.84)
			g.torus(Geo.at(0.05, 0.66, -0.27, 0, PI / 2 + 0.15, 0.4), 0.19, 0.022, 10, 4, Color(0.42, 0.29, 0.17, 0))
			g.rod(Vector3(-0.12, 0.62, -0.28), Vector3(0.22, 0.7, -0.29), 0.015, Color(0.42, 0.29, 0.17, 0))
			g.rod(Vector3(0.02, 0.5, -0.27), Vector3(0.1, 0.82, -0.3), 0.015, Color(0.42, 0.29, 0.17, 0))
			sleeve = Geo.dim(c, 0.85)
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
		if id == "canal_thief" and d == 1:
			# 反った短い刀
			arm.rod(Vector3(0, -0.4, 0.02), Vector3(0, -0.36, 0.14), 0.03, LEATHER)
			arm.rod(Vector3(0, -0.36, 0.14), Vector3(0, -0.28, 0.4), 0.032, STEEL, 4)
			arm.rod(Vector3(0, -0.28, 0.4), Vector3(0, -0.14, 0.58), 0.022, STEEL, 4)
		if id == "mine_bandit" and d == 1:
			# つるはし
			arm.rod(Vector3(0, -0.42, -0.2), Vector3(0, -0.26, 0.56), 0.03, Shapes.WOOD, 5)
			for q in [[0.0, 0.0, 0.17, 0.035], [0.17, 0.035, 0.32, 0.12]]:
				for e in [-1, 1]:
					arm.rod(Vector3(0, -0.27 + e * q[0], 0.52 - q[1]), Vector3(0, -0.27 + e * q[2], 0.52 - q[3]), 0.034 - q[0] * 0.08, STEEL, 4)
		if id == "pass_bandit" and d == 1:
			# 幅の広い鉈
			arm.rod(Vector3(0, -0.41, -0.02), Vector3(0, -0.36, 0.16), 0.032, LEATHER)
			arm.box(Geo.at(0, -0.29, 0.36, 0, -0.3), Vector3(0.03, 0.13, 0.42), STEEL)
			arm.box(Geo.at(0, -0.21, 0.57, 0, -0.75), Vector3(0.03, 0.11, 0.12), STEEL)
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


## 運河ガニ: 藻とフジツボの付いた硬い殻、片方だけ大きなはさみ
func _crab(c: Color) -> void:
	kind = "crab"
	beast = true
	radius = 0.48
	tall = 0.62
	_body = Node3D.new()
	add_child(_body)
	var g := Geo.new()
	g.lathe(Geo.at(0, 0.18, 0), [Vector2(0.24, 0.0), Vector2(0.46, 0.13), Vector2(0.44, 0.22), Vector2(0.27, 0.36), Vector2(0, 0.41)], 9, c, null, 0.74)
	g.lathe(Geo.at(0, 0.17, 0), [Vector2(0, 0.0), Vector2(0.3, 0.02), Vector2(0.455, 0.12)], 9, Color(0.55, 0.40, 0.28, 0), null, 0.74)
	for q in [[-0.2, 0.47, -0.1, 0.07], [0.16, 0.5, -0.12, 0.09], [0.02, 0.55, 0.04, 0.06], [0.28, 0.42, 0.05, 0.05]]:
		g.cyl(Geo.at(q[0], q[1], q[2]), q[3], q[3] * 0.6, 0.06, 6, Color(0.62, 0.62, 0.55, 0))
	g.ball(Geo.at(-0.22, 0.46, 0.1), Vector3(0.14, 0.05, 0.1), 6, Color(0.12, 0.26, 0.10, 0))
	for d in [-1, 1]:
		g.rod(Vector3(d * 0.12, 0.38, 0.28), Vector3(d * 0.14, 0.55, 0.36), 0.026, Geo.dim(c, 0.8))
		g.ball(Geo.at(d * 0.14, 0.58, 0.37), Vector3(0.05, 0.05, 0.05), 6, Color(1.0, 0.82, 0.35, 0.9))
	_part(_body, g, Vector3.ZERO)
	for d in [-1, 1]:
		for k in 3:
			var leg := Geo.new()
			var out := Vector3(d * 0.27, 0.12, 0)
			leg.rod(Vector3.ZERO, out, 0.045, Geo.dim(c, 0.85), 5)
			leg.rod(out, out + Vector3(d * 0.12, -0.36, 0), 0.034, Geo.dim(c, 0.7), 4)
			var n := _part(_body, leg, Vector3(d * 0.33, 0.24, 0.12 - k * 0.17))
			n.rotation.y = d * (k - 1) * 0.42
			_limbs.append(n)
	for d in [-1, 1]:
		var s := 1.35 if d == 1 else 0.85
		var arm := Geo.new()
		arm.rod(Vector3.ZERO, Vector3(d * 0.12, 0.02, 0.2), 0.06, Geo.dim(c, 0.9), 5)
		var h := Geo.at(d * 0.1, 0.05, 0.34)
		arm.ball(h, Vector3(0.11, 0.12, 0.16) * s, 7, Geo.dim(c, 1.15))
		arm.lathe(h * Geo.at(d * 0.055 * s, 0, 0.1 * s, 0, PI / 2 - 0.1), [Vector2(0.065 * s, 0.0), Vector2(0.05 * s, 0.14 * s), Vector2(0, 0.27 * s)], 5, Geo.dim(c, 1.3))
		arm.lathe(h * Geo.at(-d * 0.055 * s, 0, 0.1 * s, 0, PI / 2 + 0.1), [Vector2(0.05 * s, 0.0), Vector2(0.04 * s, 0.12 * s), Vector2(0, 0.24 * s)], 5, Geo.dim(c, 1.05))
		_tail.append(_part(_body, arm, Vector3(d * 0.3, 0.32, 0.2)))


## 大顎の主: 沈んだ通りに住みついた、小舟より大きなワニ。水から石の広場へ、頭と前足を乗せている
func _jaw(c: Color) -> void:
	kind = "jaw"
	rooted = true
	radius = 1.5
	tall = 1.9
	up = 0.0
	_risen = 0.0
	var skin := Geo.dim(c, 1.15)
	var belly := Color(0.40, 0.42, 0.24, 0)
	var bone := Color(0.72, 0.68, 0.52, 0)
	_body = Node3D.new()
	add_child(_body)
	# 胴と尾: 後ろへいくほど水に沈む
	var line := [[-0.2, 0.55, 0.95, 0.72], [-1.4, 0.42, 1.35, 0.95], [-3.0, 0.05, 1.5, 1.0], [-4.6, -0.42, 1.25, 0.9], [-6.0, -0.75, 0.85, 0.72], [-7.4, -0.85, 0.55, 0.6], [-8.8, -0.75, 0.34, 0.5], [-10.2, -0.5, 0.12, 0.3]]
	var g := Geo.new()
	for k in line.size() - 1:
		var a: Array = line[k]
		var b: Array = line[k + 1]
		_tube(g, Vector3(0, a[1], a[0]), Vector2(a[2], a[3]), Vector3(0, b[1], b[0]), Vector2(b[2], b[3]), skin, belly)
		# 背の2列のとげ
		for j in 3:
			var t := (j + 0.5) / 3.0
			var z: float = lerpf(a[0], b[0], t)
			var y: float = lerpf(a[1] + a[3], b[1] + b[3], t) - 0.06
			var w: float = lerpf(a[2], b[2], t)
			var h := 0.34 if k < 4 else 0.42
			for d in [-1, 1]:
				var x: float = d * w * 0.34
				g.lathe(Geo.at(x, y - 0.03, z, 0, -0.35), [Vector2(0.17, 0.0), Vector2(0.1, h * 0.5), Vector2(0, h)], 4, Geo.dim(skin, 0.62))
	# 背に刺さったままの、曲がった街灯
	g.rod(Vector3(0.5, 1.1, -2.6), Vector3(0.95, 2.5, -2.9), 0.06, IRON, 6)
	g.rod(Vector3(0.95, 2.5, -2.9), Vector3(1.35, 2.75, -2.6), 0.045, IRON, 5)
	g.lathe(Geo.at(1.4, 2.28, -2.55), [Vector2(0.09, 0.0), Vector2(0.19, 0.38)], 6, Color(0.42, 1.0, 0.62, 0.95))
	g.lathe(Geo.at(1.4, 2.66, -2.55), [Vector2(0.24, 0.0), Vector2(0, 0.24)], 6, IRON)
	_part(_body, g, Vector3.ZERO)
	# 前足
	for d in [-1, 1]:
		var leg := Geo.new()
		leg.rod(Vector3.ZERO, Vector3(d * 0.62, -0.12, 0.25), 0.32, Geo.dim(skin, 0.95), 7)
		leg.rod(Vector3(d * 0.62, -0.12, 0.25), Vector3(d * 0.72, -0.5, 0.55), 0.24, skin, 7)
		for k in 4:
			var a := -0.55 + k * 0.36
			leg.rod(Vector3(d * 0.72, -0.5, 0.55), Vector3(d * 0.72 + sin(a) * 0.42, -0.56, 0.6 + cos(a) * 0.42), 0.09, Geo.dim(skin, 1.1), 5)
			leg.lathe(Geo.at(d * 0.72 + sin(a) * 0.42, -0.56, 0.6 + cos(a) * 0.42, a, PI / 2 + 0.2), [Vector2(0.06, 0.0), Vector2(0, 0.2)], 4, bone)
		_limbs.append(_part(_body, leg, Vector3(d * 0.85, 0.66, -0.85)))
	# 頭（上あご）と下あご
	var head := Node3D.new()
	head.position = Vector3(0, 0.78, -0.35)
	_body.add_child(head)
	var u := Geo.new()
	_tube(u, Vector3(0, 0.12, -0.5), Vector2(0.86, 0.52), Vector3(0, 0.16, 0.45), Vector2(0.78, 0.42), skin, Color(0.34, 0.08, 0.07, 0))
	_tube(u, Vector3(0, 0.16, 0.45), Vector2(0.78, 0.42), Vector3(0, 0.10, 1.5), Vector2(0.5, 0.25), Geo.dim(skin, 1.06), Color(0.34, 0.08, 0.07, 0))
	_tube(u, Vector3(0, 0.10, 1.5), Vector2(0.5, 0.25), Vector3(0, 0.10, 2.15), Vector2(0.47, 0.24), Geo.dim(skin, 1.1), Color(0.34, 0.08, 0.07, 0))
	_tube(u, Vector3(0, 0.10, 2.15), Vector2(0.47, 0.24), Vector3(0, 0.06, 2.4), Vector2(0.2, 0.1), Geo.dim(skin, 1.1), skin)
	for d in [-1, 1]:
		u.ball(Geo.at(d * 0.46, 0.6, 0.18), Vector3(0.24, 0.23, 0.3), 8, Geo.dim(skin, 0.9))
		u.ball(Geo.at(d * 0.55, 0.64, 0.32), Vector3(0.135, 0.14, 0.15), 8, Color(1.0, 0.86, 0.25, 1.0))
		u.box(Geo.at(d * 0.585, 0.65, 0.45), Vector3(0.045, 0.2, 0.05), Color(0.02, 0.02, 0.02, 0))
		u.ball(Geo.at(d * 0.18, 0.35, 2.1), Vector3(0.12, 0.09, 0.14), 6, Geo.dim(skin, 0.8))
		for k in 9:
			var z := 0.5 + k * 0.21
			var w := lerpf(0.72, 0.42, clampf(k / 5.0, 0, 1))
			u.lathe(Geo.at(d * w, -0.06, z, 0, PI, 0), [Vector2(0.07, 0.0), Vector2(0.055, 0.12), Vector2(0, 0.3 if k % 3 == 1 else 0.21)], 5, bone)
	for k in 5:
		u.lathe(Geo.at(-0.3 + 0.15 * k, 0.34 + 0.02 * k, 0.7 + (k % 2) * 0.35), [Vector2(0.08, 0.0), Vector2(0, 0.1)], 4, Geo.dim(skin, 0.7))
	_part(head, u, Vector3.ZERO)
	var l := Geo.new()
	_tube(l, Vector3(0, -0.16, -0.45), Vector2(0.8, 0.22), Vector3(0, -0.16, 0.9), Vector2(0.62, 0.2), belly, belly, Color(0.42, 0.10, 0.09, 0))
	_tube(l, Vector3(0, -0.16, 0.9), Vector2(0.62, 0.2), Vector3(0, -0.12, 2.15), Vector2(0.38, 0.14), belly, belly, Color(0.42, 0.10, 0.09, 0))
	for d in [-1, 1]:
		for k in 8:
			var z := 0.62 + k * 0.21
			l.lathe(Geo.at(d * lerpf(0.6, 0.32, k / 7.0), 0.0, z), [Vector2(0.06, 0.0), Vector2(0.05, 0.1), Vector2(0, 0.28 if k % 3 == 2 else 0.18)], 5, bone)
	_tail.append(_part(head, l, Vector3(0, -0.08, 0)))
	_tail.append(head)
	_body.position.y = -3.2


## 断面が横長の八角の筒（胴・あご）。上と下で色を変える
func _tube(g: Geo, a: Vector3, ra: Vector2, b: Vector3, rb: Vector2, top: Color, low: Color, lid = null) -> void:
	for i in 8:
		var t0 := TAU * (i + 0.5) / 8.0
		var t1 := TAU * (i + 1.5) / 8.0
		var p0 := a + Vector3(cos(t0) * ra.x, sin(t0) * ra.y, 0)
		var p1 := a + Vector3(cos(t1) * ra.x, sin(t1) * ra.y, 0)
		var q0 := b + Vector3(cos(t0) * rb.x, sin(t0) * rb.y, 0)
		var q1 := b + Vector3(cos(t1) * rb.x, sin(t1) * rb.y, 0)
		var up_side := sin((t0 + t1) / 2.0)
		var c := top if up_side > -0.3 else low
		if lid != null and up_side > 0.5:
			c = lid
		# b が手前（+z）でも奥でも、外を向ける
		if b.z > a.z:
			g.quad(p1, p0, q0, q1, Geo.dim(c, 1.0 + 0.08 * (i % 2)))
		else:
			g.quad(p0, p1, q1, q0, Geo.dim(c, 1.0 + 0.08 * (i % 2)))
		for e in [[a, p0, p1, b.z > a.z], [b, q0, q1, b.z < a.z]]:
			if e[3]:
				g.tri(e[0], e[2], e[1], Geo.dim(c, 0.8))
			else:
				g.tri(e[0], e[1], e[2], Geo.dim(c, 0.8))


## 頭だけを相手へ向ける（rooted のとき）。to は自分から見た相手の向き
func aim(to: Vector2, k: float) -> void:
	var a := wrapf(atan2(to.x, to.y) - rotation.y, -PI, PI)
	var head := _tail[1]
	head.rotation.y = lerp_angle(head.rotation.y, clampf(a, -0.55, 0.55), k)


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


## 岩トカゲ: 石の板をよろいのように背負った、低く長い体
func _lizard(c: Color) -> void:
	kind = "lizard"
	beast = true
	radius = 0.42
	tall = 0.6
	var skin := Geo.dim(c, 0.9)
	var plate := Color(0.36, 0.335, 0.30, 0)
	_body = Node3D.new()
	add_child(_body)
	var g := Geo.new()
	g.ball(Geo.at(0, 0.27, 0.0), Vector3(0.27, 0.18, 0.46), 9, skin)
	g.ball(Geo.at(0, 0.25, -0.28), Vector3(0.23, 0.16, 0.3), 8, Geo.dim(skin, 0.9))
	# 首と、平たい頭
	g.ball(Geo.at(0, 0.32, 0.5), Vector3(0.18, 0.13, 0.22), 8, Geo.dim(skin, 1.1))
	g.box(Geo.at(0, 0.29, 0.66), Vector3(0.24, 0.1, 0.2), Geo.dim(skin, 1.15))
	for d in [-1, 1]:
		g.ball(Geo.at(d * 0.13, 0.41, 0.55), Vector3(0.045, 0.045, 0.045), 6, Color(1.0, 0.68, 0.16, 1.0))
		g.lathe(Geo.at(d * 0.14, 0.36, 0.36, 0, -0.9, d * -0.5), [Vector2(0.05, 0.0), Vector2(0, 0.2)], 4, plate)
	# 背の岩の板
	for k in 5:
		var z := 0.26 - k * 0.19
		var s := 1.0 - absf(k - 1.5) * 0.13
		for d in [-1, 1]:
			g.lathe(Geo.at(d * 0.12 * s, 0.36 + 0.05 * s, z, 0.4 * d, -0.35, d * -0.35), [Vector2(0.15 * s, 0.0), Vector2(0.12 * s, 0.09), Vector2(0.03, 0.2 * s)], 5, Geo.dim(plate, 0.85 + 0.12 * (k % 3)))
	_part(_body, g, Vector3.ZERO)
	for q in [[-0.22, 0.24], [0.22, 0.24], [-0.21, -0.22], [0.21, -0.22]]:
		var leg := Geo.new()
		var e := Vector3(signf(q[0]) * 0.2, -0.04, 0.03)
		leg.rod(Vector3.ZERO, e, 0.065, Geo.dim(skin, 0.95), 5)
		leg.rod(e, e + Vector3(signf(q[0]) * 0.03, -0.17, 0.04), 0.055, skin, 5)
		leg.box(Geo.at(e.x + signf(q[0]) * 0.04, -0.215, 0.12), Vector3(0.14, 0.05, 0.17), Geo.dim(skin, 0.8))
		_limbs.append(_part(_body, leg, Vector3(q[0], 0.24, q[1])))
	var prev: Node3D = _body
	var at := Vector3(0, 0.25, -0.5)
	for k in 4:
		var t := Geo.new()
		t.rod(Vector3.ZERO, Vector3(0, -0.02, -0.24), 0.13 - k * 0.03, Geo.dim(skin, 0.9), 6)
		t.lathe(Geo.at(0, 0.08 - k * 0.02, -0.1, 0, -0.4), [Vector2(0.075 - k * 0.012, 0.0), Vector2(0, 0.14)], 4, plate)
		var seg := _part(prev, t, at)
		_tail.append(seg)
		prev = seg
		at = Vector3(0, -0.02, -0.22)


## 穴グモ: 丸い腹に白い輪の模様、8本の長い脚
func _spider(c: Color) -> void:
	kind = "spider"
	beast = true
	radius = 0.42
	tall = 0.7
	var fur := Geo.dim(c, 0.62)
	_body = Node3D.new()
	add_child(_body)
	var g := Geo.new()
	g.ball(Geo.at(0, 0.46, -0.3, 0, 0.25), Vector3(0.28, 0.26, 0.33), 10, fur)
	g.torus(Geo.at(0, 0.62, -0.36, 0, 0.35), 0.11, 0.03, 10, 4, Color(0.72, 0.68, 0.60, 0))
	g.ball(Geo.at(0, 0.66, -0.35), Vector3(0.045, 0.04, 0.045), 5, Color(0.8, 0.30, 0.16, 0.25))
	g.ball(Geo.at(0, 0.37, 0.1), Vector3(0.18, 0.15, 0.2), 8, Geo.dim(fur, 1.25))
	for q in [[0.05, 0.43, 0.26, 0.036], [0.12, 0.44, 0.21, 0.026], [0.04, 0.5, 0.22, 0.022]]:
		for d in [-1, 1]:
			g.ball(Geo.at(d * q[0], q[1], q[2]), Vector3.ONE * q[3], 5, Color(1.0, 0.25, 0.12, 1.0))
	for d in [-1, 1]:
		g.rod(Vector3(d * 0.06, 0.3, 0.26), Vector3(d * 0.05, 0.18, 0.33), 0.03, Color(0.72, 0.62, 0.48, 0), 4)
	_part(_body, g, Vector3.ZERO)
	for k in 4:
		for d in [-1, 1]:
			var leg := Geo.new()
			var knee := Vector3(d * 0.3, 0.27, 0)
			var foot := Vector3(d * 0.62, -0.36, 0)
			leg.rod(Vector3.ZERO, knee, 0.04, Geo.dim(fur, 1.3), 5)
			leg.rod(knee, knee.lerp(foot, 0.55), 0.032, Geo.dim(fur, 0.95), 4)
			leg.rod(knee.lerp(foot, 0.55), foot, 0.024, Geo.dim(fur, 1.5), 4)
			var n := _part(_body, leg, Vector3(d * 0.12, 0.37, 0.18 - k * 0.09))
			n.rotation.y = d * (k - 1.4) * 0.48
			n.set_meta("a", n.rotation.y)
			_limbs.append(n)


## 岩喰いモグラ: 地面を割って上半身を出す。岩のついた背、大きな鉤爪、星の形の鼻
func _mole(c: Color) -> void:
	kind = "mole"
	rooted = true
	radius = 1.35
	tall = 2.6
	up = 0.0
	_risen = 0.0
	var fur := Geo.dim(c, 0.72)
	var pink := Color(0.62, 0.30, 0.27, 0)
	var claw := Color(0.74, 0.68, 0.55, 0)
	var stone := Color(0.33, 0.29, 0.255, 0)
	# 掘り上げた土と岩の輪（これは地面に残る）
	var ring := Geo.new()
	for k in 17:
		var a := TAU * k / 17.0
		var s := 0.42 + 0.22 * absf(sin(k * 2.3))
		ring.lathe(Geo.at(sin(a) * 1.62, -0.08, cos(a) * 1.62, k * 1.3, 0.25 * sin(k), 0.2), [Vector2(s, 0.0), Vector2(s * 0.85, s * 0.6), Vector2(0, s * 1.05)], 5, Geo.dim(stone, 0.8 + 0.25 * (k % 3)))
	ring.cyl(Geo.at(0, 0.0, 0), 1.5, 1.35, 0.04, 14, Color(0.05, 0.038, 0.03, 0))
	_part(self, ring, Vector3.ZERO)
	_body = Node3D.new()
	add_child(_body)
	var g := Geo.new()
	g.lathe(Transform3D.IDENTITY, [Vector2(1.2, -1.2), Vector2(1.32, 0.0), Vector2(1.24, 0.9), Vector2(0.92, 1.65), Vector2(0.4, 2.02), Vector2(0, 2.08)], 12, fur, Geo.dim(fur, 0.9), 0.86)
	g.lathe(Geo.at(0, 0, 0.16), [Vector2(0.86, -0.4), Vector2(0.98, 0.4), Vector2(0.7, 1.15), Vector2(0, 1.35)], 10, Color(0.42, 0.33, 0.24, 0), null, 0.95)
	# 背と肩に食いこんだ岩と、銅の鉱石
	for q in [[-0.75, 1.35, -0.45, 0.5], [0.7, 1.45, -0.5, 0.55], [0.0, 1.85, -0.55, 0.52], [-1.05, 0.75, -0.3, 0.42], [1.1, 0.8, -0.25, 0.4], [0.35, 1.2, -0.85, 0.5], [-0.4, 1.0, -0.9, 0.45]]:
		var b := Geo.at(q[0], q[1], q[2], q[0] * 3.0, -0.7, -q[0] * 0.6)
		g.lathe(b, [Vector2(q[3], -0.1), Vector2(q[3] * 0.8, q[3] * 0.55), Vector2(q[3] * 0.25, q[3] * 1.15), Vector2(0, q[3] * 1.2)], 6, Geo.dim(stone, 1.15))
		g.lathe(b * Geo.at(q[3] * 0.35, q[3] * 0.4, q[3] * 0.3, 0, 0.4), [Vector2(0.12, 0.0), Vector2(0, 0.3)], 4, Color(0.75, 0.42, 0.16, 0.12))
	_part(_body, g, Vector3.ZERO)
	# 腕と鉤爪
	for d in [-1, 1]:
		var arm := Geo.new()
		arm.rod(Vector3.ZERO, Vector3(d * 0.42, -0.35, 0.5), 0.36, Geo.dim(fur, 1.05), 8)
		var h := Geo.at(d * 0.5, -0.42, 0.82, d * -0.25, 0.35)
		arm.ball(h, Vector3(0.46, 0.2, 0.36), 9, pink)
		for k in 5:
			var a := (k - 2) * 0.27
			var b := h * Geo.at(sin(a) * 0.4, 0.0, 0.18 + cos(a) * 0.12, a)
			arm.lathe(b * Geo.at(0, 0, 0, 0, PI / 2 - 0.25), [Vector2(0.105, 0.0), Vector2(0.09, 0.3), Vector2(0, 0.72 - absf(k - 2) * 0.08)], 5, claw)
		_limbs.append(_part(_body, arm, Vector3(d * 0.98, 1.05, 0.2)))
	# 頭。とがった鼻先に、星の形のひげ
	var head := Node3D.new()
	head.position = Vector3(0, 1.5, 0.45)
	_body.add_child(head)
	var u := Geo.new()
	u.ball(Geo.at(0, 0.12, 0.05), Vector3(0.66, 0.56, 0.62), 10, Geo.dim(fur, 1.12))
	u.lathe(Geo.at(0, 0.0, 0.4, 0, PI / 2 + 0.1), [Vector2(0.44, 0.0), Vector2(0.3, 0.42), Vector2(0.17, 0.72), Vector2(0, 0.76)], 9, Geo.dim(fur, 1.2))
	u.ball(Geo.at(0, -0.08, 1.15), Vector3(0.17, 0.17, 0.13), 7, pink)
	for k in 11:
		var a := TAU * k / 11.0
		var b := Geo.at(0, -0.08, 1.17, 0, 0, a) * Geo.at(0, 0.13, 0, 0, 0.5)
		u.lathe(b, [Vector2(0.055, 0.0), Vector2(0.04, 0.16), Vector2(0, 0.26)], 4, Geo.dim(pink, 1.15 if k % 2 else 0.95))
	for d in [-1, 1]:
		u.ball(Geo.at(d * 0.36, 0.33, 0.5), Vector3(0.085, 0.075, 0.07), 6, Color(1.0, 0.55, 0.12, 1.0))
		u.box(Geo.at(d * 0.36, 0.45, 0.47, 0, 0.3, d * 0.4), Vector3(0.3, 0.08, 0.16), Geo.dim(fur, 0.7))
		# 大きな前歯
		u.box(Geo.at(d * 0.085, -0.36, 0.9, 0, 0.2), Vector3(0.14, 0.32, 0.08), claw)
	_part(head, u, Vector3.ZERO)
	_tail.append(head)
	_tail.append(head)
	_body.position.y = -3.4


## 雪狼: 厚い首の毛と、ふさふさの尾。boss は氷の牙ととげを生やした大狼
func _wolf(c: Color, boss: bool) -> void:
	beast = true
	kind = "wolf"
	radius = 1.15 if boss else 0.38
	tall = 2.9 if boss else 0.95
	if boss:
		scale = Vector3.ONE * 2.95
	# 雪の上でも形が分かるよう、背は濃い灰色、首と足先は白
	var fur := Color(c.r * 0.52, c.g * 0.52, c.b * 0.56, 0)
	var dark := Geo.dim(fur, 0.42)
	var pale := Color(0.78, 0.84, 0.92, 0)
	var ice := Color(0.55, 0.85, 1.0, 0.30)
	_body = Node3D.new()
	add_child(_body)
	var g := Geo.new()
	# 胴: 胸が厚く、腰が細い
	g.ball(Geo.at(0, 0.60, 0.16, 0, 0.1), Vector3(0.215, 0.25, 0.32), 9, fur)
	g.ball(Geo.at(0, 0.60, -0.22), Vector3(0.175, 0.19, 0.32), 8, Geo.dim(fur, 0.9))
	g.ball(Geo.at(0, 0.72, -0.02), Vector3(0.13, 0.12, 0.48), 8, dark)
	# 首まわりの毛
	for k in 9:
		var a := TAU * k / 9.0
		g.lathe(Geo.at(sin(a) * 0.13, 0.72 + cos(a) * 0.14, 0.33, 0, -PI / 2 - 0.35 + cos(a) * 0.45, -sin(a) * 0.5), [Vector2(0.11, 0.0), Vector2(0.09, 0.14), Vector2(0, 0.36)], 5, pale if k % 2 else Geo.dim(fur, 1.3))
	_part(_body, g, Vector3.ZERO)
	for q in [[-0.13, 0.3], [0.12, -0.36], [0.13, 0.3], [-0.12, -0.36]]:
		var leg := Geo.new()
		var hind: bool = q[1] < 0.0
		leg.rod(Vector3(0, 0.06, 0), Vector3(0, -0.2, -0.05 if hind else 0.02), 0.095 if hind else 0.08, Geo.dim(fur, 0.95), 6)
		leg.rod(Vector3(0, -0.2, -0.05 if hind else 0.02), Vector3(0, -0.45, 0.0), 0.048, Geo.dim(pale, 0.8), 5)
		leg.box(Geo.at(0, -0.46, 0.04), Vector3(0.1, 0.06, 0.16), pale)
		if boss:
			for e in [-1, 0, 1]:
				leg.lathe(Geo.at(e * 0.035, -0.47, 0.11, 0, PI / 2 + 0.3), [Vector2(0.018, 0.0), Vector2(0, 0.07)], 4, Color(0.75, 0.9, 1.0, 0.2))
		_limbs.append(_part(_body, leg, Vector3(q[0], 0.49, q[1])))
	# 頭
	var head := Node3D.new()
	head.position = Vector3(0, 0.86, 0.42)
	_body.add_child(head)
	var u := Geo.new()
	u.ball(Geo.at(0, 0.03, 0.05), Vector3(0.155, 0.145, 0.17), 9, Geo.dim(fur, 1.08))
	u.lathe(Geo.at(0, -0.015, 0.15, 0, PI / 2 + 0.12), [Vector2(0.095, 0.0), Vector2(0.075, 0.13), Vector2(0.05, 0.235), Vector2(0, 0.245)], 7, pale)
	u.ball(Geo.at(0, 0.0, 0.40), Vector3(0.035, 0.03, 0.03), 5, Color(0.03, 0.03, 0.05, 0))
	for d in [-1, 1]:
		u.lathe(Geo.at(d * 0.085, 0.12, 0.0, 0, -0.15, d * -0.2), [Vector2(0.06, 0.0), Vector2(0, 0.17)], 4, dark)
		u.ball(Geo.at(d * 0.075, 0.075, 0.185), Vector3(0.026, 0.024, 0.024), 5, Color(0.5, 0.95, 1.0, 1.0) if boss else Color(1.0, 0.78, 0.25, 1.0))
		if boss:
			# 上あごから垂れる、つららのような牙
			u.lathe(Geo.at(d * 0.05, -0.05, 0.31, 0, PI), [Vector2(0.022, 0.0), Vector2(0.016, 0.08), Vector2(0, 0.17)], 5, ice)
	_part(head, u, Vector3.ZERO)
	var l := Geo.new()
	l.box(Geo.at(0, -0.02, 0.1, 0, 0.08), Vector3(0.085, 0.035, 0.2), Geo.dim(fur, 0.8))
	_tail.append(_part(head, l, Vector3(0, -0.055, 0.14)))
	_tail.append(head)
	# 尾
	var t := Geo.new()
	t.lathe(Geo.at(0, 0, 0, 0, -PI / 2 - 0.55), [Vector2(0.045, 0.0), Vector2(0.105, 0.2), Vector2(0.09, 0.38), Vector2(0, 0.6)], 7, Geo.dim(fur, 0.8), pale)
	_tail.append(_part(_body, t, Vector3(0, 0.66, -0.5)))
	if boss:
		# 背と肩に生えた氷の柱
		var s := Geo.new()
		for q in [[0.0, 0.80, 0.18, 0.40, -0.35, 0.0], [-0.11, 0.76, 0.10, 0.30, -0.4, 0.45], [0.11, 0.76, 0.10, 0.30, -0.4, -0.45], [0.0, 0.80, -0.04, 0.33, -0.5, 0.05], [-0.09, 0.76, -0.14, 0.22, -0.55, 0.4], [0.09, 0.76, -0.14, 0.24, -0.55, -0.4], [0.0, 0.77, -0.28, 0.22, -0.65, 0.0], [-0.17, 0.66, 0.28, 0.22, -0.2, 0.9], [0.17, 0.66, 0.28, 0.22, -0.2, -0.9]]:
			s.lathe(Geo.at(q[0], q[1], q[2], 0.4, q[4], q[5]), [Vector2(0.05, -0.05), Vector2(0.06, q[3] * 0.45), Vector2(0, q[3])], 5, ice)
		_part(_body, s, Vector3.ZERO)


## 氷の精: 青白く光る芯と、まわりを回る氷のかけら
func _wisp(c: Color) -> void:
	kind = "wisp"
	beast = true
	radius = 0.3
	tall = 1.35
	_body = Node3D.new()
	add_child(_body)
	var glow := Color(0.62, 0.92, 1.0, 0.85)
	var ice := Color(c.r, c.g, c.b, 0.22)
	var g := Geo.new()
	g.lathe(Transform3D.IDENTITY, [Vector2(0, -0.30), Vector2(0.17, 0.0), Vector2(0.12, 0.20), Vector2(0, 0.40)], 6, glow)
	# 冷気の衣が下へ流れる
	g.lathe(Transform3D.IDENTITY, [Vector2(0.0, -0.62), Vector2(0.10, -0.40), Vector2(0.24, -0.10), Vector2(0.19, -0.04)], 7, ice)
	for d in [-1, 1]:
		g.box(Geo.at(d * 0.065, 0.06, 0.135), Vector3(0.04, 0.08, 0.03), Color(0.02, 0.06, 0.12, 0))
	_part(_body, g, Vector3.ZERO)
	for n in 2:
		var s := Geo.new()
		var count := 5 if n == 0 else 4
		for k in count:
			var a := TAU * k / count
			var d := 0.36 if n == 0 else 0.25
			s.lathe(Geo.at(sin(a) * d, 0.0 if n == 0 else 0.30, cos(a) * d, a, 0.35), [Vector2(0, -0.15), Vector2(0.055, 0.0), Vector2(0, 0.18)], 4, Color(0.70, 0.92, 1.0, 0.25))
		_tail.append(_part(_body, s, Vector3.ZERO))


## 光る結晶の房
func _gems(g: Geo, b: Transform3D, s: float, c: Color, glow: float) -> void:
	for k in 6:
		var a := TAU * k / 5.0
		var h := s * (0.72 + 0.22 * sin(k * 2.7) if k < 5 else 1.7)
		var w := s * (0.15 if k < 5 else 0.23)
		var t := b * (Geo.at(sin(a) * s * 0.25, 0, cos(a) * s * 0.25, a, 0.42) if k < 5 else Transform3D.IDENTITY)
		g.lathe(t, [Vector2(w * 0.8, 0.0), Vector2(w, h * 0.7), Vector2(0, h)], 6, Color(c.r, c.g, c.b, glow * (0.7 + 0.1 * k)), Color(c.r * 1.2, c.g * 1.1, c.b, glow))


## 切り石を重ねた体。guard は、封印の札を顔にはめた番兵で、大きな槌を持つ
func _golem(c: Color, guard: bool) -> void:
	kind = "golem"
	var s := 1.22 if guard else 1.0
	scale = Vector3.ONE * s
	radius = 0.40 * s
	tall = 1.5 * s
	var stone := Geo.dim(c, 0.95)
	var light := Color(0.35, 0.85, 1.0, 0.9)
	var red := Color(1.0, 0.45, 0.22, 0.95)
	_body = Node3D.new()
	add_child(_body)
	for d in [-1, 1]:
		var leg := Geo.new()
		leg.box(Geo.at(0, -0.14, 0), Vector3(0.24, 0.3, 0.26), Geo.dim(stone, 0.8))
		leg.box(Geo.at(0, -0.33, 0.03), Vector3(0.29, 0.14, 0.34), stone)
		_limbs.append(_part(self, leg, Vector3(d * 0.19, 0.40, 0)))
	var g := Geo.new()
	g.box(Geo.at(0, 0.52, 0), Vector3(0.52, 0.24, 0.36), Geo.dim(stone, 0.85))
	g.box(Geo.at(0, 0.84, 0, 0, 0.05), Vector3(0.74, 0.46, 0.46), stone)
	g.box(Geo.at(0.0, 1.08, -0.02), Vector3(0.62, 0.08, 0.40), Geo.dim(stone, 1.15))
	if guard:
		# 肩当てと、胸の鎖
		for d in [-1, 1]:
			g.lathe(Geo.at(d * 0.42, 1.02, 0, 0, 0, d * -0.35), [Vector2(0.25, 0.0), Vector2(0.21, 0.12), Vector2(0.06, 0.2), Vector2(0, 0.21)], 7, Geo.dim(IRON, 1.7))
		g.box(Geo.at(0, 0.84, 0.24, 0, 0, 0.75), Vector3(0.74, 0.07, 0.04), Geo.dim(IRON, 2.0))
		g.box(Geo.at(0, 0.84, 0.24, 0, 0, -0.75), Vector3(0.74, 0.07, 0.04), Geo.dim(IRON, 2.0))
		# 顔は、輪の刻まれた円い石の札
		g.cyl(Geo.at(0, 1.36, 0.02, 0, PI / 2), 0.27, 0.25, 0.14, 12, Geo.dim(stone, 1.2))
		g.torus(Geo.at(0, 1.36, 0.17, 0, PI / 2), 0.17, 0.025, 14, 4, light)
		g.ball(Geo.at(0, 1.36, 0.17), Vector3(0.05, 0.05, 0.03), 6, light)
	else:
		# 四角い頭に、片方だけ大きな目。胸には割れ目
		g.box(Geo.at(0.02, 1.30, 0.03, 0.08), Vector3(0.44, 0.36, 0.40), Geo.dim(stone, 1.1))
		g.box(Geo.at(-0.09, 1.31, 0.235, 0.08), Vector3(0.10, 0.09, 0.03), red)
		g.box(Geo.at(0.12, 1.30, 0.225, 0.08), Vector3(0.06, 0.05, 0.03), red)
		g.box(Geo.at(0.02, 1.50, 0.0, 0.2, 0.1), Vector3(0.28, 0.07, 0.26), Color(0.16, 0.24, 0.13, 0))
		for q in [[0.12, 0.92, 0.5], [0.05, 0.80, -0.5], [0.13, 0.70, 0.4]]:
			g.box(Geo.at(q[0], q[1], 0.235, 0, 0, q[2]), Vector3(0.03, 0.15, 0.02), Geo.dim(stone, 0.25))
	_part(_body, g, Vector3.ZERO)
	for d in [-1, 1]:
		var arm := Geo.new()
		arm.box(Geo.at(0, -0.12, 0), Vector3(0.2, 0.3, 0.22), Geo.dim(stone, 0.85))
		arm.box(Geo.at(0, -0.40, 0.03), Vector3(0.27, 0.34, 0.29) * (1.0 if guard else 1.18), Geo.dim(stone, 1.05))
		if guard and d == 1:
			arm.rod(Vector3(0, -0.5, -0.3), Vector3(0, -0.34, 0.72), 0.04, Shapes.WOOD, 6)
			arm.box(Geo.at(0, -0.33, 0.74, 0, -0.15), Vector3(0.28, 0.5, 0.26), Geo.dim(stone, 1.1))
			for e in [-1, 1]:
				arm.box(Geo.at(0, -0.33 + e * 0.2, 0.74, 0, -0.15), Vector3(0.31, 0.06, 0.29), Geo.dim(IRON, 2.0))
		_limbs.append(_part(_body, arm, Vector3(d * 0.5, 0.96, 0)))


## 結晶ムシ: 背に結晶の房を生やした、丸い甲虫
func _mite(c: Color) -> void:
	kind = "crab"
	beast = true
	radius = 0.40
	tall = 0.85
	var shell := Color(0.20, 0.19, 0.29, 0)
	_body = Node3D.new()
	add_child(_body)
	var g := Geo.new()
	g.lathe(Geo.at(0, 0.14, -0.05), [Vector2(0.26, 0.0), Vector2(0.36, 0.1), Vector2(0.31, 0.24), Vector2(0, 0.34)], 9, shell, Geo.dim(shell, 1.2), 1.1)
	g.ball(Geo.at(0, 0.22, 0.32), Vector3(0.17, 0.13, 0.14), 8, Geo.dim(shell, 1.4))
	for d in [-1, 1]:
		g.ball(Geo.at(d * 0.1, 0.28, 0.42), Vector3(0.045, 0.045, 0.04), 6, Color(1.0, 0.62, 0.9, 1.0))
	_gems(g, Geo.at(0, 0.40, -0.10, 0.4, -0.15), 0.34, Color(c.r, c.g, c.b, 0), 0.55)
	_part(_body, g, Vector3.ZERO)
	for d in [-1, 1]:
		for k in 3:
			var leg := Geo.new()
			var out := Vector3(d * 0.22, 0.10, 0)
			leg.rod(Vector3.ZERO, out, 0.035, Geo.dim(shell, 1.3), 5)
			leg.rod(out, out + Vector3(d * 0.10, -0.30, 0), 0.026, Geo.dim(shell, 1.1), 4)
			var n := _part(_body, leg, Vector3(d * 0.26, 0.20, 0.14 - k * 0.17))
			n.rotation.y = d * (k - 1) * 0.42
			_limbs.append(n)
	for d in [-1, 1]:
		var jaw := Geo.new()
		jaw.lathe(Geo.at(0, 0, 0, d * -0.3, PI / 2), [Vector2(0.045, 0.0), Vector2(0.04, 0.1), Vector2(0, 0.24)], 5, Color(c.r, c.g, c.b, 0.3))
		_tail.append(_part(_body, jaw, Vector3(d * 0.09, 0.22, 0.42)))


## 石の守護者: 扉の前にひざまずいて眠る、切り石の巨人。近づくと立ち上がる
func _guardian(c: Color) -> void:
	kind = "giant"
	rooted = true
	radius = 1.35
	tall = 4.0
	up = 0.0
	_risen = 0.0
	scale = Vector3.ONE * 1.12
	var stone := Color(c.r * 0.95, c.g * 0.93, c.b * 0.90, 0)
	var trim := Geo.dim(IRON, 1.7)
	var light := Color(0.36, 0.86, 1.0, 0.95)
	var box := func(g: Geo, b: Transform3D, size: Vector3, col: Color) -> void:
		g.box(b, size, col)
		g.box(b, Vector3(size.x - 0.14, size.y + 0.08, size.z - 0.14), Geo.dim(col, 1.12))
	# 足は地面に残る
	var f := Geo.new()
	for d in [-1, 1]:
		box.call(f, Geo.at(d * 0.68, 0.26, 0.18, d * 0.12), Vector3(0.82, 0.52, 1.15), Geo.dim(stone, 0.85))
		box.call(f, Geo.at(d * 0.66, 0.95, 0.0, d * 0.08), Vector3(0.66, 0.95, 0.70), stone)
	_part(self, f, Vector3.ZERO)
	_body = Node3D.new()
	add_child(_body)
	var g := Geo.new()
	box.call(g, Geo.at(0, 1.62, 0), Vector3(1.35, 0.55, 0.85), Geo.dim(stone, 0.82))
	g.box(Geo.at(0, 1.40, 0.46), Vector3(0.62, 0.75, 0.10), Color(0.30, 0.09, 0.13, 0))
	box.call(g, Geo.at(0, 2.45, 0.0, 0, 0.06), Vector3(2.05, 1.25, 1.15), stone)
	box.call(g, Geo.at(0, 3.02, -0.12), Vector3(1.55, 0.35, 0.95), Geo.dim(stone, 0.92))
	# 胸の封印。扉と同じ輪
	g.cyl(Geo.at(0, 2.45, 0.56, 0, PI / 2 + 0.06), 0.46, 0.42, 0.12, 14, Geo.dim(stone, 1.25))
	g.torus(Geo.at(0, 2.45, 0.70, 0, PI / 2), 0.30, 0.04, 16, 4, light)
	g.lathe(Geo.at(0, 2.45, 0.66, 0, PI / 2), [Vector2(0.17, 0.0), Vector2(0.12, 0.10), Vector2(0, 0.14)], 6, light)
	# ひびからもれる光
	for q in [[-0.62, 2.66, 0.5], [-0.72, 2.46, -0.4], [-0.60, 2.28, 0.6], [0.66, 2.22, -0.5], [0.76, 2.42, 0.45], [0.64, 2.68, -0.3]]:
		g.box(Geo.at(q[0], q[1], 0.60, 0, 0, q[2]), Vector3(0.045, 0.27, 0.04), Color(0.30, 0.75, 0.95, 0.55))
	# 背に負った石板と結晶
	box.call(g, Geo.at(0, 2.6, -0.72, 0, 0.1), Vector3(1.3, 1.5, 0.3), Geo.dim(stone, 0.7))
	_gems(g, Geo.at(-0.62, 3.05, -0.55, 0.5, -0.3, 0.35), 0.55, Color(0.34, 0.76, 0.95, 0), 0.45)
	_gems(g, Geo.at(0.70, 3.00, -0.50, 1.5, -0.3, -0.4), 0.42, Color(0.34, 0.76, 0.95, 0), 0.45)
	_part(_body, g, Vector3.ZERO)
	for d in [-1, 1]:
		var arm := Geo.new()
		arm.ball(Geo.at(0, 0, 0), Vector3(0.50, 0.46, 0.50), 8, Geo.dim(stone, 1.1))
		arm.torus(Geo.at(0, -0.12, 0), 0.44, 0.07, 12, 4, trim)
		box.call(arm, Geo.at(d * 0.10, -0.62, 0.06, 0, 0, d * 0.1), Vector3(0.48, 0.75, 0.52), Geo.dim(stone, 0.9))
		box.call(arm, Geo.at(d * 0.20, -1.35, 0.22, 0, -0.15), Vector3(0.68, 0.95, 0.70), stone)
		arm.box(Geo.at(d * 0.20, -1.05, 0.22, 0, -0.15), Vector3(0.76, 0.14, 0.78), trim)
		for k in 3:
			box.call(arm, Geo.at(d * 0.20 + (k - 1) * 0.23, -1.92, 0.36, 0, -0.35), Vector3(0.20, 0.34, 0.30), Geo.dim(stone, 1.1))
		_limbs.append(_part(_body, arm, Vector3(d * 1.36, 2.82, 0)))
	var head := Node3D.new()
	head.position = Vector3(0, 3.22, 0.22)
	_body.add_child(head)
	var u := Geo.new()
	box.call(u, Geo.at(0, 0.32, 0), Vector3(0.78, 0.68, 0.74), Geo.dim(stone, 1.12))
	box.call(u, Geo.at(0, 0.62, -0.02), Vector3(0.90, 0.18, 0.78), Geo.dim(stone, 0.9))
	u.box(Geo.at(0, 0.10, 0.40), Vector3(0.52, 0.24, 0.12), Geo.dim(stone, 0.8))
	for d in [-1, 1]:
		u.box(Geo.at(d * 0.19, 0.34, 0.40, 0, 0, d * -0.18), Vector3(0.24, 0.12, 0.10), light)
		# 角のように張り出した石
		u.lathe(Geo.at(d * 0.46, 0.55, -0.05, 0, 0, d * -0.75), [Vector2(0.15, 0.0), Vector2(0.11, 0.28), Vector2(0, 0.6)], 5, Geo.dim(stone, 1.2))
	_part(head, u, Vector3.ZERO)
	_tail.append(head)
	_tail.append(head)


## 歯車。面の向きが b の y
func _cog(g: Geo, b: Transform3D, n: int, rad: float, wide: float, c: Color) -> void:
	g.cyl(b * Geo.at(0, -wide / 2, 0), rad * 0.84, rad * 0.84, wide, n * 2, c)
	for k in n:
		g.box(b * Geo.at(0, 0, 0, TAU * k / n) * Geo.at(0, 0, rad * 0.90), Vector3(rad * 0.30, wide * 0.92, rad * 0.30), Geo.dim(c, 0.85))
	g.cyl(b * Geo.at(0, -wide * 0.7, 0), rad * 0.30, rad * 0.30, wide * 1.4, 8, Geo.dim(c, 1.35))


## 背中のぜんまいの鍵。animate で回りつづける
func _wind_key(at: Vector3, s: float, c: Color) -> void:
	var g := Geo.new()
	g.rod(Vector3.ZERO, Vector3(0, 0, -0.16 * s), 0.028 * s, IRON, 5)
	for d in [-1, 1]:
		g.torus(Geo.at(d * 0.095 * s, 0, -0.20 * s, 0, PI / 2), 0.08 * s, 0.026 * s, 9, 4, c)
	_key = _part(_body, g, at)


## ぜんまいネズミ: 真鍮の丸い殻に、背中の鍵。ばねの尾
func _windup(c: Color) -> void:
	beast = true
	radius = 0.32
	tall = 0.62
	var brass := Color(c.r * 1.05, c.g * 1.0, c.b * 0.9, 0)
	_body = Node3D.new()
	add_child(_body)
	var g := Geo.new()
	g.ball(Geo.at(0, 0.29, -0.08), Vector3(0.23, 0.21, 0.32), 10, brass)
	g.lathe(Geo.at(0, 0.29, -0.06, 0, PI / 2), [Vector2(0.232, -0.02), Vector2(0.238, 0.02)], 12, IRON, null, 0.92)
	g.box(Geo.at(0, 0.17, -0.06), Vector3(0.32, 0.07, 0.50), Geo.dim(IRON, 1.4))
	g.lathe(Geo.at(0, 0.28, 0.20, 0, PI / 2), [Vector2(0.16, 0.0), Vector2(0.13, 0.12), Vector2(0.05, 0.27), Vector2(0, 0.28)], 9, Geo.dim(brass, 1.12))
	g.ball(Geo.at(0, 0.28, 0.48), Vector3(0.04, 0.04, 0.04), 5, Color(0.55, 0.16, 0.10, 0))
	for d in [-1, 1]:
		g.cyl(Geo.at(d * 0.13, 0.47, 0.13, 0, PI / 2 - 0.2), 0.10, 0.10, 0.03, 9, Geo.dim(brass, 0.8))
		g.ball(Geo.at(d * 0.085, 0.35, 0.34), Vector3(0.036, 0.040, 0.03), 5, Color(1.0, 0.42, 0.14, 1.0))
		for k in 3:
			g.ball(Geo.at(d * 0.215, 0.33, -0.22 + k * 0.13), Vector3(0.022, 0.022, 0.022), 4, Geo.dim(brass, 0.6))
	_part(_body, g, Vector3.ZERO)
	for q in [[-0.16, 0.14], [0.16, -0.24], [0.16, 0.14], [-0.16, -0.24]]:
		var leg := Geo.new()
		leg.rod(Vector3.ZERO, Vector3(0, -0.10, 0), 0.026, IRON, 4)
		leg.cyl(Geo.at(-0.03, -0.09, 0, 0, 0, -PI / 2), 0.07, 0.07, 0.06, 8, Geo.dim(brass, 0.62))
		_limbs.append(_part(self, leg, Vector3(q[0], 0.16, q[1])))
	var prev: Node3D = _body
	var at := Vector3(0, 0.24, -0.38)
	for k in 4:
		var t := Geo.new()
		t.torus(Geo.at(0, 0, -0.05, 0, PI / 2 - 0.3), 0.055 - k * 0.008, 0.014, 8, 3, STEEL)
		t.torus(Geo.at(0, 0, -0.11, 0, PI / 2 - 0.3), 0.050 - k * 0.008, 0.014, 8, 3, STEEL)
		var seg := _part(prev, t, at)
		_tail.append(seg)
		prev = seg
		at = Vector3(0, 0, -0.13)
	_wind_key(Vector3(0, 0.44, -0.18), 1.15, Geo.dim(brass, 1.15))
	_key.rotation.x = PI / 2 - 0.35


## 組み立て人形: 胸の板がまだ無く、中の歯車が見える。右腕は大きなレンチ
func _assembled(c: Color) -> void:
	kind = "doll"
	radius = 0.34
	tall = 1.45
	var shell := Color(c.r, c.g, c.b, 0)
	var bone := Geo.dim(IRON, 1.7)
	_body = Node3D.new()
	add_child(_body)
	for d in [-1, 1]:
		var leg := Geo.new()
		leg.rod(Vector3(0, 0, 0), Vector3(0, -0.32, 0), 0.045, bone, 5)
		leg.ball(Geo.at(0, -0.16, 0), Vector3(0.07, 0.07, 0.07), 6, Color(0.60, 0.43, 0.18, 0))
		leg.box(Geo.at(0, -0.37, 0.05), Vector3(0.18, 0.10, 0.29), shell)
		_limbs.append(_part(self, leg, Vector3(d * 0.14, 0.42, 0)))
	var g := Geo.new()
	g.box(Geo.at(0, 0.46, 0), Vector3(0.36, 0.12, 0.22), shell)
	g.rod(Vector3(0, 0.46, -0.05), Vector3(0, 0.98, -0.05), 0.05, bone, 6)
	# 片側だけ付いた胸の板と、見えている歯車
	for k in 3:
		g.torus(Geo.at(0, 0.62 + k * 0.12, 0), 0.23 - absf(k - 1) * 0.02, 0.024, 10, 4, bone)
	g.lathe(Geo.at(0, 0, 0, 0.0), [Vector2(0.20, 0.54), Vector2(0.27, 0.68), Vector2(0.27, 0.86), Vector2(0.16, 0.97), Vector2(0, 0.97)], 4, shell, null, 0.8)
	_cog(g, Geo.at(0.05, 0.75, 0.19, 0, PI / 2), 8, 0.13, 0.06, Color(0.62, 0.44, 0.17, 0))
	_cog(g, Geo.at(-0.11, 0.64, 0.19, 0, PI / 2), 6, 0.085, 0.06, Color(0.58, 0.32, 0.18, 0))
	# 頭: 目が片方だけ
	g.rod(Vector3(0, 0.95, 0), Vector3(0, 1.08, 0), 0.05, bone, 5)
	g.lathe(Geo.at(0, 1.05, 0), [Vector2(0.15, 0.0), Vector2(0.205, 0.12), Vector2(0.18, 0.28), Vector2(0.09, 0.36), Vector2(0, 0.37)], 9, Geo.dim(shell, 1.12))
	g.cyl(Geo.at(0.075, 1.21, 0.165, 0, PI / 2), 0.07, 0.07, 0.05, 9, Color(0.60, 0.43, 0.18, 0))
	g.cyl(Geo.at(0.075, 1.21, 0.20, 0, PI / 2), 0.045, 0.045, 0.03, 8, Color(1.0, 0.50, 0.16, 1.0))
	g.cyl(Geo.at(-0.085, 1.21, 0.155, 0, PI / 2), 0.055, 0.055, 0.03, 8, Color(0.03, 0.03, 0.035, 0))
	g.box(Geo.at(0, 1.09, 0.17), Vector3(0.14, 0.03, 0.05), Color(0.03, 0.03, 0.035, 0))
	_part(_body, g, Vector3.ZERO)
	for d in [-1, 1]:
		var arm := Geo.new()
		arm.ball(Geo.at(0, 0, 0), Vector3(0.09, 0.09, 0.09), 7, shell)
		arm.rod(Vector3.ZERO, Vector3(0, -0.36, 0), 0.042, bone, 5)
		arm.ball(Geo.at(0, -0.20, 0), Vector3(0.062, 0.062, 0.062), 6, Color(0.60, 0.43, 0.18, 0))
		if d == 1:
			arm.rod(Vector3(0, -0.36, -0.06), Vector3(0, -0.30, 0.44), 0.045, STEEL, 5)
			for e in [-1, 1]:
				arm.box(Geo.at(0, -0.29 + e * 0.085, 0.53, 0, e * -0.25), Vector3(0.09, 0.07, 0.22), STEEL)
			arm.box(Geo.at(0, -0.29, 0.44), Vector3(0.10, 0.22, 0.08), Geo.dim(STEEL, 0.85))
		else:
			arm.ball(Geo.at(0, -0.40, 0), Vector3(0.085, 0.085, 0.085), 6, shell)
		_limbs.append(_part(_body, arm, Vector3(d * 0.31, 0.86, 0)))
	_wind_key(Vector3(0, 0.74, -0.20), 1.3, Color(0.62, 0.44, 0.17, 0))
	_tail.append(Node3D.new())
	_body.add_child(_tail[0])


## 直し屋: 丸い胴の小さな機械。片手に青い火、背に道具の箱
func _mender(c: Color) -> void:
	kind = "doll"
	radius = 0.36
	tall = 1.05
	var shell := Color(c.r, c.g, c.b, 0)
	var brass := Color(0.62, 0.44, 0.17, 0)
	_body = Node3D.new()
	add_child(_body)
	for d in [-1, 1]:
		var leg := Geo.new()
		leg.rod(Vector3.ZERO, Vector3(0, -0.14, 0), 0.06, Geo.dim(IRON, 1.6), 5)
		leg.box(Geo.at(0, -0.18, 0.03), Vector3(0.17, 0.08, 0.26), Geo.dim(IRON, 1.6))
		_limbs.append(_part(self, leg, Vector3(d * 0.16, 0.22, 0)))
	var g := Geo.new()
	g.ball(Geo.at(0, 0.52, 0), Vector3(0.34, 0.34, 0.32), 11, shell)
	g.torus(Geo.at(0, 0.52, 0), 0.335, 0.03, 14, 4, brass)
	# 大きな丸い目
	g.cyl(Geo.at(0, 0.62, 0.26, 0, PI / 2 - 0.2), 0.16, 0.15, 0.09, 12, brass)
	g.cyl(Geo.at(0, 0.64, 0.33, 0, PI / 2 - 0.2), 0.11, 0.11, 0.04, 12, Color(0.30, 0.85, 0.45, 0.6))
	g.cyl(Geo.at(0, 0.84, 0), 0.11, 0.05, 0.10, 8, brass)
	g.rod(Vector3(0, 0.92, 0), Vector3(0.06, 1.06, -0.02), 0.016, STEEL, 4)
	g.ball(Geo.at(0.06, 1.08, -0.02), Vector3(0.04, 0.04, 0.04), 5, Color(0.45, 0.95, 0.62, 0.8))
	# 背の道具箱
	g.box(Geo.at(0, 0.58, -0.36), Vector3(0.44, 0.34, 0.20), Color(0.42, 0.13, 0.09, 0))
	g.rod(Vector3(-0.12, 0.72, -0.36), Vector3(-0.20, 1.0, -0.40), 0.03, STEEL, 5)
	g.rod(Vector3(0.10, 0.72, -0.36), Vector3(0.14, 0.94, -0.36), 0.035, Shapes.WOOD, 5)
	g.box(Geo.at(0.14, 0.97, -0.36), Vector3(0.17, 0.08, 0.08), Geo.dim(IRON, 2.0))
	_part(_body, g, Vector3.ZERO)
	for d in [-1, 1]:
		var arm := Geo.new()
		arm.ball(Geo.at(0, 0, 0), Vector3(0.07, 0.07, 0.07), 6, brass)
		arm.rod(Vector3.ZERO, Vector3(d * 0.06, -0.22, 0.05), 0.04, Geo.dim(IRON, 1.6), 5)
		if d == 1:
			arm.rod(Vector3(0.06, -0.22, 0.05), Vector3(0.06, -0.20, 0.26), 0.04, brass, 6)
			arm.lathe(Geo.at(0.06, -0.20, 0.26, 0, PI / 2), [Vector2(0.05, 0.0), Vector2(0.055, 0.05), Vector2(0, 0.20)], 6, Color(0.45, 0.80, 1.0, 1.0))
		else:
			for e in [-1, 1]:
				arm.box(Geo.at(-0.06 + e * 0.05, -0.27, 0.10, 0, 0.5), Vector3(0.04, 0.05, 0.16), STEEL)
		_limbs.append(_part(_body, arm, Vector3(d * 0.35, 0.56, 0)))
	_tail.append(Node3D.new())
	_body.add_child(_tail[0])


## 炉番: 腹が炉になった大きな機械。背の煙突に火の粉、手に石炭すくい
func _stoker(c: Color) -> void:
	kind = "golem"
	scale = Vector3.ONE * 1.28
	radius = 0.46 * 1.28
	tall = 1.55 * 1.28
	var shell := Color(c.r * 0.95, c.g * 0.95, c.b * 0.95, 0)
	var iron := Geo.dim(IRON, 1.5)
	var brass := Color(0.60, 0.42, 0.17, 0)
	_body = Node3D.new()
	add_child(_body)
	for d in [-1, 1]:
		var leg := Geo.new()
		leg.cyl(Geo.at(0, -0.28, 0), 0.11, 0.13, 0.30, 7, iron)
		leg.box(Geo.at(0, -0.34, 0.04), Vector3(0.28, 0.13, 0.38), Geo.dim(shell, 0.8))
		_limbs.append(_part(self, leg, Vector3(d * 0.21, 0.40, 0)))
	var g := Geo.new()
	# 樽のような炉の腹
	g.lathe(Transform3D.IDENTITY, [Vector2(0.28, 0.36), Vector2(0.42, 0.52), Vector2(0.46, 0.80), Vector2(0.40, 1.04), Vector2(0.20, 1.16), Vector2(0, 1.16)], 10, shell, null, 0.92)
	for y in [0.54, 1.00]:
		g.torus(Geo.at(0, y, 0), 0.43, 0.035, 14, 4, brass)
	g.box(Geo.at(0, 0.76, 0.41), Vector3(0.46, 0.36, 0.08), iron)
	g.box(Geo.at(0, 0.75, 0.445), Vector3(0.36, 0.25, 0.05), Color(1.0, 0.30, 0.06, 0.45))
	g.box(Geo.at(0, 0.69, 0.46), Vector3(0.26, 0.11, 0.05), Color(1.0, 0.50, 0.14, 0.7))
	for k in 4:
		g.box(Geo.at(-0.135 + k * 0.09, 0.75, 0.485), Vector3(0.028, 0.28, 0.03), IRON)
	# 小さな頭
	g.lathe(Geo.at(0, 1.14, 0.08), [Vector2(0.17, 0.0), Vector2(0.18, 0.12), Vector2(0.12, 0.22), Vector2(0, 0.24)], 9, Geo.dim(shell, 1.15))
	for d in [-1, 1]:
		g.box(Geo.at(d * 0.07, 1.24, 0.25), Vector3(0.06, 0.04, 0.03), Color(1.0, 0.62, 0.22, 1.0))
		g.lathe(Geo.at(d * 0.44, 1.02, 0, 0, 0, d * -0.4), [Vector2(0.21, 0.0), Vector2(0.17, 0.11), Vector2(0, 0.17)], 8, iron)
	# 背の2本の煙突
	for d in [-1, 1]:
		g.lathe(Geo.at(d * 0.16, 0.95, -0.36, 0, -0.12), [Vector2(0.09, 0.0), Vector2(0.08, 0.60), Vector2(0.11, 0.62), Vector2(0.11, 0.70), Vector2(0.06, 0.70)], 8, Geo.dim(iron, 1.1))
		g.ball(Geo.at(d * 0.16, 1.63, -0.45), Vector3(0.06, 0.04, 0.06), 6, Color(1.0, 0.45, 0.12, 0.9))
	_part(_body, g, Vector3.ZERO)
	for d in [-1, 1]:
		var arm := Geo.new()
		arm.cyl(Geo.at(0, -0.30, 0), 0.085, 0.10, 0.32, 7, iron)
		arm.ball(Geo.at(0, -0.30, 0), Vector3(0.11, 0.11, 0.11), 7, brass)
		arm.cyl(Geo.at(0, -0.58, 0.03), 0.14, 0.11, 0.28, 8, shell)
		if d == 1:
			arm.rod(Vector3(0, -0.60, -0.36), Vector3(0, -0.42, 0.56), 0.035, Shapes.WOOD, 6)
			arm.box(Geo.at(0, -0.38, 0.72, 0, -0.2), Vector3(0.30, 0.05, 0.36), Geo.dim(STEEL, 0.8))
			for e in [-1, 1]:
				arm.box(Geo.at(e * 0.15, -0.34, 0.72, 0, -0.2), Vector3(0.03, 0.10, 0.36), Geo.dim(STEEL, 0.7))
		_limbs.append(_part(_body, arm, Vector3(d * 0.52, 0.98, 0)))


## 暴走組み立て機: 台に据えられた大きな機械。近づくと3本の腕を広げる。
## 腕は、鋲打ち（左上）、溶接（左）、鉄槌（右）
func _assembler(c: Color) -> void:
	kind = "assembler"
	rooted = true
	radius = 1.7
	tall = 5.0
	up = 0.0
	_risen = 0.0
	scale = Vector3.ONE * 1.15
	var shell := Color(c.r * 0.78, c.g * 0.72, c.b * 0.74, 0)
	var iron := Geo.dim(IRON, 1.6)
	var brass := Color(0.64, 0.45, 0.18, 0)
	var fire := Color(1.0, 0.46, 0.13, 1.0)
	# 床に据えた脚と、回る台
	var f := Geo.new()
	f.cyl(Geo.at(0, 0, 0), 1.55, 1.45, 0.30, 16, iron)
	f.torus(Geo.at(0, 0.32, 0), 1.35, 0.08, 20, 4, brass)
	for k in 4:
		var m := Geo.at(0, 0, 0, PI / 4 + k * PI / 2)
		f.box(m * Geo.at(0, 0.20, 1.55), Vector3(0.55, 0.40, 0.95), Geo.dim(shell, 0.7))
		f.ball(m * Geo.at(0, 0.42, 1.75), Vector3(0.12, 0.08, 0.12), 6, brass)
	f.cyl(Geo.at(0, 0.3, 0), 0.95, 0.75, 0.55, 12, Geo.dim(iron, 0.8))
	_part(self, f, Vector3.ZERO)
	_body = Node3D.new()
	add_child(_body)
	var g := Geo.new()
	# 炉を抱えた胴
	g.lathe(Geo.at(0, 0, 0, PI / 8), [Vector2(1.00, 0.85), Vector2(1.45, 1.25), Vector2(1.50, 2.35), Vector2(1.10, 2.85), Vector2(0, 2.85)], 8, shell, Geo.dim(shell, 0.9), 0.86)
	for y in [1.28, 2.36]:
		g.lathe(Geo.at(0, 0, 0, PI / 8), [Vector2(1.52, y - 0.09), Vector2(1.60, y - 0.06), Vector2(1.60, y + 0.06), Vector2(1.52, y + 0.09)], 8, iron, null, 0.86)
	g.cyl(Geo.at(0, 1.80, 1.10, 0, PI / 2), 0.80, 0.72, 0.24, 14, brass)
	g.cyl(Geo.at(0, 1.80, 1.28, 0, PI / 2), 0.62, 0.62, 0.10, 14, Color(1.0, 0.28, 0.05, 0.42))
	g.cyl(Geo.at(0, 1.72, 1.33, 0, PI / 2), 0.42, 0.42, 0.08, 12, Color(1.0, 0.48, 0.12, 0.62))
	for k in 5:
		g.box(Geo.at(-0.44 + k * 0.22, 1.80, 1.44), Vector3(0.06, 1.24 - absf(k - 2) * 0.17, 0.06), IRON)
	g.box(Geo.at(0, 1.80, 1.45), Vector3(1.30, 0.07, 0.06), IRON)
	# わきで回る歯車と、背の煙突
	for d in [-1, 1]:
		_cog(g, Geo.at(d * 1.42, 1.55, 0.15, 0, 0, PI / 2), 12, 0.52, 0.18, brass)
		g.lathe(Geo.at(d * 0.55, 2.5, -0.85, 0, -0.10), [Vector2(0.24, 0.0), Vector2(0.20, 1.5), Vector2(0.27, 1.55), Vector2(0.27, 1.75), Vector2(0.17, 1.75)], 9, iron)
		g.ball(Geo.at(d * 0.55, 4.18, -1.02), Vector3(0.17, 0.10, 0.17), 7, fire)
	_part(_body, g, Vector3.ZERO)
	# 頭: 首の伸びた、目玉がひとつの運転台
	var head := Node3D.new()
	head.position = Vector3(0, 2.85, 0.15)
	_body.add_child(head)
	var u := Geo.new()
	u.cyl(Geo.at(0, -0.05, 0), 0.34, 0.28, 0.42, 9, iron)
	u.lathe(Geo.at(0, 0.32, 0.05, PI / 6), [Vector2(0.46, 0.0), Vector2(0.62, 0.22), Vector2(0.60, 0.62), Vector2(0.34, 0.90), Vector2(0, 0.94)], 6, Geo.dim(shell, 1.12))
	u.cyl(Geo.at(0, 0.72, 0.48, 0, PI / 2), 0.34, 0.30, 0.22, 12, brass)
	u.cyl(Geo.at(0, 0.72, 0.68, 0, PI / 2), 0.23, 0.23, 0.05, 12, Color(1.0, 0.24, 0.10, 1.0))
	u.cyl(Geo.at(0, 0.72, 0.72, 0, PI / 2), 0.09, 0.09, 0.05, 8, Color(1.0, 0.86, 0.55, 1.0))
	u.box(Geo.at(0, 0.98, 0.42, 0, 0.35), Vector3(0.92, 0.10, 0.46), iron)
	for d in [-1, 1]:
		u.rod(Vector3(d * 0.42, 0.95, -0.05), Vector3(d * 0.66, 1.45, -0.15), 0.035, STEEL, 4)
		u.ball(Geo.at(d * 0.66, 1.48, -0.15), Vector3(0.08, 0.08, 0.08), 6, Color(1.0, 0.50, 0.16, 0.9))
	_part(head, u, Vector3.ZERO)
	_tail.append(head)
	_tail.append(head)
	# 腕: [肩, 色, 上腕の長さ, 前腕の長さ]。先の形は腕ごとにちがう
	var arms := [[Vector3(-1.05, 2.75, -0.15), Color(0.62, 0.33, 0.17, 0), 1.75, 1.45], [Vector3(-1.45, 1.95, 0.35), Color(0.24, 0.43, 0.52, 0), 1.35, 1.35], [Vector3(1.20, 2.60, 0.05), Color(0.42, 0.38, 0.35, 0), 1.80, 1.45]]
	for i in 3:
		var a: Array = arms[i]
		var col: Color = a[1]
		var upper := Geo.new()
		upper.ball(Transform3D.IDENTITY, Vector3(0.40, 0.40, 0.40), 9, iron)
		upper.cyl(Geo.at(0, 0, -0.28, 0, PI / 2), 0.24, 0.24, 0.56, 9, brass)
		for e in [-1, 1]:
			upper.box(Geo.at(e * 0.17, float(a[2]) / 2, 0), Vector3(0.13, float(a[2]), 0.30), col)
		upper.rod(Vector3(0, 0.3, 0.12), Vector3(0, float(a[2]) - 0.2, 0.12), 0.09, STEEL, 6)
		var n1 := _part(_body, upper, a[0])
		var fore := Geo.new()
		fore.cyl(Geo.at(-0.30, 0, 0, 0, 0, -PI / 2), 0.30, 0.30, 0.60, 11, brass)
		fore.box(Geo.at(0, float(a[3]) / 2, 0), Vector3(0.30, float(a[3]), 0.36), Geo.dim(col, 1.1))
		fore.box(Geo.at(0, float(a[3]) * 0.55, 0), Vector3(0.38, 0.16, 0.44), iron)
		var tip := Geo.at(0, float(a[3]), 0)
		match i:
			0:
				# 鋲打ち: 三つの銃口
				fore.box(tip * Geo.at(0, 0.16, 0), Vector3(1.05, 0.40, 0.55), Geo.dim(col, 1.25))
				for k in 3:
					fore.cyl(tip * Geo.at(-0.34 + k * 0.34, 0.32, 0), 0.12, 0.10, 0.62, 8, iron)
					fore.cyl(tip * Geo.at(-0.34 + k * 0.34, 0.92, 0), 0.07, 0.03, 0.12, 6, brass)
			1:
				# 溶接: 先に青い火
				fore.lathe(tip, [Vector2(0.32, 0.0), Vector2(0.36, 0.22), Vector2(0.14, 0.62), Vector2(0.14, 0.78), Vector2(0, 0.78)], 9, Geo.dim(col, 1.2))
				fore.torus(tip * Geo.at(0, 0.24, 0), 0.36, 0.05, 12, 4, brass)
				fore.lathe(tip * Geo.at(0, 0.78, 0), [Vector2(0.10, 0.0), Vector2(0.17, 0.16), Vector2(0, 0.72)], 7, Color(0.42, 0.80, 1.0, 1.0))
			2:
				# 鉄槌: 大きな槌の頭
				fore.box(tip * Geo.at(0, 0.38, 0), Vector3(0.95, 0.85, 1.55), Geo.dim(IRON, 2.1))
				for e in [-1, 1]:
					fore.box(tip * Geo.at(0, 0.38, e * 0.80), Vector3(1.05, 0.96, 0.16), Geo.dim(STEEL, 0.8))
				fore.box(tip * Geo.at(0, 0.38, 0), Vector3(1.0, 0.18, 1.0), brass)
		var n2 := _part(n1, fore, Vector3(0, a[2], 0))
		_limbs.append(n1)
		_limbs.append(n2)


## 毎コマの動き。speed は今の速さ（歩かなければ 0）
func animate(dt: float, speed: float) -> void:
	if still:
		return
	_pace = lerpf(_pace, clampf(speed / 4.0, 0.0, 1.3), minf(dt * 12.0, 1.0))
	_phase += dt * (2.2 + speed * (3.4 if beast else 2.35))
	var s := sin(_phase)
	var walk := _pace * 0.85
	if _key != null:
		_key.rotate_object_local(Vector3(0, 0, 1), dt * (1.6 + speed * 1.8))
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
	if kind == "crab":
		# 横にせかせか歩く。はさみを持ち上げて打ち鳴らす
		for i in 6:
			_limbs[i].rotation.z = sin(_phase * 1.6 + i * 2.1) * 0.32 * _pace
		_body.position.y = absf(s) * 0.03 * _pace
		_body.rotation.z = s * 0.05 * _pace
		for i in 2:
			var d := -1.0 if i == 0 else 1.0
			_tail[i].rotation.x = -0.35 - 0.18 * sin(_phase * 0.8 + i * 1.4) - 0.25 * _pace
			_tail[i].rotation.y = d * (0.12 + 0.12 * sin(_phase * 0.55 + i))
		return
	if kind == "lizard":
		# 体をくねらせて走る
		for i in 4:
			_limbs[i].rotation.y = s * (0.55 if i in [0, 3] else -0.55) * _pace
			_limbs[i].rotation.z = maxf(0.0, (1.0 if i in [0, 3] else -1.0) * cos(_phase)) * (0.3 if i % 2 else -0.3) * _pace
		_body.rotation.y = s * 0.13 * _pace
		_body.position.y = sin(_phase * 0.45) * 0.01
		for i in _tail.size():
			_tail[i].rotation.y = -sin(_phase * (1.0 if _pace > 0.1 else 0.5) - i * 0.6) * (0.12 + 0.16 * _pace)
		return
	if kind == "spider":
		for i in 8:
			var d := -1.0 if i % 2 == 0 else 1.0
			var p := _phase * 1.5 + (PI if (i / 2 + i) % 2 else 0.0)
			_limbs[i].rotation.y = float(_limbs[i].get_meta("a")) + sin(p) * 0.3 * _pace
			_limbs[i].rotation.z = d * maxf(cos(p), 0.0) * 0.35 * _pace + d * 0.05 * sin(_phase * 0.6 + i)
		_body.position.y = 0.03 * sin(_phase * 0.7)
		return
	if kind == "golem":
		# 重そうに、一歩ずつ踏みしめて歩く
		var t := signf(s) * pow(absf(s), 0.7)
		for i in 2:
			var d := 1.0 if i == 0 else -1.0
			_limbs[i].rotation.x = d * t * walk * 0.65
			_limbs[i + 2].rotation.x = -d * t * walk * 0.45 - 0.08
			_limbs[i + 2].rotation.z = -d * (0.10 + 0.02 * sin(_phase * 0.5))
		_body.position.y = absf(s) * 0.03 * _pace
		_body.rotation.z = t * 0.06 * _pace
		return
	if kind == "giant":
		_risen = move_toward(_risen, up, dt * 0.95)
		var e := _risen * _risen * (3.0 - 2.0 * _risen)
		_body.position.y = lerpf(-1.05, 0.0, e) + sin(_phase * 0.4) * 0.03
		_body.position.z = lerpf(0.35, 0.0, e)
		_body.rotation.x = lerpf(0.42, 0.04, e) + sin(_phase * 0.4) * 0.012
		for i in 2:
			var d := -1.0 if i == 0 else 1.0
			_limbs[i].rotation.x = lerpf(-0.75, -0.16, e) + 0.05 * sin(_phase * 0.4 + i)
			_limbs[i].rotation.z = d * lerpf(-0.10, 0.13, e)
		_tail[0].rotation.x = lerpf(0.55, 0.05, e)
		return
	if kind == "assembler":
		# うずくまった形から、3本の腕を広げる。広げたあとも、腕はめいめいに動きつづける
		_risen = move_toward(_risen, up, dt * 1.05)
		var e := _risen * _risen * (3.0 - 2.0 * _risen)
		_body.position.y = lerpf(-0.42, 0.0, e) + sin(_phase * 1.4) * 0.015
		_body.rotation.z = sin(_phase * 0.4) * 0.02
		# [肩の開き, 肩の前後, ひじの曲がり, ひじの前後] の、たたんだ形と広げた形
		var fold := [[0.35, 0.5, 0.1, 2.5], [0.5, 0.9, 0.2, 2.3], [-0.35, 0.5, -0.1, 2.5]]
		var wide := [[0.42, -0.10, 0.85, 1.35], [1.35, 0.60, 0.10, 1.25], [-0.60, -0.05, -0.35, 1.45]]
		for i in 3:
			var q: Array = fold[i]
			var w: Array = wide[i]
			var sway := sin(_phase * (0.55 + i * 0.13) + i * 2.0) * e
			_limbs[i * 2].rotation = Vector3(lerpf(q[1], w[1], e) + sway * 0.10, 0, lerpf(q[0], w[0], e) + sway * 0.06)
			_limbs[i * 2 + 1].rotation = Vector3(lerpf(q[3], w[3], e) + sway * 0.22, 0, lerpf(q[2], w[2], e))
		_tail[0].position.y = lerpf(2.45, 2.85, e)
		_tail[0].rotation.x = lerpf(0.5, 0.06, e)
		return
	if kind == "wolf":
		# 走ると背を波うたせる。止まっているときは肩で息をして、尾をゆっくり振る
		for i in 4:
			_limbs[i].rotation.x = s * walk * 1.05 * (1.0 if i < 2 else -1.0)
		_body.position.y = absf(s) * 0.05 * _pace + sin(_phase * 0.6) * 0.008
		_body.rotation.x = sin(_phase * 2.0) * 0.07 * _pace
		_tail[0].rotation.x = 0.12 + 0.10 * sin(_phase * 0.9)
		_tail[1].rotation.x = (0.10 + 0.05 * sin(_phase * 0.6)) * (1.0 - _pace) + 0.12 * _pace
		_tail[1].rotation.y = sin(_phase * 0.27) * 0.22 * (1.0 - _pace)
		_tail[2].rotation.y = sin(_phase * 0.7) * 0.35
		return
	if kind == "wisp":
		_body.position.y = 0.88 + sin(_phase * 0.6) * 0.09
		_body.rotation.x = 0.25 * _pace
		_tail[0].rotation.y += dt * (1.5 + speed * 0.8)
		_tail[1].rotation.y -= dt * (2.1 + speed * 0.8)
		return
	if kind == "mole":
		_risen = move_toward(_risen, up, dt * 1.5)
		var e := 1.0 - pow(1.0 - _risen, 3.0)
		_body.position.y = lerpf(-3.4, 0.0, e) + sin(_phase * 0.5) * 0.04
		_body.rotation.z = sin(_phase * 0.35) * 0.03
		for i in 2:
			var d := -1.0 if i == 0 else 1.0
			_limbs[i].rotation.x = -0.25 + 0.16 * sin(_phase * 0.55 + i * 1.6) - 1.3 * sin(PI * clampf(_risen, 0.0, 1.0))
			_limbs[i].rotation.z = d * 0.08 * sin(_phase * 0.4)
		_tail[0].rotation.x = 0.12 * sin(_phase * 0.7) - 0.3 * sin(PI * _risen)
		return
	if kind == "jaw":
		_risen = move_toward(_risen, up, dt * 1.15)
		var e := _risen * _risen * (3.0 - 2.0 * _risen)
		_body.position.y = lerpf(-3.2, 0.0, e) + sin(_phase * 0.45) * 0.035
		_body.position.z = lerpf(-1.8, 0.0, e)
		_body.rotation.x = (1.0 - e) * -0.16
		var open := 0.16 + 0.07 * sin(_phase * 0.45) + 0.42 * sin(PI * clampf(_risen, 0.0, 1.0))
		_tail[0].rotation.x = open
		_tail[1].rotation.x = -open * 0.35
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
