extends Node
## 歩くダンジョンの下ごしらえ。
## 入るときの待ち時間のほとんどは、シェーダーを端末に合わせて組み立てる時間（1つで何百ミリ秒もかかり、そのあいだ画面が止まる）。
## 地図や行き先を選ぶ画面にいるあいだに、1つずつ、指が離れているときに済ませておく。
## 一度作ったものは持ちつづけるので、戦闘から戻るときや、もう一度入るときには作り直さない。
##
## 済んでいないうちに入ったら、main.gd が残りを step() で1コマに1つずつ済ませる。

const Layout = preload("res://scenes/walk/walk_layout.gd")
const LAYOUTS := {
	"harbor_cellar": preload("res://scenes/walk/warehouse_layout.gd"),
	"fog_lighthouse": preload("res://scenes/walk/lighthouse_layout.gd"),
	"sunken_canal": preload("res://scenes/walk/canal_layout.gd"),
	"collapsing_shaft": preload("res://scenes/walk/shaft_layout.gd"),
	"frozen_pass": preload("res://scenes/walk/pass_layout.gd"),
	"sealed_quarry": preload("res://scenes/walk/quarry_layout.gd"),
	"gear_works": preload("res://scenes/walk/gearworks_layout.gd"),
}
const Geo = preload("res://scenes/walk/geo.gd")
const DIR := "res://assets/walk/"
const SHADERS := "res://scenes/walk/%s.gdshader"
## 仲間を斜め上から見る角度
const ELEV := 0.74
## 指を離してから、次の下ごしらえを始めるまでの秒
const QUIET := 0.3

## 地図や行き先を選ぶ画面にいるあいだだけ true（main.gd が決める）
var idle := false
## 下ごしらえをする町
var town := "verna"
## 済んだ仕事の名前
var _done: Dictionary = {}
var _shaders: Dictionary = {}
## 場所ごとに持っておくもの: layout、nav、place、water（水面のメッシュ）、mats
var _places: Dictionary = {}
## 下ごしらえを描く、画面に出ない小さな場所
var _view: SubViewport
var _flat: SubViewport
var _cam: Camera3D
var _wait := 0.5
var _down := false


func _input(ev: InputEvent) -> void:
	if ev is InputEventScreenTouch or ev is InputEventMouseButton:
		_down = ev.pressed
		_wait = maxf(_wait, QUIET)
	elif ev is InputEventScreenDrag:
		_wait = maxf(_wait, QUIET)


func _process(dt: float) -> void:
	if not idle or _down:
		return
	_wait -= dt
	if _wait > 0.0:
		return
	for g in _wanted():
		if not is_ready(g.id):
			var from := Time.get_ticks_msec()
			_wait = 99.0
			_forget()
			step(g.id)
			await RenderingServer.frame_post_draw
			# 重い端末ほど、あいだを長く空ける
			_wait = clampf((Time.get_ticks_msec() - from) / 1000.0, 0.1, 0.5)
			return
	idle = false


## 下ごしらえを始める（続ける）。town はいまいる町か、駒のいる場所
func begin(at: String) -> void:
	idle = true
	for g in GameData.data.dungeons:
		if g.walk and g.town == at:
			town = at


## いまの町の、歩けるダンジョン。途中のものがあれば、それを先に
func _wanted() -> Array:
	var out: Array = GameData.data.dungeons.filter(func(g): return g.walk and g.town == town)
	if RunState.in_dungeon:
		var now = RunState.dungeon.dungeon
		out = out.filter(func(g): return g.id == now.id) + out.filter(func(g): return g.id != now.id)
	return out


## ほかの町の場所は手放す（立体と絵がメモリを取るため）。シェーダーはどの町でも使うので残す
func _forget() -> void:
	for g in GameData.data.dungeons:
		if g.town != town and _places.has(g.id):
			_places.erase(g.id)
			for k in ["nav:", "place:", "draw:"]:
				_done.erase(k + g.id)


