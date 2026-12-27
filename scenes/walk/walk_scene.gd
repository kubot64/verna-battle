extends Control
## 歩くダンジョン。斜め見下ろしの3Dの場所を3人で歩き、見えている敵に触れると戦闘になる。
##
## - 画面を押した所へ歩く。押したまま動かすと、指のほうへ歩き続ける。矢印キーと WASD でも歩ける。
## - 敵の群れはダンジョンの階ごとに1つ（雑魚4つとボス）。倒した群れは消え、4つ倒すとボスの部屋の門が開く。
## - 立体と灯りは tools/bake_walk.gd で作ったもの（assets/walk/）。重い計算は遊ぶときにはしない。
## - 3Dは画面の点より粗く描いて引きのばす（見た目の味と、スマホでの軽さのため）。

## 敵の群れに触れた。index は DungeonRun.picks の番号
signal met(index: int)
## 途中で出る（つづきから戻れる）
signal left

const Layout = preload("res://scenes/walk/walk_layout.gd")
const FoeGroup = preload("res://scenes/walk/foe_group.gd")
const Figure = preload("res://scenes/walk/figure.gd")
const Shapes = preload("res://scenes/walk/shapes.gd")
const Geo = preload("res://scenes/walk/geo.gd")

## 画面の横に入る広さ（マス）。縦の下限は間取りの view_min
const VIEW_W := 11.0
const SPEED := 5.3
const LAMPS := 10
const BODIES := 14
## 指を離したら止まる長押しの長さ（秒）。これより短ければ、押した所まで歩く
const HOLD := 0.28

## 直前に倒した群れ（なければ -1）。消えるところと、門の灯りがともるところを見せる
var just_won := -1
## 勝って戻ったときの知らせ。1行ずつ [見出し, 中身]
var news: Array = []

var _run
var _layout: Layout
var _nav: AStarGrid2D
var _view: SubViewport
var _cam: Camera3D
var _screen: TextureRect
var _mats: Dictionary = {}
var _f := Vector3.ZERO
var _r := Vector3.ZERO
var _u := Vector3.ZERO
var _view_h := 24.0
var _focus := Vector3.ZERO
var _zoom := 1.0
## 場所ごとの、画面に入る広さの倍率（_layout.view）
var _wide := 1.0

var _party: Array = []
var _pos := Vector2.ZERO
var _facing := Vector2(0, -1)
var _trail: PackedVector2Array = []
var _hand := Vector3.ZERO
var _lantern: Node3D
var _groups: Array = []
var _gate: Node3D
var _gate_open := false
var _beam: Node3D
var _beam_a := 0.6
var _gate_said := 0.0
## 遠くからも見せる塔と、その遠さ（0 なら本当の場所）
var _tower: Node3D
var _away := 0.0
## 塔の根もとの灯り。塔が本当の場所にあるときだけ見せる
var _foot_glows: Array = []
## ボスと向き合って戦闘に入るまでの残り（0 なら何もない）
var _facing_boss := 0.0
## 水の下を泳ぐ大きな影（沈んだ運河通り）
var _lurker: Array[Node3D] = []
var _lurk_path := 0
var _lurk_at := 0.0
var _lurk_way := 1.0

## 空中を舞う粉（坑道の土ぼこり、峠の雪、採掘場のきらめき）
var _motes: MeshInstance3D
var _drift := Vector3.ZERO
## 塔に付いて回る物（巻き上げ塔の車輪）
var _spin: Node3D
## まわりつづける歯車と、流れつづけるベルト（止まらない歯車工場）
var _turns: Array = []
var _movers: Array = []
var _clock := 0.0
## 戦闘の仕掛けの気配（落盤・吹雪）。次に起こるまでの秒と、いまの強さ
var _stir_wait := 5.0
var _gust := 0.0
var _shake := 0.0

## ベルトに運ばれているだけで、歩いてはいない
var _carried := false
var _pressing := false
var _press_time := 0.0
var _press_at := Vector2.ZERO
var _goal = null
var _path: PackedVector2Array = []
var _repath := 0.0
var _ring: MeshInstance3D
var _ring_t := 1.0

var _calm := 1.2
var _busy := false
var _lamp_t := 0.0
var _toast: Label
var _toast_tween: Tween
var _debug_speed := 0.0


func _ready() -> void:
	_run = RunState.dungeon
	if just_won >= 0:
		_facing = _run.met_dir
	mouse_filter = Control.MOUSE_FILTER_STOP
	var id: String = _run.dungeon.id
	_layout = WalkReady.layout(id)
	_nav = WalkReady.nav(id)
	var a := WalkReady.axes()
	_f = a[0]
	_r = a[1]
	_u = a[2]
	_build_view()
	_build_party()
	_build_foes()
	_build_gate()
	_build_lurker()
	_build_motes()
	_build_ui()
	resized.connect(_fit)
	_fit()
	_wide = _wide_goal()
	_focus = _focus_goal()
	_lamps()
	_step_view(0.0)
	_set_screen("fade", 0.0)
	create_tween().tween_method(func(v): _set_screen("fade", v), 0.0, 1.0, 0.45)
	if just_won >= 0:
		_show_beaten()
		_show_news()
	else:
		# 入るときの黒い画面（main.gd の _open_walk）に出ている名前を、そのまま引きつぐ
		_say(_run.dungeon.name, 1.8 if _run.beaten.is_empty() and _run.walk_pos == null else 0.4)
		_toast.modulate.a = 1.0


## この場所を歩くときの曲（bgm.gd の名前）
func song() -> String:
	return _layout.look["song"]


# --- 組み立て --------------------------------------------------------------

func _build_view() -> void:
	_view = SubViewport.new()
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_view)
	_cam = WalkReady.set_stage(_view, _layout.look["back"])
	_mats = WalkReady.mats(_run.dungeon.id).duplicate()
	_tower = WalkReady.put_place(_run.dungeon.id, _view)
	for l in _layout.lamps:
		if l.has("hidden") and not l.has("glow"):
			continue
		var g := _glow(l.get("glow", 3.4 if not l.has("table") else 1.6))
		g.position = l.get("at", Vector3(l["x"], l["y"] - 0.02, l["z"]))
		if l.has("tower"):
			# 塔と同じように、遠いあいだは陸のうしろに隠れる
			if not _mats.has("far_glow"):
				_mats["far_glow"] = _mats["glow"].duplicate()
				_mats["far_glow"].set_shader_parameter("look", _f)
				_mats["far_glow"].set_shader_parameter("sea_y", _layout.water_y)
				if l.has("tint"):
					_mats["far_glow"].set_shader_parameter("tint", l["tint"])
			g.material_override = _mats["far_glow"]
			_tower.add_child(g)
		else:
			_view.add_child(g)
			if l.has("tint"):
				# 緑のランタンや、結晶の光
				var key := "glow %s" % l["tint"]
				if not _mats.has(key):
					_mats[key] = _mats["glow"].duplicate()
					_mats[key].set_shader_parameter("tint", l["tint"])
				g.material_override = _mats[key]
		if l.has("foot"):
			_foot_glows.append(g)
	_build_beam()
	_ring = MeshInstance3D.new()
	var rg := Geo.new()
	for k in 24:
		var a := TAU * k / 24.0
		var b := TAU * (k + 1) / 24.0
		rg.quad(Vector3(sin(a), 0, cos(a)), Vector3(sin(b), 0, cos(b)), Vector3(sin(b), 0, cos(b)) * 0.8, Vector3(sin(a), 0, cos(a)) * 0.8, Color(1.0, 0.8, 0.5, 0.5))
	_ring.mesh = rg.mesh()
	_ring.material_override = _mats["body"]
	_ring.visible = false
	_view.add_child(_ring)
	_screen = TextureRect.new()
	_screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_screen.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_screen.stretch_mode = TextureRect.STRETCH_SCALE
	_screen.texture = _view.get_texture()
	_screen.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sm := ShaderMaterial.new()
	sm.shader = WalkReady.shader("screen")
	_screen.material = sm
	add_child(_screen)


