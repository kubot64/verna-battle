extends SceneTree
## 歩くダンジョンの立体と灯りを作って assets/walk/ に入れる。間取りや置き物を変えたら実行する。
##   godot --headless --path . --script res://tools/bake_walk.gd -- harbor_cellar
## 名前を書かなければ全部作る。

const Layout = preload("res://scenes/walk/walk_layout.gd")
const OUT := "res://assets/walk/"
const PARTS := {
	"harbor_cellar": ["res://scenes/walk/warehouse_layout.gd", "res://tools/warehouse_build.gd"],
	"sunken_canal": ["res://scenes/walk/canal_layout.gd", "res://tools/canal_build.gd"],
	"collapsing_shaft": ["res://scenes/walk/shaft_layout.gd", "res://tools/shaft_build.gd"],
	"frozen_pass": ["res://scenes/walk/pass_layout.gd", "res://tools/pass_build.gd"],
	"sealed_quarry": ["res://scenes/walk/quarry_layout.gd", "res://tools/quarry_build.gd"],
	"gear_works": ["res://scenes/walk/gearworks_layout.gd", "res://tools/gearworks_build.gd"],
	"fog_lighthouse": ["res://scenes/walk/lighthouse_layout.gd", "res://tools/lighthouse_build.gd"],
}


func _init() -> void:
	var ids: Array = OS.get_cmdline_user_args()
	for id in (ids if not ids.is_empty() else PARTS.keys()):
		_bake(id)
	quit()


func _bake(id: String) -> void:
	var t := Time.get_ticks_msec()
	var layout: Layout = load(PARTS[id][0]).new()
	_check(id, layout)
	var b = load(PARTS[id][1]).new(layout)
	b.build()
	var dir := OUT + id + "/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	var total := 0
	var scene := Node3D.new()
	scene.name = "Place"
	for pair in [["Solid", b.solids], ["Floor", b.floors], ["Tower", b.tower], ["TowerFloor", b.tower_floor], ["Spin", b.spin]]:
		if pair[1].is_empty():
			continue
		var group := Node3D.new()
		group.name = pair[0]
		scene.add_child(group)
		group.owner = scene
		for key in pair[1]:
			var g = pair[1][key]
			if g.verts.is_empty():
				continue
			total += g.verts.size()
			var mi := MeshInstance3D.new()
			mi.mesh = g.mesh(b.bake(g) if pair[0] in ["Solid", "Tower", "Spin"] else null)
			group.add_child(mi)
			mi.owner = scene
	# まわる歯車（Turns）と、流れるベルト（Movers）は、1つずつ別の節にする
	for pair in [["Turns", b.turns], ["Movers", b.movers]]:
		if pair[1].is_empty():
			continue
		var group := Node3D.new()
		group.name = pair[0]
		scene.add_child(group)
		group.owner = scene
		for part in pair[1]:
			total += part["g"].verts.size()
			var mi := MeshInstance3D.new()
			mi.mesh = part["g"].mesh(b.bake_turn(part) if pair[0] == "Turns" else b.bake(part["g"]))
			for k in part:
				if k != "g":
					mi.set_meta(k, part[k])
			group.add_child(mi)
			mi.owner = scene
	var packed := PackedScene.new()
	packed.pack(scene)
	ResourceSaver.save(packed, dir + "place.scn", ResourceSaver.FLAG_COMPRESS)
	var maps: Dictionary = b.maps()
	for k in maps:
		ResourceSaver.save(ImageTexture.create_from_image(maps[k]), dir + k + ".res", ResourceSaver.FLAG_COMPRESS)
	# 石の模様はどこでも同じ
	for k in ["paving", "grain"]:
		if not FileAccess.file_exists(OUT + k + ".res"):
			ResourceSaver.save(ImageTexture.create_from_image(b.call(k)), OUT + k + ".res", ResourceSaver.FLAG_COMPRESS)
	print("%s: 頂点 %d、%.1f秒" % [id, total, (Time.get_ticks_msec() - t) / 1000.0])
	scene.free()


## 入口から、どの敵の居場所にも門にも歩いて行けるか
func _check(id: String, l: Layout) -> void:
	var nav := l.nav()
	var from := l.nav_cell(l.start)
	var steps: Array = []
	for p in l.homes + ([l.gate + l.gate_out() * 2.0 if l.door.is_empty() else l.door["in"]] as Array[Vector2]):
		if l.zone(p) != l.zone(l.start):
			from = l.nav_cell(l.door["up"])
		else:
			from = l.nav_cell(l.start)
		var path := nav.get_id_path(from, l.nav_cell(p))
		steps.append(path.size())
		if path.is_empty():
			push_error("%s: 歩いて行けない所があります: %s" % [id, p])
	print("%s: 入口からの歩数 %s" % [id, steps])