## その場所に、すぐ入れるか
func is_ready(id: String) -> bool:
	return left(id) == 0


## 残りの仕事の数
func left(id: String) -> int:
	var n := 0
	for j in _jobs(id):
		if not _done.has(j):
			n += 1
	return n


## その場所に入るまでに要る仕事。シェーダーは場所をまたいで1度だけ
func _jobs(id: String) -> Array:
	var look: Dictionary = layout(id).look
	var out: Array = ["solid", "body", "floor", "glow", "screen"]
	if not look.has("dry"):
		out.append("pond" if look.has("pond") else "water")
	if look.has("motes"):
		out.append("motes")
	if look.has("beam"):
		out.append("beam")
	if not layout(id).tower.is_empty():
		out.append("tower")
	if look.has("pond"):
		out.append("ring")
	return out + ["nav:" + id, "place:" + id, "draw:" + id]


## これからすぐ入るので、画面の外で一度描いておくのは要らない
func skip_draw(id: String) -> void:
	_done["draw:" + id] = true


## 残りの仕事を1つ済ませる。シェーダーは次に画面を描くときに組み立てられる
func step(id: String) -> void:
	for j in _jobs(id):
		if _done.has(j):
			continue
		_done[j] = true
		if j.begins_with("nav:"):
			nav(id)
		elif j.begins_with("place:"):
			mats(id)
			_place(id)
		elif j.begins_with("draw:"):
			_draw_place(id)
		else:
			_draw_shader(j)
		return


# --- 持っておくもの ---------------------------------------------------------

func layout(id: String) -> Layout:
	if not _places.has(id):
		_places[id] = {"layout": LAYOUTS[id].new(), "mats": {}}
	return _places[id]["layout"]


func nav(id: String) -> AStarGrid2D:
	var l := layout(id)
	if not _places[id].has("nav"):
		_places[id]["nav"] = l.nav()
	return _places[id]["nav"]


func _place(id: String) -> PackedScene:
	layout(id)
	if not _places[id].has("place"):
		_places[id]["place"] = load(DIR + id + "/place.scn")
	return _places[id]["place"]


func shader(key: String) -> Shader:
	if not _shaders.has(key):
		_shaders[key] = load(SHADERS % key)
	return _shaders[key]


## 水のしぶきの輪。色は使うたびに複製して変える
func ring_mat() -> StandardMaterial3D:
	if not _shaders.has("ring"):
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_color = Color(0.55, 0.85, 0.74, 0.55)
		_shaders["ring"] = m
	return _shaders["ring"]


func motes_mat(id: String) -> ShaderMaterial:
	var out := mats(id)
	if not out.has("motes"):
		var d: Dictionary = layout(id).look["motes"]
		var m := ShaderMaterial.new()
		m.shader = shader("motes")
		for k in ["size", "tint", "warm", "box", "twinkle"]:
			if d.has(k):
				m.set_shader_parameter(k, d[k])
		out["motes"] = m
	return out["motes"]


## 粉の粒。色に、場所の種と、多い少ないの順番を入れておく
func motes_mesh(id: String) -> ArrayMesh:
	if not _places[id].has("motes"):
		var q := RandomNumberGenerator.new()
		q.seed = 9
		var n: int = layout(id).look["motes"]["n"]
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in n:
			var c := Color(q.randf(), q.randf(), q.randf(), float(i) / n)
			for k in [[0, 0], [1, 1], [1, 0], [0, 0], [0, 1], [1, 1]]:
				st.set_color(c)
				st.set_uv(Vector2(k[0], k[1]))
				st.add_vertex(Vector3(k[0], k[1], 0.0))
		_places[id]["motes"] = st.commit()
	return _places[id]["motes"]