## 灯台の回る光。向かい合った2本の帯を、縦と横の板を重ねて作る
func _build_beam() -> void:
	if not _layout.look.has("beam"):
		return
	_beam = Node3D.new()
	_beam.position = _layout.look["beam"]
	(_tower if _tower != null else _view).add_child(_beam)
	var m := ShaderMaterial.new()
	m.shader = WalkReady.shader("beam")
	m.set_shader_parameter("beam_land", _layout.look["land"])
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for way in [1.0, -1.0]:
		for up in 2:
			var side := Vector3(0, 0, 1) if up == 0 else Vector3(0, 1, 0)
			var p := []
			for q in [[0.0, 1.2], [1.0, 1.2], [1.0, 60.0], [0.0, 60.0]]:
				var wide: float = 0.6 + q[1] * 0.10
				# 遠くほど少し下がる
				p.append([Vector3(way * q[1], -q[1] * 0.10, 0) + side * wide * (q[0] * 2.0 - 1.0), Vector2(q[0], q[1] / 60.0)])
			for i in [0, 1, 2, 0, 2, 3]:
				st.set_uv(p[i][1])
				st.add_vertex(p[i][0])
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = m
	_beam.add_child(mi)


func _glow(size: float) -> MeshInstance3D:
	if not _mats.has("glow"):
		var m := ShaderMaterial.new()
		m.shader = WalkReady.shader("glow")
		_mats["glow"] = m
		_mats["glow_mesh"] = QuadMesh.new()
	var mi := MeshInstance3D.new()
	mi.mesh = _mats["glow_mesh"]
	mi.material_override = _mats["glow"]
	mi.scale = Vector3.ONE * size
	return mi


func _build_party() -> void:
	_pos = _run.walk_pos if _run.walk_pos != null else _layout.start
	if not _can_stand(_pos):
		_pos = _layout.start
		if _run.guards_left() <= 0:
			_pos = _layout.gate + _layout.gate_out() * 1.6 if _layout.door.is_empty() else _layout.door["up"]
	for i in RunState.progress.lineup.size():
		var id := str(RunState.progress.lineup[i])
		var col := Color.WHITE
		for d in GameData.data.party:
			if d.id == id:
				col = d.color
		var fig := Figure.new()
		_view.add_child(fig)
		fig.setup(id, col, _mats["body"])
		fig.rotation.y = atan2(_facing.x, _facing.y)
		_party.append(fig)
	_lantern = _glow(1.5)
	_party[0].carry_lantern(_lantern)
	# 後ろの2人が並ぶ足あと。入口では水路の側に並ぶ
	for back in [-_facing, Vector2(0.2, 1.0), Vector2(1.0, 0.2), Vector2(-1.0, 0.0), Vector2(0.0, -1.0)]:
		if clear_line(_pos, _pos + back * 1.9):
			for k in 20:
				_trail.append(_pos + back * 1.9 * (1.0 - k / 19.0))
			break
	if _trail.is_empty():
		_trail.append(_pos)
	_place_party(0.0, 0.0)
	_hand = _up(_pos, 1.05)


## 前に閉じた場所から始めてよいか。間取りが変わって床でない、門の先なのに門が閉じている、ボスのすぐそば、なら入口から
func _can_stand(p: Vector2) -> bool:
	if not free_at(p):
		return false
	if _run.guards_left() > 0:
		if _layout.zone(p) != _layout.zone(_layout.start):
			return false
	return p.distance_to(_layout.homes.back()) > _layout.boss_near + 0.8 or just_won >= 0


func _build_foes() -> void:
	for i in _run.picks.size():
		if _run.beaten.has(i):
			continue
		_groups.append(_make_group(i))


func _make_group(i: int) -> FoeGroup:
	var g := FoeGroup.new()
	g.index = i
	g.home = _layout.homes[i]
	g.roam = _layout.roam[i]
	g.boss = i == _run.picks.size() - 1
	g.pos = g.home
	g._goal = g.home
	var enc = GameData.data.find_encounter(_run.picks[i])
	var ids: Array = enc.enemies.duplicate()
	# ボスの腕は、体の図の一部として描く
	ids = ids.filter(func(id): return not GameData.data.enemies[id].gimmick.has("arm_skill"))
	if not g.boss:
		# 格の高い敵が先頭に立つ
		ids.sort_custom(func(a, b): return GameData.data.enemies[a].rank > GameData.data.enemies[b].rank)
	for k in ids.size():
		var def = GameData.data.enemies[ids[k]]
		var fig := Figure.new()
		_view.add_child(fig)
		fig.setup(ids[k], def.color, _mats["body"])
		var off := Vector2.ZERO
		if g.boss:
			off = Vector2((k - (ids.size() - 1) / 2.0) * 1.5, 0.0 if ids[k] == "black_sail" else 0.55)
			if ids.has("crystal"):
				# 大きな守護者の左右に、結晶を離して置く
				off = Vector2(0.707, -0.707) * (k - (ids.size() - 1) / 2.0) * 3.0 + Vector2(0.9, 0.9) * float(ids[k] == "crystal")
			fig.rotation.y = 0.0 if fig.still else PI / 4
		elif k > 0:
			off = Vector2.from_angle(PI * 0.25 + k * TAU / 3.0 + i) * (0.75 if fig.beast else 0.95)
		else:
			fig.rotation.y = randf() * TAU
		if fig.beast and k == 0 and fig.kind != "crab":
			g.run_speed = 4.1
		g.members.append({"node": fig, "off": off, "p": g.home + off})
		fig.position = _up(g.home + off)
	return g


