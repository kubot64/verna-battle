extends SceneTree
## 島の地図の絵（assets/map/）を作る。島の形・町・灯りを変えたら実行する。画面のある所で動かす（--headless では描けない）。
##   xvfb-run -a godot --path . --rendering-driver opengl3 --script res://tools/bake_island.gd
## 1. 模型を組み立てる（island_build.gd）  2. 真上から高さを描く（影の計算に使う）  3. 斜めから絵と印を描く

const Build = preload("res://tools/island_build.gd")
const Shape = preload("res://scenes/map/island_shape.gd")
const OUT := "res://assets/map/"
## 出来上がりの細かさ（地図の 1px あたり）と、なめらかにするための描く倍率
const SCALE := 1.6
const OVER := 2
const AMBIENT := Vector3(0.132, 0.176, 0.236)
const FOG := Vector3(0.075, 0.120, 0.150)
const BACK := Color(0.03, 0.05, 0.07)

var _mats: Array[ShaderMaterial] = []
var _glows: Array = []


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	var t := Time.get_ticks_msec()
	var world: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/world.json"))
	var b := Build.new(world)
	b.build()
	print("組み立て %.1f秒、灯り %d、置き物の頂点 %d" % [(Time.get_ticks_msec() - t) / 1000.0, b.lamps.size(), b.props.verts.size()])
	var view := SubViewport.new()
	view.own_world_3d = true
	view.positional_shadow_atlas_size = 0
	view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	root.add_child(view)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color.BLACK
	view.add_child(env)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.near = 1.0
	cam.far = 400.0
	view.add_child(cam)
	cam.make_current()
	var pos := PackedVector4Array()
	var rgb := PackedVector4Array()
	for l in b.lamps:
		pos.append(Vector4(l["pos"].x, l["pos"].y, l["pos"].z, l["r"]))
		rgb.append(Vector4(l["col"].r, l["col"].g, l["col"].b, l["i"]))
	var w: float = b.size.x / Shape.UNIT
	var d: float = b.size.y / Shape.UNIT / sin(Shape.ELEV)
	for pair in [[0, b.land], [1, b.props.mesh()], [1, b.peaks.mesh()], [2, b.water]]:
		var m := ShaderMaterial.new()
		m.shader = load("res://tools/island_bake.gdshader")
		m.set_shader_parameter("kind", pair[0])
		m.set_shader_parameter("grain", load("res://assets/walk/grain.res"))
		m.set_shader_parameter("lamp_at", pos)
		m.set_shader_parameter("lamp_rgb", rgb)
		m.set_shader_parameter("lamp_n", pos.size())
		m.set_shader_parameter("ambient_col", AMBIENT)
		m.set_shader_parameter("fog_col", FOG)
		m.set_shader_parameter("fog_power", 0.32)
		m.set_shader_parameter("field", Vector2(w, d))
		m.set_shader_parameter("look", Vector3(0, -sin(Shape.ELEV), -cos(Shape.ELEV)))
		_mats.append(m)
		var mi := MeshInstance3D.new()
		mi.mesh = pair[1]
		mi.material_override = m
		view.add_child(mi)
	# ランタンのまわりの、にじむ光（ダンジョンと同じ glow.gdshader）
	for l in b.lamps:
		if l["halo"] <= 0.0:
			continue
		var gm := ShaderMaterial.new()
		gm.shader = load("res://scenes/walk/glow.gdshader")
		gm.set_shader_parameter("tint", Vector3(l["col"].r, l["col"].g * 0.95, l["col"].b))
		var mi := MeshInstance3D.new()
		mi.mesh = QuadMesh.new()
		mi.material_override = gm
		mi.position = l["pos"]
		mi.scale = Vector3.ONE * l["halo"]
		view.add_child(mi)
		_glows.append(mi)
	# 真上から高さ
	cam.basis = Basis.from_euler(Vector3(-PI / 2, 0, 0))
	cam.position = Vector3(w / 2, 100, d / 2)
	cam.size = d
	var high := await _shoot(view, Vector2i(int(w * 14), int(d * 14)), 1)
	for m in _mats:
		m.set_shader_parameter("high", ImageTexture.create_from_image(high))
	# 斜めから。平地（LAND）が地図の座標に重なる向き
	var f := Vector3(0, -sin(Shape.ELEV), -cos(Shape.ELEV))
	cam.basis = Basis(Vector3.RIGHT, Vector3(0, cos(Shape.ELEV), -sin(Shape.ELEV)), -f)
	cam.position = Vector3(w / 2, Shape.LAND, d / 2) - f * 200.0
	cam.size = b.size.y / Shape.UNIT
	var fine := Vector2i(b.size * SCALE)
	var art := await _shoot(view, fine * OVER, 0)
	art.resize(fine.x, fine.y, Image.INTERPOLATE_LANCZOS)
	var mark := await _shoot(view, fine, 2)
	mark.resize(fine.x / 2, fine.y / 2, Image.INTERPOLATE_BILINEAR)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	art.convert(Image.FORMAT_RGB8)
	mark.convert(Image.FORMAT_RGB8)
	for pair in [[art, "island", 0.92], [mark, "island_mark", 1.0]]:
		pair[0].generate_mipmaps()
		var tex := PortableCompressedTexture2D.new()
		tex.keep_compressed_buffer = true
		# 印は値として読むので、色を間引かない形で
		tex.create_from_image(pair[0], PortableCompressedTexture2D.COMPRESSION_MODE_LOSSY if pair[2] < 1.0 else PortableCompressedTexture2D.COMPRESSION_MODE_LOSSLESS, false, pair[2])
		ResourceSaver.save(tex, OUT + pair[1] + ".res")
	if not OS.get_cmdline_user_args().is_empty():
		art.save_png(OS.get_cmdline_user_args()[0])
	print("できた %.1f秒" % ((Time.get_ticks_msec() - t) / 1000.0))
	quit()


func _shoot(view: SubViewport, size: Vector2i, pass_no: int) -> Image:
	for m in _mats:
		m.set_shader_parameter("pass_no", pass_no)
	for g in _glows:
		g.visible = pass_no == 0
	view.size = size
	view.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	return view.get_texture().get_image()