## 見る向き、画面の右、画面の上
func axes() -> Array[Vector3]:
	var f := Vector3(-sin(PI / 4) * cos(ELEV), -sin(ELEV), -cos(PI / 4) * cos(ELEV))
	var r := Vector3(cos(PI / 4), 0, -sin(PI / 4))
	return [f, r, r.cross(f)]


## その場所の材質。灯りの絵や霧の色は場所ごとに決まっている
func mats(id: String) -> Dictionary:
	var l := layout(id)
	var out: Dictionary = _places[id]["mats"]
	if not out.is_empty():
		return out
	for k in ["solid", "floor", "body"] + ([] if l.look.has("dry") else ["water"]) + ([] if l.tower.is_empty() else ["tower"]):
		var m := ShaderMaterial.new()
		m.shader = shader("pond" if k == "water" and l.look.has("pond") else k)
		m.set_shader_parameter("light_map", load(DIR + id + "/light.res"))
		m.set_shader_parameter("light_dir", load(DIR + id + "/dir.res"))
		m.set_shader_parameter("height_map", load(DIR + id + "/height.res"))
		m.set_shader_parameter("grain", load(DIR + "grain.res"))
		m.set_shader_parameter("paving", load(DIR + "paving.res"))
		m.set_shader_parameter("map_size", Vector2(l.W, l.H))
		m.set_shader_parameter("look", axes()[0])
		m.set_shader_parameter("height_scale", l.height_scale)
		m.set_shader_parameter("ambient_col", l.look["ambient"])
		m.set_shader_parameter("fog_col", l.look["fog"])
		m.set_shader_parameter("fog_power", l.look["fog_power"])
		m.set_shader_parameter("sea_y", l.water_y)
		m.set_shader_parameter("abyss", l.look.get("abyss", 0.0))
		m.set_shader_parameter("pond", 1.0 if l.look.has("pond") else 0.0)
		m.set_shader_parameter("pond_y", l.water_y)
		m.set_shader_parameter("sea", 1.0 if l.look["sea"] else 0.0)
		out[k] = m
	if l.tower.has("melt"):
		out["tower"].set_shader_parameter("melt", l.tower["melt"])
	return out


## 背景とカメラ。歩く場面と下ごしらえで同じにする（違うと、シェーダーが組み立て直しになる）
func set_stage(view: SubViewport, back: Color) -> Camera3D:
	view.own_world_3d = true
	view.msaa_3d = Viewport.MSAA_DISABLED
	view.positional_shadow_atlas_size = 0
	view.gui_disable_input = true
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = back
	view.add_child(env)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.near = 1.0
	cam.far = 220.0
	var a := axes()
	cam.basis = Basis(a[1], a[2], -a[0])
	view.add_child(cam)
	cam.make_current()
	return cam


## 建物と水面を view に置く。塔があれば、その節を返す
func put_place(id: String, view: SubViewport) -> Node3D:
	var l := layout(id)
	var m := mats(id)
	var house: Node3D = _place(id).instantiate()
	for c in house.get_node("Solid").get_children():
		c.material_override = m["solid"]
	for c in house.get_node("Floor").get_children():
		c.material_override = m["floor"]
	if house.has_node("Movers"):
		for c in house.get_node("Movers").get_children():
			c.material_override = m["solid"]
			c.extra_cull_margin = 2.0
	var tower: Node3D = null
	if house.has_node("Tower"):
		tower = house.get_node("Tower")
		if house.has_node("TowerFloor"):
			for c in house.get_node("TowerFloor").get_children():
				c.material_override = m["floor"]
		if house.has_node("Spin"):
			# 塔に付いて回る物は、塔と一緒に動くように中へ入れる
			var spin := house.get_node("Spin")
			for c in spin.get_children():
				c.material_override = m["tower"]
				c.extra_cull_margin = 200.0
			spin.owner = null
			spin.reparent(tower, false)
		for c in tower.get_children():
			if c is MeshInstance3D:
				c.material_override = m["tower"]
				# 動かして見せるので、画面の外の判定は広めにとる
				c.extra_cull_margin = 200.0
	if house.has_node("Turns"):
		for c in house.get_node("Turns").get_children():
			c.material_override = m["solid"]
			if c.get_meta("tower"):
				# 塔に付く歯車は、塔と一緒に動くように中へ入れる
				c.material_override = m["tower"]
				c.extra_cull_margin = 200.0
				c.owner = null
				c.reparent(tower, false)
	view.add_child(house)
	if l.look.has("dry"):
		return tower
	if not _places[id].has("water"):
		_places[id]["water"] = _water(l)
	var wm := MeshInstance3D.new()
	wm.mesh = _places[id]["water"]
	wm.material_override = m["water"]
	view.add_child(wm)
	return tower