## 門の格子と、倒した群れの数だけともる4つの灯り
func _build_gate() -> void:
	_gate = Node3D.new()
	var out := _layout.gate_out()
	_gate.position = _up(_layout.gate + out * (0.75 if _layout.door.is_empty() else 0.0))
	_gate.position.y = _layout.ground(_layout.gate + out * 1.2)
	_gate.rotation.y = _layout.gate_a
	_view.add_child(_gate)
	var g := Geo.new()
	for k in 8:
		g.box(Geo.at(-1.14 + k * 0.326, 1.25, 0), Vector3(0.085, 2.5, 0.085), Shapes.IRON)
	for y in [0.35, 1.2, 2.05]:
		g.box(Geo.at(0, y, 0.0), Vector3(2.6, 0.1, 0.11), Geo.dim(Shapes.WOOD, 0.8))
	var bars := MeshInstance3D.new()
	bars.name = "Bars"
	bars.mesh = g.mesh()
	bars.material_override = _mats["body"]
	_gate.add_child(bars)
	var n: int = _run.picks.size() - 1
	var lit: int = _run.beaten.size() - (1 if just_won >= 0 else 0)
	for k in n:
		var lamp := Node3D.new()
		lamp.name = "Lamp%d" % k
		lamp.position = Vector3((k - (n - 1) / 2.0) * 0.7, 2.14 if _layout.door.is_empty() else 2.75, 0.3 if _layout.door.is_empty() else 0.55)
		_gate.add_child(lamp)
		_light_lamp(k, k < lit)
	_set_gate(lit >= n)


func _light_lamp(k: int, on: bool) -> void:
	var lamp := _gate.get_node("Lamp%d" % k)
	for c in lamp.get_children():
		c.free()
	var g := Geo.new()
	Shapes.lantern(g, Transform3D.IDENTITY, on)
	var mi := MeshInstance3D.new()
	mi.mesh = g.mesh()
	mi.material_override = _mats["body"]
	lamp.add_child(mi)
	if on:
		var gl := _glow(1.7)
		gl.position = Vector3(0, 0.16, 0)
		lamp.add_child(gl)


func _set_gate(open: bool) -> void:
	_gate_open = open
	_gate.get_node("Bars").position.y = 2.25 if open else 0.0
	_gate_nav(open)


func _gate_nav(open: bool) -> void:
	# 扉は通り抜けず、近づくと別の床へ移る（_doors）
	if not _layout.door.is_empty():
		return
	var out := _layout.gate_out()
	var side := Vector2(absf(out.y), absf(out.x))
	var a := _layout.nav_cell(_layout.gate + out * 0.45 - side * 1.4)
	var b := _layout.nav_cell(_layout.gate + out * 1.1 + side * 1.4)
	for z in range(a.y, b.y + 1):
		for x in range(a.x, b.x + 1):
			var p := _layout.nav_pos(Vector2i(x, z))
			_nav.set_point_solid(Vector2i(x, z), not open or not _layout.walkable(roundi(p.x - side.x * 0.27), roundi(p.y - side.y * 0.27)) or not _layout.walkable(roundi(p.x + side.x * 0.27), roundi(p.y + side.y * 0.27)))


## 水の下を泳ぐ大きな影。ボスの手前の4組が残っているあいだ、仲間のいるあたりの水路を行き来する
func _build_lurker() -> void:
	if not _layout.look.has("lurker") or _run.guards_left() <= 0:
		return
	var c := Color(0.0002, 0.0006, 0.0005, 0)
	for k in 9:
		var g := Geo.new()
		var w: float = [0.62, 1.0, 1.25, 1.35, 1.2, 0.9, 0.62, 0.42, 0.22][k]
		g.ball(Transform3D.IDENTITY, Vector3(w, 0.42 if k else 0.3, 0.92), 8, c)
		if k == 0:
			g.ball(Geo.at(0, 0.02, 0.95), Vector3(0.42, 0.22, 0.85), 8, c)
			for d in [-1, 1]:
				g.ball(Geo.at(d * 0.34, 0.3, 0.2), Vector3(0.13, 0.11, 0.13), 6, Color(1.0, 0.85, 0.25, 1.0))
		for d in [-1, 1]:
			g.lathe(Geo.at(d * w * 0.3, 0.3, 0), [Vector2(0.18, 0.0), Vector2(0, 0.26)], 4, Geo.dim(c, 0.8))
		if k in [2, 5]:
			for d in [-1, 1]:
				g.rod(Vector3(d * w * 0.8, -0.05, 0), Vector3(d * (w + 0.75), -0.25, -0.55), 0.17, c, 5)
		var mi := MeshInstance3D.new()
		mi.mesh = g.mesh()
		mi.material_override = _mats["solid"]
		_view.add_child(mi)
		_lurker.append(mi)
	_lurk_path = _lurk_near()
	# 入ってすぐ、前の橋の下をくぐるところから見せる
	_lurk_at = 6.0


## 仲間にいちばん近い水路
func _lurk_near() -> int:
	var best := 0
	var best_d := 1e9
	for i in _layout.look["lurker"].size():
		for p in _layout.look["lurker"][i]:
			if p.distance_to(_pos) < best_d:
				best_d = p.distance_to(_pos)
				best = i
	return best


func _lurk_point(way: Array, at: float) -> Vector2:
	at = maxf(at, 0.0)
	for i in way.size() - 1:
		var l: float = way[i].distance_to(way[i + 1])
		if at <= l:
			return way[i].lerp(way[i + 1], at / l)
		at -= l
	return way.back()


func _step_lurker(dt: float) -> void:
	if _lurker.is_empty():
		return
	var ways: Array = _layout.look["lurker"]
	var long := 0.0
	var way: Array = ways[_lurk_path]
	for i in way.size() - 1:
		long += way[i].distance_to(way[i + 1])
	_lurk_at += dt * 3.4
	if _lurk_at > long + 14.0:
		# はしまで行ったら、いまいる所の水路に、行きと帰りを入れかえて出直す
		_lurk_way = -_lurk_way
		_lurk_at = 0.0
		var next := _lurk_near()
		if next != _lurk_path:
			_lurk_path = next
			_lurk_way = 1.0
		return
	for k in _lurker.size():
		var at := _lurk_at - k * 1.05
		var p := _lurk_point(way, at if _lurk_way > 0.0 else long - at)
		var q := _lurk_point(way, at + 0.7 if _lurk_way > 0.0 else long - at - 0.7)
		var side := (q - p).orthogonal().normalized() if q.distance_to(p) > 0.01 else Vector2.ZERO
		p += side * sin(_lurk_at * 1.5 - k * 0.55) * (0.10 + 0.05 * k)
		# 道のはしでは深くもぐる
		var edge := minf(clampf(at / 5.0, 0.0, 1.0), clampf((long - at) / 5.0, 0.0, 1.0))
		var y := lerpf(-3.6, _layout.water_y - 0.66, edge) + sin(_lurk_at * 0.7 - k * 0.4) * 0.10
		_lurker[k].position = Vector3(p.x, y, p.y)
		_lurker[k].visible = at > 0.0 and at < long
		if q.distance_to(p) > 0.05:
			_lurker[k].rotation.y = atan2(q.x - p.x, q.y - p.y)


