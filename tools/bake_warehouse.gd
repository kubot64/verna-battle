extends SceneTree
## 港の地下倉庫の立体と灯りを作って assets/warehouse/ に入れる。間取りを変えたら実行する。
##   godot --headless --path . --script res://tools/bake_warehouse.gd

const Layout = preload("res://scenes/walk/warehouse_layout.gd")
const Build = preload("res://tools/warehouse_build.gd")
const OUT := "res://assets/warehouse/"


func _init() -> void:
	var t := Time.get_ticks_msec()
	var layout := Layout.new()
	_check(layout)
	var b := Build.new(layout)
	b.build()
	var total := 0
	var stone: Array[ArrayMesh] = []
	for key in b.solids:
		var g = b.solids[key]
		total += g.verts.size()
		stone.append(g.mesh(b.bake(g)))
	var pave: Array[ArrayMesh] = []
	for key in b.floors:
		pave.append(b.floors[key].mesh())
		total += b.floors[key].verts.size()
	var scene := Node3D.new()
	scene.name = "Warehouse"
	for pair in [["Solid", stone], ["Floor", pave]]:
		var group := Node3D.new()
		group.name = pair[0]
		scene.add_child(group)
		group.owner = scene
		for m in pair[1]:
			var mi := MeshInstance3D.new()
			mi.mesh = m
			group.add_child(mi)
			mi.owner = scene
	var packed := PackedScene.new()
	packed.pack(scene)
	ResourceSaver.save(packed, OUT + "warehouse.scn", ResourceSaver.FLAG_COMPRESS)
	var maps := b.maps()
	for k in maps:
		ResourceSaver.save(ImageTexture.create_from_image(maps[k]), OUT + k + ".res", ResourceSaver.FLAG_COMPRESS)
	ResourceSaver.save(ImageTexture.create_from_image(b.paving()), OUT + "paving.res", ResourceSaver.FLAG_COMPRESS)
	ResourceSaver.save(ImageTexture.create_from_image(b.grain()), OUT + "grain.res", ResourceSaver.FLAG_COMPRESS)
	print("頂点 %d、%.1f秒" % [total, (Time.get_ticks_msec() - t) / 1000.0])
	scene.free()
	quit()


## 入口から、どの敵の居場所にも門にも歩いて行けるか
func _check(l: Layout) -> void:
	var nav := l.nav()
	var from := Layout.nav_cell(Layout.START)
	for p in Layout.HOMES + ([Layout.GATE + Vector2(0, 2)] as Array[Vector2]):
		var path := nav.get_id_path(from, Layout.nav_cell(p))
		if path.is_empty():
			push_error("歩いて行けない所があります: %s" % p)
		else:
			print("道のり %s: %d歩" % [p, path.size()])