func _water(l: Layout) -> ArrayMesh:
	var g := Geo.new()
	var y: float = l.water_y
	if l.look["sea"] or l.look.has("pond"):
		g.quad(Vector3(-90, y, l.H + 90), Vector3(l.W + 90, y, l.H + 90), Vector3(l.W + 90, y, -90), Vector3(-90, y, -90), Color.WHITE)
	else:
		for z in l.H:
			for x in l.W:
				var k := l.at(x, z)
				if k == Layout.WATER or k == Layout.BRIDGE:
					g.quad(Vector3(x - 0.5, y, z + 0.5), Vector3(x + 0.5, y, z + 0.5), Vector3(x + 0.5, y, z - 0.5), Vector3(x - 0.5, y, z - 0.5), Color.WHITE)
	return g.mesh()


# --- 画面に出ない所で一度描く ------------------------------------------------

func _studio() -> void:
	if _view != null:
		return
	_view = SubViewport.new()
	_view.size = Vector2i(16, 16)
	_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_view)
	_cam = set_stage(_view, Color.BLACK)
	_flat = SubViewport.new()
	_flat.size = Vector2i(16, 16)
	_flat.disable_3d = true
	_flat.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_flat)


func _draw_shader(key: String) -> void:
	_studio()
	if key == "screen":
		var t := TextureRect.new()
		t.size = Vector2(16, 16)
		t.texture = _view.get_texture()
		var sm := ShaderMaterial.new()
		sm.shader = shader(key)
		t.material = sm
		_shoot(_flat, t)
		return
	var mi := MeshInstance3D.new()
	mi.mesh = QuadMesh.new()
	if key == "ring":
		mi.material_override = ring_mat()
	else:
		var m := ShaderMaterial.new()
		m.shader = shader(key)
		mi.material_override = m
	# カメラのほうへ向けて、目の前に置く
	mi.basis = _cam.basis
	mi.position = axes()[0] * 10.0
	_cam.position = Vector3.ZERO
	_cam.size = 2.0
	_shoot(_view, mi)


func _draw_place(id: String) -> void:
	_studio()
	var all := SubViewport.new()
	all.size = Vector2i(16, 16)
	add_child(all)
	var l := layout(id)
	var cam := set_stage(all, Color.BLACK)
	put_place(id, all)
	# 歩く者と灯りの材質も、本番と同じ組み合わせで一度描く
	for m in [mats(id)["body"], _glow_mat()]:
		var g := Geo.new()
		g.box(Transform3D.IDENTITY, Vector3.ONE * 20.0, Color.WHITE)
		var mi := MeshInstance3D.new()
		mi.mesh = g.mesh()
		mi.material_override = m
		mi.position = Vector3(l.W * 0.5, 30.0, l.H * 0.5)
		all.add_child(mi)
	cam.position = Vector3(l.W * 0.5, 0, l.H * 0.5) - axes()[0] * 110.0
	cam.size = l.W + l.H
	all.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	all.queue_free()


func _glow_mat() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = shader("glow")
	return m


func _shoot(view: SubViewport, node: Node) -> void:
	view.add_child(node)
	view.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	node.queue_free()