## 空中の粉。仲間のまわりだけに置き、シェーダーの中で回す（motes.gdshader）
func _build_motes() -> void:
	_spin = _tower.get_node_or_null("Spin") if _tower != null else null
	for c in _view.find_children("*", "MeshInstance3D", true, false):
		if c.has_meta("axis"):
			_turns.append(c)
		elif c.has_meta("step"):
			_movers.append(c)
	if not _layout.look.has("motes"):
		return
	var d: Dictionary = _layout.look["motes"]
	_mats["motes"] = WalkReady.motes_mat(_run.dungeon.id)
	_motes = MeshInstance3D.new()
	_motes.mesh = WalkReady.motes_mesh(_run.dungeon.id)
	_motes.material_override = _mats["motes"]
	_motes.extra_cull_margin = 500.0
	_view.add_child(_motes)
	_drift = d["flow"] * 20.0


## 坑道のきしみと落石、峠の吹雪。見せるだけで、歩くじゃまはしない
func _step_stir(dt: float) -> void:
	_clock += dt
	if _spin != null:
		# 車輪は、きしみながらゆっくり行きつ戻りつする
		var c: Vector3 = _layout.look["spin"]
		var a := sin(_clock * 0.21) * 1.4 + sin(_clock * 0.9) * 0.05
		var turn := Basis(Vector3(sin(PI / 4), 0, cos(PI / 4)), a)
		_spin.transform = Transform3D(turn, c - turn * c)
	for t in _turns:
		var at: Vector3 = t.get_meta("at")
		var way := Basis(t.get_meta("axis"), fposmod(_clock * float(t.get_meta("speed")), TAU))
		t.transform = Transform3D(way, at - way * at)
	for b in _movers:
		b.position = b.get_meta("step") * fposmod(_clock * float(b.get_meta("speed")), 1.0)
	_shake = maxf(_shake - dt * 1.6, 0.0)
	_gust = maxf(_gust - dt * 0.35, 0.0)
	if _layout.look.has("stir") and dt > 0.0:
		_stir_wait -= dt
		if _stir_wait <= 0.0:
			_stir_wait = randf_range(9.0, 14.0)
			_stir()
	if _motes == null:
		return
	var d: Dictionary = _layout.look["motes"]
	var blow := smoothstep(0.0, 1.0, minf(_gust, 1.0))
	_drift += (d["flow"] as Vector3).lerp(d.get("gust", d["flow"]), blow) * dt
	_mats["motes"].set_shader_parameter("center", _up(_pos, 2.0) + _u * 5.0)
	_mats["motes"].set_shader_parameter("drift", _drift)
	_mats["motes"].set_shader_parameter("amount", lerpf(d["amount"], 1.0, blow))
	_mats["motes"].set_shader_parameter("streak", (d.get("streak", Vector2.ZERO) as Vector2) * (0.25 + blow))


func _stir() -> void:
	match _layout.look["stir"]:
		"rockfall":
			# 天井がきしみ、道から外れた所へ小石が落ちる
			_shake = 1.0
			Sfx.play("heavy", 0.42, -13.0)
			var at := _pos + Vector2.from_angle(randf() * TAU) * randf_range(3.0, 5.5)
			for k in 7:
				var g := Geo.new()
				var s := randf_range(0.07, 0.2)
				g.box(Geo.at(0, 0, 0, randf() * 3.0, randf() * 3.0), Vector3(s, s * 0.8, s), Color(0.34, 0.28, 0.235, 0))
				var mi := MeshInstance3D.new()
				mi.mesh = g.mesh()
				mi.material_override = _mats["body"]
				var p := at + Vector2(randf_range(-0.9, 0.9), randf_range(-0.9, 0.9))
				var y: float = _layout.ground(p) if _layout.walkable(roundi(p.x), roundi(p.y)) else -9.0
				mi.position = Vector3(p.x, y + 11.0, p.y)
				_view.add_child(mi)
				var t := create_tween()
				t.tween_interval(0.25 + k * 0.07)
				t.tween_property(mi, "position:y", y + s * 0.4, 0.75).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
				t.tween_property(mi, "position:y", y + 0.25, 0.1).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
				t.tween_property(mi, "position:y", y + s * 0.4, 0.1).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
				t.tween_interval(1.2)
				t.tween_property(mi, "scale", Vector3.ONE * 0.01, 0.4)
				t.tween_callback(mi.queue_free)
		"blizzard":
			_gust = 2.4


## 地面を割って出てくるときに飛び散るかけら
func _burst(at: Vector2) -> void:
	Sfx.play("heavy", 0.5, -2.0)
	_shake = 1.6
	var y: float = _layout.ground(at)
	for k in 22:
		var g := Geo.new()
		var s := randf_range(0.12, 0.42)
		g.box(Geo.at(0, 0, 0, randf() * 3.0, randf() * 3.0), Vector3(s, s * 0.8, s), (_layout.look.get("rubble", Color(0.34, 0.27, 0.215, 0)) as Color).darkened(randf() * 0.3))
		var mi := MeshInstance3D.new()
		mi.mesh = g.mesh()
		mi.material_override = _mats["body"]
		var dir := Vector2.from_angle(TAU * k / 22.0 + randf())
		mi.position = Vector3(at.x + dir.x, y, at.y + dir.y)
		_view.add_child(mi)
		var far := dir * randf_range(1.6, 3.4)
		var up := randf_range(1.0, 2.8)
		var time := 0.35 + up * 0.13
		var t := create_tween()
		t.tween_method(func(q: float): mi.position = Vector3(at.x + dir.x + far.x * q, y + 4.0 * up * q * (1.0 - q) + 0.05, at.y + dir.y + far.y * q), 0.0, 1.0, time * 2.0)
		t.parallel().tween_property(mi, "rotation", Vector3(randf() * 9.0, randf() * 5.0, 0), time * 2.0)
		t.tween_interval(0.8 + randf())
		t.tween_property(mi, "scale", Vector3.ONE * 0.01, 0.35)
		t.tween_callback(mi.queue_free)


## 水から大きなものが上がるしぶきの輪
func splash(at: Vector2) -> void:
	if not _layout.look.has("pond"):
		_burst(at)
		return
	Sfx.play("heavy", 0.55, -4.0)
	for k in 3:
		var g := Geo.new()
		for i in 28:
			var a := TAU * i / 28.0
			var b := TAU * (i + 1) / 28.0
			g.quad(Vector3(sin(a), 0, cos(a)), Vector3(sin(b), 0, cos(b)), Vector3(sin(b), 0, cos(b)) * 0.95, Vector3(sin(a), 0, cos(a)) * 0.95, Color.WHITE)
		var mi := MeshInstance3D.new()
		mi.mesh = g.mesh()
		var m := WalkReady.ring_mat().duplicate()
		mi.material_override = m
		mi.position = Vector3(at.x - 1.4, _layout.water_y + 0.03, at.y - 1.4)
		mi.scale = Vector3.ONE * 0.4
		_view.add_child(mi)
		var t := create_tween()
		t.tween_interval(k * 0.22)
		t.tween_property(mi, "scale", Vector3(5.5 + k, 1, 5.5 + k), 1.3).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
		t.parallel().tween_property(m, "albedo_color:a", 0.0, 1.3)
		t.tween_callback(mi.queue_free)


## 画面の上のほうに出す言葉。入るときの黒い画面でも、同じ場所に名前を出す
static func top_label() -> Label:
	var l := Label.new()
	l.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	l.offset_top = 92
	l.offset_bottom = 130
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", 22)
	l.add_theme_color_override("font_color", Color(1.0, 0.93, 0.8))
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	l.add_theme_constant_override("outline_size", 8)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _build_ui() -> void:
	var back := Button.new()
	back.text = "◀ 行き先"
	back.position = Vector2(8, 8)
	back.custom_minimum_size = Vector2(88, 40)
	back.add_theme_font_size_override("font_size", 14)
	back.flat = true
	back.modulate = Color(1, 1, 1, 0.75)
	back.focus_mode = Control.FOCUS_NONE
	back.pressed.connect(func():
		if not _busy:
			_run.walk_pos = _safe_pos()
			left.emit())
	add_child(back)
	_toast = top_label()
	_toast.modulate.a = 0.0
	add_child(_toast)


func _say(text: String, time: float = 1.6) -> void:
	_toast.text = text
	if _toast_tween != null:
		_toast_tween.kill()
	_toast_tween = create_tween()
	_toast_tween.tween_property(_toast, "modulate:a", 1.0, 0.25)
	_toast_tween.tween_interval(time)
	_toast_tween.tween_property(_toast, "modulate:a", 0.0, 0.5)


## 勝って戻ったときの知らせ（閃いた技・伸びた能力）。画面の下に出て、歩いていてもじゃまをせず、しばらくして消える
func _show_news() -> void:
	if news.is_empty():
		return
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0, 0, 0, 0.62)
	style.set_corner_radius_all(8)
	style.set_content_margin_all(12)
	panel.add_theme_stylebox_override("panel", style)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	panel.offset_bottom = -36
	panel.offset_top = -36
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 4)
	grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(grid)
	for line in news:
		for i in 2:
			var l := Label.new()
			l.text = str(line[i])
			l.add_theme_font_size_override("font_size", 16)
			l.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var gold: bool = str(line[0]) in ["閃いた", "得意な連携"]
			l.add_theme_color_override("font_color", Color(1.0, 0.84, 0.3) if gold else (Color(1, 1, 1, 0.75) if i == 0 else Color(0.55, 0.95, 0.55)))
			grid.add_child(l)
	add_child(panel)
	panel.modulate.a = 0.0
	var t := create_tween()
	t.tween_property(panel, "modulate:a", 1.0, 0.3).set_delay(0.3)
	t.tween_interval(3.2 + 0.5 * news.size())
	t.tween_property(panel, "modulate:a", 0.0, 0.6)
	t.tween_callback(panel.queue_free)


func _fit() -> void:
	var s := size
	if s.x < 2 or s.y < 2:
		return
	var asp := s.x / s.y
	_view_h = maxf(VIEW_W / asp, _layout.view_min)
	# 1つの粒が画面の約1点ぶん。横長の大きな画面では粗くして軽くする
	var k := minf(1.0, 900.0 / maxf(s.x, s.y))
	_view.size = Vector2i(int(ceil(s.x * k)), int(ceil(s.y * k)))


func _set_screen(key: String, v: Variant) -> void:
	(_screen.material as ShaderMaterial).set_shader_parameter(key, v)


# --- 道 --------------------------------------------------------------------

func free_at(p: Vector2) -> bool:
	return not _nav.is_point_solid(_layout.nav_cell(p))


## a から b まで、まっすぐ歩けるか
func clear_line(a: Vector2, b: Vector2) -> bool:
	var d := b - a
	var n := int(ceil(d.length() / 0.2))
	for i in range(1, n + 1):
		if not free_at(a + d * (float(i) / n)):
			return false
	return true


func _near_free(p: Vector2) -> Vector2:
	var c := _layout.nav_cell(p)
	var best := _pos
	var best_d := 1e9
	for rad in range(0, 9):
		for dz in range(-rad, rad + 1):
			for dx in range(-rad, rad + 1):
				if maxi(absi(dx), absi(dz)) != rad:
					continue
				var q := c + Vector2i(dx, dz)
				if _nav.is_in_boundsv(q) and not _nav.is_point_solid(q):
					var at := _layout.nav_pos(q)
					if _layout.zone(at) != _layout.zone(_pos):
						continue
					var d := at.distance_squared_to(p)
					if d < best_d:
						best_d = d
						best = at
		if best_d < 1e8:
			return best
	return best


## a から b への道。まっすぐ行ける所は1つにまとめる
func find_path(a: Vector2, b: Vector2) -> PackedVector2Array:
	var out := PackedVector2Array()
	if not free_at(a):
		a = _near_free(a)
	if not free_at(b):
		b = _near_free(b)
	var raw := _nav.get_id_path(_layout.nav_cell(a), _layout.nav_cell(b), true)
	if raw.is_empty():
		return out
	var pts := PackedVector2Array()
	for c in raw:
		pts.append(_layout.nav_pos(c))
	if _layout.nav_cell(b) == raw[raw.size() - 1]:
		pts[pts.size() - 1] = b
	var at := a
	var i := 0
	while i < pts.size():
		var j := i
		while j + 1 < pts.size() and clear_line(at, pts[j + 1]):
			j += 1
		out.append(pts[j])
		at = pts[j]
		i = j + 1
	return out


# --- 操作 ------------------------------------------------------------------

func _gui_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
		if ev.pressed:
			_pressing = true
			_press_time = 0.0
			_press_at = ev.position
			_repath = 0.0
			var g := _ground(ev.position)
			_goal = g if free_at(g) else _near_free(g)
			_path = find_path(_pos, _goal)
			_ring.position = _up(_goal, 0.04)
			_ring_t = 0.0
		elif _pressing:
			_pressing = false
			if _press_time > HOLD:
				_goal = null
				_path.clear()
		accept_event()
	elif ev is InputEventMouseMotion and _pressing:
		_press_at = ev.position


## 画面の点が指す床の場所
func _ground(p: Vector2) -> Vector2:
	var h := _shown()
	var w := h * size.x / size.y
	var at := _focus + _r * ((p.x / size.x - 0.5) * w) + _u * ((0.5 - p.y / size.y) * h)
	# 段のある所では、当たった床の高さで取り直す
	var y: float = _layout.ground(_pos)
	var q := at
	for i in 4:
		q = at + _f * ((y - at.y) / _f.y)
		var g := Vector2(q.x, q.z)
		if _layout.walkable(roundi(g.x), roundi(g.y)):
			y = _layout.ground(g)
	var on := Vector2(q.x, q.z)
	# 塔の扉のある側を押したら、扉へ向かう
	if _tower != null and not _layout.door.is_empty() and _away <= 0.0 and _layout.zone(_pos) == 0:
		var t: Vector2 = _layout.tower["at"]
		var foot := Vector3(t.x, _layout.ground(_layout.door["in"]), t.y)
		if absf((at - foot).dot(_r)) < _layout.tower["r"] and (at - foot).dot(_u) > -2.4 and _pos.distance_to(_layout.door["in"]) < 11.0:
			return _layout.door["in"]
	return on


## いま画面の縦に入っている広さ
func _shown() -> float:
	return _view_h * _zoom * _wide


## 床の上の点。lift だけ浮かせる
func _up(p: Vector2, lift: float = 0.0) -> Vector3:
	return Vector3(p.x, _layout.ground(p) + lift, p.y)


func _keys() -> Vector2:
	var v := Vector2.ZERO
	if Input.is_physical_key_pressed(KEY_LEFT) or Input.is_physical_key_pressed(KEY_A):
		v.x -= 1
	if Input.is_physical_key_pressed(KEY_RIGHT) or Input.is_physical_key_pressed(KEY_D):
		v.x += 1
	if Input.is_physical_key_pressed(KEY_UP) or Input.is_physical_key_pressed(KEY_W):
		v.y += 1
	if Input.is_physical_key_pressed(KEY_DOWN) or Input.is_physical_key_pressed(KEY_S):
		v.y -= 1
	if v == Vector2.ZERO:
		return v
	# 画面の上 = 奥
	var up := Vector2(_f.x, _f.z).normalized()
	return (Vector2(_r.x, _r.z) * v.x + up * v.y).normalized()


## 壁に当たったら、壁に沿ってすべる
func _slide(dir: Vector2, step: float) -> Vector2:
	for a in [0.0, 0.5, -0.5, 1.0, -1.0]:
		var q: Vector2 = _pos + dir.rotated(a) * step
		if free_at(q):
			return q
	return _pos


## 動くベルトの上なら、流れる向き。でなければ ZERO
func _belt(p: Vector2) -> Vector2:
	for b in _layout.look.get("belts", []):
		if (b["rect"] as Rect2).has_point(p):
			return b["dir"]
	return Vector2.ZERO


func _walk(dt: float) -> void:
	var from := _pos
	var step := SPEED * dt
	var belt := _belt(_pos)
	var push: float = _layout.look.get("belt_speed", 0.0)
	if belt != Vector2.ZERO:
		# 流れに乗れば速く、さからえば遅い
		step += _facing.dot(belt) * push * dt
	var key := _keys()
	if key != Vector2.ZERO:
		_goal = null
		_path.clear()
		_pos = _slide(key, step)
	elif _pressing and _press_time > HOLD:
		# 押したまま: 指のほうへ
		var g := _ground(_press_at)
		var d := g - _pos
		if d.length() > 0.35:
			if clear_line(_pos, g):
				_pos += d.normalized() * minf(step, d.length())
				_path.clear()
			else:
				_repath -= dt
				if _repath <= 0.0:
					_repath = 0.15
					var to := _near_free(g)
					_path = find_path(_pos, to)
					var l := 0.0
					var at := _pos
					for p in _path:
						l += at.distance_to(p)
						at = p
					# 壁の向こうを指しているだけなら、遠回りはしない
					if l > d.length() * 2.0 + 4.0:
						_path.clear()
				if _path.is_empty():
					_pos = _slide(d.normalized(), step)
				else:
					_follow(step)
	else:
		_follow(step)
	var moved := _pos - from
	var speed := moved.length() / maxf(dt, 0.001)
	_debug_speed = speed
	_carried = belt != Vector2.ZERO and moved.length() <= 0.0005
	if _carried and free_at(_pos + belt * push * dt):
		# 立ち止まっていれば、そのまま運ばれる
		_pos += belt * push * dt
		if _trail[_trail.size() - 1].distance_to(_pos) > 0.08:
			_trail.append(_pos)
	elif moved.length() > 0.0005:
		_facing = moved.normalized()
		if _trail.is_empty() or _trail[_trail.size() - 1].distance_to(_pos) > 0.08:
			_trail.append(_pos)
	while _trail.size() > 60:
		_trail.remove_at(0)
	_place_party(dt, speed)


func _follow(step: float) -> void:
	while step > 0.0 and not _path.is_empty():
		var to := _path[0] - _pos
		if to.length() <= step:
			_pos = _path[0]
			step -= to.length()
			_path.remove_at(0)
		else:
			_pos += to.normalized() * step
			step = 0.0


## 足あとの、先頭から back だけ後ろの場所
func _behind(back: float) -> Vector2:
	var at := _pos
	for i in range(_trail.size() - 1, -1, -1):
		var d := at.distance_to(_trail[i])
		if d >= back:
			return at.lerp(_trail[i], back / maxf(d, 0.001))
		back -= d
		at = _trail[i]
	return at


func _place_party(dt: float, speed: float) -> void:
	for i in _party.size():
		var fig = _party[i]
		var p := _pos if i == 0 else _behind(i * 0.85)
		var was := Vector2(fig.position.x, fig.position.z)
		fig.position = _up(p)
		var face := p - was if dt > 0.0 else _facing
		if i == 0:
			face = _facing
		elif _carried and _belt(p) != Vector2.ZERO:
			face = Vector2.ZERO
		if face.length() > 0.004:
			var a := atan2(face.x, face.y)
			fig.rotation.y = lerp_angle(fig.rotation.y, a, minf(dt * 14.0, 1.0)) if dt > 0.0 else a
		fig.animate(dt, speed if i == 0 else (0.0 if face == Vector2.ZERO else minf(p.distance_to(was) / maxf(dt, 0.001), 7.0)))


# --- 進行 ------------------------------------------------------------------

func _process(dt: float) -> void:
	dt = minf(dt, 0.05)
	if _facing_boss > 0.0:
		_face_boss(dt)
	elif not _busy:
		_calm = maxf(_calm - dt, 0.0)
		if _pressing:
			_press_time += dt
		_walk(dt)
		for g in _groups:
			if g.step(dt, _pos, _calm <= 0.0, self):
				_alert(g)
			if _calm <= 0.0 and g.boss and _pos.distance_to(g.pos) < _layout.boss_near + 1.0 and g.reach(_pos) < _layout.boss_near and clear_line(_pos, _pos.lerp(g.nearest(_pos), 0.8)):
				_facing_boss = 0.6
				_alert(g)
				break
			if _calm <= 0.0 and g.touches(_pos):
				_encounter(g)
				break
		if _facing_boss <= 0.0:
			_check_gate(dt)
			_doors()
	_step_view(dt)


## ボスの前まで来た。足を止めて向き合い、ひと呼吸おいて戦闘へ
func _face_boss(dt: float) -> void:
	var g = _groups.back()
	_pressing = false
	_goal = null
	_path.clear()
	_facing = (g.pos - _pos).normalized()
	_place_party(dt, 0.0)
	g.step(dt, _pos, false, self)
	_facing_boss -= dt
	if _facing_boss <= 0.0:
		_encounter(g)


## 別の床へつながる扉。近づくと暗くなって、上（下）に出る
func _doors() -> void:
	var d: Dictionary = _layout.door
	if d.is_empty() or _busy:
		return
	if _layout.zone(_pos) == 0:
		if _gate_open and _pos.distance_to(d["in"]) < 0.7:
			_cross(d["up"], -(d["in"] - _layout.tower["at"]).normalized())
	elif _pos.distance_to(d["out"]) < 0.5:
		_cross(d["down"], (d["in"] - _layout.tower["at"]).normalized())


func _cross(to: Vector2, face: Vector2) -> void:
	_busy = true
	_pressing = false
	_goal = null
	_path.clear()
	var t := create_tween()
	t.tween_method(func(v): _set_screen("fade", v), 1.0, 0.0, 0.28)
	t.tween_callback(func():
		_pos = to
		_facing = face
		_trail.clear()
		for k in 20:
			_trail.append(to - face * 1.2 * (1.0 - k / 19.0))
		_place_party(0.0, 0.0)
		_wide = _wide_goal()
		_focus = _focus_goal()
		_hand = _up(_pos, 1.05)
		_calm = 0.5
		_run.walk_pos = to
		_busy = false)
	t.tween_method(func(v): _set_screen("fade", v), 0.0, 1.0, 0.4)


func _check_gate(dt: float) -> void:
	_gate_said = maxf(_gate_said - dt, 0.0)
	var d := _pos.distance_to(_layout.gate + _layout.gate_out() * 1.6 if _layout.door.is_empty() else _layout.door["in"])
	if not _gate_open and d < 1.1 and _gate_said <= 0.0:
		_gate_said = 6.0
		_say("見張りがあと%d組いる" % _run.guards_left())


## 見つかった。頭の上に「！」
func _alert(g) -> void:
	Sfx.play("chime", 1.5, -8.0)
	# 積み荷などでなく、動ける者の上に出す
	var node: Node3D = g.members[0]["node"]
	for m in g.members:
		if not m["node"].still:
			node = m["node"]
			break
	var geo := Geo.new()
	var c := Color(1.0, 0.72, 0.18, 0.8)
	geo.lathe(Transform3D.IDENTITY, [Vector2(0.045, 0.2), Vector2(0.085, 0.58), Vector2(0, 0.6)], 6, c)
	geo.ball(Geo.at(0, 0.07, 0), Vector3(0.075, 0.075, 0.075), 6, c)
	var mark := MeshInstance3D.new()
	mark.mesh = geo.mesh()
	mark.material_override = _mats["body"]
	mark.position = Vector3(0, node.tall / node.scale.y + 0.2, 0)
	mark.scale = Vector3.ONE * 0.1
	node.add_child(mark)
	var t := create_tween()
	t.tween_property(mark, "scale", Vector3.ONE * 1.1 / node.scale.y, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_interval(0.7)
	t.tween_property(mark, "scale", Vector3.ONE * 0.01, 0.12)
	t.tween_callback(mark.queue_free)


## 触れた。寄って白く光り、暗くなって戦闘へ
func _encounter(g) -> void:
	_busy = true
	_pressing = false
	_goal = null
	_path.clear()
	_run.walk_pos = _safe_pos()
	_run.met_pos = _pos
	_run.met_dir = _facing
	Sfx.play("heavy", 0.9)
	var t := create_tween()
	t.tween_method(func(v): _set_screen("flash", v), 0.0, 0.55, 0.06)
	t.tween_method(func(v): _set_screen("flash", v), 0.55, 0.0, 0.16)
	t.parallel().tween_property(self, "_zoom", 0.62, 0.42).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	t.parallel().tween_method(func(v): _set_screen("fade", v), 1.0, 0.0, 0.2).set_delay(0.22)
	t.tween_callback(func(): met.emit(g.index))


## 戻ってきたときに立つ場所。残っている群れの居場所に近すぎれば、来た道を少し戻る
func _safe_pos() -> Vector2:
	var back := 0.0
	while back < 5.0:
		var p := _behind(back)
		var ok := free_at(p)
		for g in _groups:
			ok = ok and p.distance_to(g.home) > (_layout.boss_near + 1.2 if g.boss else 2.4 + g.roam * 0.5)
		if ok:
			return p
		back += 0.4
	return _pos


## 勝って戻ってきた: 倒した群れが煙になって消え、門の灯りが1つともる。4つめなら門が開く
func _show_beaten() -> void:
	var enc = GameData.data.find_encounter(_run.picks[just_won])
	var at: Vector2 = _pos + _facing * 1.4
	if not free_at(at):
		at = _near_free(at)
	for k in enc.enemies.size():
		var fig := Figure.new()
		_view.add_child(fig)
		fig.setup(enc.enemies[k], GameData.data.enemies[enc.enemies[k]].color, _mats["body"])
		var o := Vector2.from_angle(k * 2.1) * (0.6 if k else 0.0)
		fig.position = _up(at + o)
		fig.rotation = Vector3(-PI / 2 * (0.0 if fig.beast else 0.9), k * 1.9, PI * 0.5 if fig.beast else 0.0)
		fig.position.y += 0.15
		var t := create_tween()
		t.tween_interval(0.5 + k * 0.08)
		t.tween_property(fig, "scale", Vector3.ONE * 0.01, 0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		t.tween_callback(fig.queue_free)
	var n: int = _run.beaten.size()
	var all: bool = _run.guards_left() <= 0
	var tw := create_tween()
	tw.tween_interval(0.9)
	tw.tween_callback(func():
		_light_lamp(n - 1, true)
		if all:
			_say("奥の門が開いた")
			Sfx.play("thud", 0.7))
	if all:
		tw.tween_property(_gate.get_node("Bars"), "position:y", 2.25, 0.9).set_trans(Tween.TRANS_QUAD)
		tw.tween_callback(func(): _set_gate(true))


# --- 絵 --------------------------------------------------------------------

func _wide_goal() -> float:
	var v = _layout.view(_pos)
	return v.x if v != null else 1.0


func _focus_goal() -> Vector3:
	var v = _layout.view(_pos)
	if v != null:
		return _up(_pos, 0.0) + _u * ((0.5 - v.y) * _view_h * _wide)
	# 進む先（上）が少し広く見えるように、仲間をまんなかより下に置く
	var up := Vector3(_f.x, 0, _f.z).normalized()
	var g := _up(_pos, 0.6) + up * 1.6
	if _layout.corner == null:
		return g
	# 入口では、画面の下に何もない所を広く見せない
	var low: float = _layout.corner.dot(_u) + _view_h * 0.5 - 2.6
	return g + _u * maxf(low - g.dot(_u), 0.0)


func _step_view(dt: float) -> void:
	_wide = lerpf(_wide, _wide_goal(), 1.0 - exp(-dt * 3.0))
	_focus = _focus.lerp(_focus_goal(), 1.0 - exp(-dt * 7.0))
	_step_tower()
	_step_lurker(dt)
	_step_stir(dt)
	var h := _shown()
	_cam.size = h
	# 粒の大きさの単位で動かし、残りは画面に出すときにずらす（歩いても粒がちらつかない）
	var px := h / _view.size.y
	var a := _focus.dot(_r) + sin(_clock * 47.0) * _shake * 0.05
	var b := _focus.dot(_u) + sin(_clock * 39.0) * _shake * 0.05
	var sa := roundf(a / px) * px
	var sb := roundf(b / px) * px
	_cam.position = _r * sa + _u * sb + _f * (_focus.dot(_f) - 60.0)
	_set_screen("shift", Vector2((a - sa) / px / _view.size.x, -(b - sb) / px / _view.size.y))
	var hand := _lantern.global_position if _lantern.is_inside_tree() else _up(_pos, 1.0)
	hand.y = _up(_pos, 1.05).y
	_hand = _hand.lerp(hand, 1.0 - exp(-dt * 16.0)) if dt > 0.0 else hand
	for k in ["solid", "floor", "water", "body", "tower", "motes"]:
		if _mats.has(k):
			_mats[k].set_shader_parameter("hand", _hand)
	if _beam != null:
		_beam_a = wrapf(_beam_a + dt * TAU / 17.0, 0.0, TAU)
		_beam.rotation.y = -_beam_a
		var from: Vector3 = _layout.look["beam"]
		for k in ["solid", "floor", "water", "body"]:
			_mats[k].set_shader_parameter("beam_from", Vector4(from.x, from.y, from.z, 1.15))
			_mats[k].set_shader_parameter("beam_dir", Vector2(cos(_beam_a), sin(_beam_a)))
			_mats[k].set_shader_parameter("beam_land", _layout.look["land"])
	_lamp_t -= dt
	if _lamp_t <= 0.0:
		_lamp_t = 0.2
		_lamps()
	var list: Array[Vector4] = []
	for fig in _party:
		list.append(Vector4(fig.position.x, fig.position.z, fig.radius, fig.tall))
	for g in _groups:
		for m in g.members:
			if list.size() < BODIES and m["p"].distance_to(_pos) < 13.0:
				list.append(Vector4(m["p"].x, m["p"].y, m["node"].radius, m["node"].tall))
	var count := list.size()
	while list.size() < BODIES:
		list.append(Vector4.ZERO)
	_mats["floor"].set_shader_parameter("bodies", list)
	_mats["floor"].set_shader_parameter("body_count", count)
	if _ring_t < 1.0:
		_ring_t = minf(_ring_t + dt * 2.6, 1.0)
		_ring.visible = _ring_t < 1.0
		_ring.scale = Vector3.ONE * lerpf(0.42, 0.12, _ring_t)


## 遠い塔の見せ方。画面は遠近のない斜め見下ろしなので、そのままでは塔が画面の外になる。
## 離れているあいだは小さくして仲間の向こうの空に置き、近づくほど大きく、本当の場所へ近づける
func _step_tower() -> void:
	if _tower == null:
		return
	var t: Dictionary = _layout.tower
	var at: Vector2 = t["at"]
	var up := _layout.zone(_pos) == 1
	_away = 0.0 if up else smoothstep(t["near"], t["mid"], _pos.distance_to(at))
	var k := smoothstep(t["mid"], t["far"], _pos.distance_to(at))
	# 遠いあいだは、画面の上に屋根まで入る大きさにする
	var v = _layout.view(_pos)
	var room: float = (1.0 - v.y) * _view_h * _wide - lerpf(t["up"][0], t["up"][1], k) - 0.8
	var s := lerpf(1.0, clampf(room / (t["tall"] * cos(WalkReady.ELEV)), 0.3, lerpf(t["scale"][0], t["scale"][1], k)), _away)
	# 画面でのずれを、床の上のずれに直す
	var far: Vector2 = _pos + Vector2(_r.x, _r.z) * lerpf(t["side"][0], t["side"][1], k) + Vector2(_f.x, _f.z).normalized() * (lerpf(t["up"][0], t["up"][1], k) / sin(WalkReady.ELEV))
	var p := at.lerp(far, _away)
	_tower.transform = Transform3D(Basis.from_scale(Vector3.ONE * s), Vector3(p.x - at.x * s, 0, p.y - at.y * s))
	_mats["tower"].set_shader_parameter("away", _away)
	var near := _away <= 0.0
	if _mats.has("far_glow"):
		_mats["far_glow"].set_shader_parameter("sink", smoothstep(0.0, 0.05, _away))
	# 塔の上へ登れる所だけ: 塔が遠いあいだは、上の床と扉を見せない
	if _layout.door.is_empty():
		return
	_tower.get_parent().get_node("TowerFloor").visible = near
	_gate.visible = near
	for g in _foot_glows:
		g.visible = near
	for g in _groups:
		for m in g.members:
			m["node"].visible = near or _layout.zone(g.home) == _layout.zone(_pos)


## 水と床に映す灯り。いま見えている所に近いものだけ
func _lamps() -> void:
	var near: Array = _layout.lamps.filter(func(l): return not l.has("hidden"))
	var c := Vector2(_focus.x, _focus.z)
	near.sort_custom(func(a, b): return c.distance_squared_to(Vector2(a["x"], a["z"])) < c.distance_squared_to(Vector2(b["x"], b["z"])))
	var p: Array[Vector4] = []
	var q: Array[Vector4] = []
	for i in LAMPS - 1:
		var l: Dictionary = near[i]
		p.append(Vector4(l["x"], l["y"], l["z"], 0))
		q.append(Vector4(l["col"].r, l["col"].g, l["col"].b, 0) * 0.85)
	p.append(Vector4(_hand.x, _hand.y, _hand.z, 0))
	q.append(Vector4(1.0, 0.6, 0.27, 0) * 0.5)
	for k in ["floor", "water"]:
		if _mats.has(k):
			_mats[k].set_shader_parameter("lamp_pos", p)
			_mats[k].set_shader_parameter("lamp_col", q)
