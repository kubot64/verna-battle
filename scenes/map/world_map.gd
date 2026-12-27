extends Control
## 島の地図。町を押すと下に説明が出て、行ける町なら「入る」ボタンが出る。
## いま入れるのは港町ヴェルナだけで、入ると3つのダンジョンから行き先を選ぶ画面になる。
## 町と道は data/world.json。ヴェルナ以外はまだ入れない。
## 島は画面より大きく（world.json の size）、指でなぞる（マウスならドラッグ）と動かせる。
## 拡大縮小: 2本指でつまむ・広げる、ホイール、地図の左下の＋/−。縮小は島全体が収まるまで、拡大は ZOOM_MAX まで。
## パーティの駒: 町を押すと、駒がそこまで道（ネリス島へは船）を通って歩いていく（長くても WALK_MAX 秒。地図を押すとすぐ着く）。
## 駒のいる場所はセーブする（RunState.map_place）。町に入れるのは、駒がその町にいるときだけ。
## 島は、歩くダンジョンと同じ角度・同じ灯りで作った夜の模型。前もって描いた絵（assets/map、tools/bake_island.gd）に、
## 海の動きや灯りの揺らぎを island.gdshader で重ね、ダンジョンと同じ粗い粒（screen.gdshader）で画面いっぱいに出す。
## 立体を遊ぶときに描くのは駒の3人だけ（ダンジョンと同じ figure.gd）。
## 町の説明には、その町の出身の仲間の顔と一言（world.json の native / native_line。2人いる町は natives。まだ来ていない仲間は出さない）、ダンジョンのある町ではその踏破も出す。

signal enter_town(place_id: String)
signal show_status
## お試し戦を始める（kind は trial.gd の "boss" か "storm"）
signal start_trial(kind: String)

const SEA := Color(0.012, 0.035, 0.055)
const OPEN_COLOR := Color(0.4, 0.95, 1.0)
## 右上の小さな全体図の幅
const MINI_W := 78.0
## 拡大の上限（1.0 が地図の元の大きさ）
const ZOOM_MAX := 1.8
const ZOOM_STEP := 1.25
## 文字の色と、画面に重ねる板の色
const CREAM := Color(1.0, 0.93, 0.80)
const PALE := Color(0.74, 0.81, 0.87)
const PLATE := Color(0.022, 0.036, 0.056, 0.84)
const LAMP := Color(0.95, 0.66, 0.32)
## 名前の札を町のどれだけ上に出すか（地図の px。建物の高さに合わせる）
const LABEL_UP := {"port": 40.0, "mine": 46.0, "factory": 60.0, "castle": 72.0, "market": 40.0, "ruins": 38.0, "isle": 34.0}
## 町の輪の大きさ（地図の px）
const RING := {"port": 66.0, "mine": 56.0, "factory": 66.0, "castle": 72.0, "market": 60.0, "ruins": 46.0, "isle": 44.0}
## 動き（波・灯り・煙）を描き直す間隔（秒）
const ANIM_STEP := 1.0 / 24.0
## 駒を描く小さな場所の大きさ（画面の px）
const PARTY_SIZE := Vector2(150, 110)
## 駒の歩く速さ（地図の px / 秒）と、移動にかける時間の下限・上限（秒）
const WALK_SPEED := 450.0
const WALK_MIN := 0.6
const WALK_MAX := 2.0
const Shape = preload("res://scenes/map/island_shape.gd")
const Figure = preload("res://scenes/walk/figure.gd")
const Geo = preload("res://scenes/walk/geo.gd")
const Portrait = preload("res://scenes/common/portrait.gd")

## 島の絵（一度読みこんだら持ちつづける）
static var _art: Texture2D
static var _mark: Texture2D
## 駒を一度でも描いたか。初めてのときだけ、島が出てから駒を用意する（シェーダーの組み立てで、島が出るのを待たせない）
static var _party_drawn := false

var _world: Dictionary = {}
## 地図の大きさ（画面より大きい）と、いま見ている左上の位置
var _world_size := Vector2(1000, 1300)
var _offset := Vector2.ZERO
## 拡大の倍率。_min_zoom（島全体が収まる）〜 ZOOM_MAX
var _zoom := 1.0
## 画面に触れている指（index -> 位置）。2本のときはつまみ・広げで拡大縮小する
var _touches: Dictionary = {}
var _pinch_dist := 0.0
var _pinched := false
var _dragging := false
var _drag_moved := 0.0
var _selected := ""
var _map: Control
## 見出しと説明欄のあいだの、地図がよく見える所
var _gap: Control
## 粗い粒で島を描く場所と、それを画面に出すもの
var _view: SubViewport
var _island: ColorRect
var _fx: Control
var _screen: TextureRect
## 駒の3人
var _party_view: SubViewport
var _party_cam: Camera3D
var _party_pic: TextureRect
var _party_mat: ShaderMaterial
var _party: Array = []
var _boat: Node3D
var _info: RichTextLabel
var _title: RichTextLabel
var _quote: Label
var _portrait: Control
var _portrait2: Control
## 駒のいる場所と、歩いている途中の道筋（地図の px）。道筋の各点が海の上か（船で渡る）と、始まりからの長さ
var _piece_place := "verna"
var _walk_to := ""
var _walk_pts := PackedVector2Array()
var _walk_sea: Array[bool] = []
var _walk_len := PackedFloat32Array()
var _walk_t := 0.0
var _walk_dur := 0.0
var _enter_button: Button
var _time := 0.0
var _anim_wait := 0.0
var _news: Dictionary = {}
## 指で動かし始めたか（それまでは、いる町をまんなかに置く）
var _placed := false


func _ready() -> void:
	_world = _load_world()
	var ws = _world.get("size", [1000, 1300])
	_world_size = Vector2(float(ws[0]), float(ws[1]))
	_build_view()
	# 地図の上に重ねる名前の札や全体図。画面いっぱいで、指もここで受ける
	_map = Control.new()
	_map.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_map.mouse_default_cursor_shape = Control.CURSOR_DRAG
	_map.clip_contents = true
	_map.draw.connect(_draw_map)
	_map.gui_input.connect(_on_map_input)
	add_child(_map)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 12)
	margin.add_theme_constant_override("margin_top", 44)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(margin)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 10)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(root)

	var title := Label.new()
	title.text = "%sの地図" % str(_world.get("name", "島"))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 24)
	title.add_theme_color_override("font_color", CREAM)
	title.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	title.add_theme_constant_override("shadow_offset_y", 2)
	root.add_child(title)

	_gap = Control.new()
	_gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_gap)
	_gap.resized.connect(_fit)
	_gap.item_rect_changed.connect(_fit)
	_map.resized.connect(_fit)
	# ＋/−（地図の上に重ねる）
	var zoom_box := VBoxContainer.new()
	zoom_box.add_theme_constant_override("separation", 6)
	# 左下に置く（右下には離れ小島がある）
	zoom_box.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	zoom_box.offset_top = -98
	zoom_box.offset_right = 46
	zoom_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_gap.add_child(zoom_box)
	for spec in [["＋", ZOOM_STEP], ["−", 1.0 / ZOOM_STEP]]:
		var zb := Button.new()
		zb.text = spec[0]
		zb.custom_minimum_size = Vector2(46, 46)
		zb.add_theme_font_size_override("font_size", 24)
		_dress(zb)
		var factor: float = spec[1]
		zb.pressed.connect(func(): _zoom_at(_zoom * factor, _open_area().get_center()))
		zoom_box.add_child(zb)

	# 選んだ町の説明と「入る」ボタン
	var panel := PanelContainer.new()
	var style := _plate(PLATE, 10)
	style.bg_color.a = 0.90
	style.set_content_margin_all(10)
	panel.add_theme_stylebox_override("panel", style)
	panel.custom_minimum_size = Vector2(0, 214)
	root.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	panel.add_child(box)
	# 上の段: 出身の仲間の顔と、町の名前・仲間の一言
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 10)
	box.add_child(head)
	_portrait = Portrait.new()
	_portrait.custom_minimum_size = Vector2(46, 46)
	head.add_child(_portrait)
	_portrait2 = Portrait.new()
	_portrait2.custom_minimum_size = Vector2(46, 46)
	head.add_child(_portrait2)
	var names := VBoxContainer.new()
	names.add_theme_constant_override("separation", 0)
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	names.alignment = BoxContainer.ALIGNMENT_CENTER
	head.add_child(names)
	_title = RichTextLabel.new()
	_title.bbcode_enabled = true
	_title.fit_content = true
	_title.scroll_active = false
	_title.add_theme_font_size_override("bold_font_size", 17)
	names.add_child(_title)
	_quote = Label.new()
	_quote.add_theme_font_size_override("font_size", 13)
	_quote.add_theme_color_override("font_color", CREAM.darkened(0.08))
	_quote.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	names.add_child(_quote)
	_info = RichTextLabel.new()
	_info.bbcode_enabled = true
	_info.fit_content = true
	_info.scroll_active = false
	_info.add_theme_font_size_override("normal_font_size", 13)
	# 残りの高さは説明が受け持ち、ボタンはいつも欄のいちばん下（町を変えても動かない）
	_info.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(_info)
	_enter_button = Button.new()
	_enter_button.custom_minimum_size = Vector2(0, 52)
	_enter_button.clip_text = true
	_enter_button.add_theme_font_size_override("font_size", 18)
	_dress(_enter_button, true)
	_enter_button.pressed.connect(func():
		Sfx.play("heal_cast")
		enter_town.emit(_selected))
	box.add_child(_enter_button)

	var toggles := preload("res://scenes/common/sound_toggles.gd").new()
	toggles.position = Vector2(4, 0)
	add_child(toggles)
	var status := Button.new()
	status.text = "ステータス"
	status.add_theme_font_size_override("font_size", 14)
	_dress(status)
	status.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	status.offset_left = -104
	status.offset_right = -6
	status.offset_top = 4
	status.offset_bottom = 40
	status.pressed.connect(func(): show_status.emit())
	add_child(status)

	# ステータスの左: お試し戦（進み具合に関係なく、いつでも始められる）
	var trial := Button.new()
	trial.text = "お試し戦"
	trial.add_theme_font_size_override("font_size", 14)
	_dress(trial)
	trial.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	trial.offset_left = -196
	trial.offset_right = -110
	trial.offset_top = 4
	trial.offset_bottom = 40
	trial.pressed.connect(_open_trials)
	add_child(trial)

	_build_routes()
	# 駒は前にいた場所から（なければ始まりの町）
	_piece_place = RunState.map_place if not _place(RunState.map_place).is_empty() else str(_world.get("start", "verna"))
	# 初めは入れる町（ヴェルナ）を選び、そこを画面のまんなかに
	_select(_piece_place)
	if not _party_drawn:
		await RenderingServer.frame_post_draw
		_party_drawn = true
	_build_party()


## 画面に重ねる板（説明欄やボタン）の形
static func _plate(color: Color, radius := 6, edge := Color(0.55, 0.68, 0.80, 0.22)) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(radius)
	style.set_border_width_all(1)
	style.border_color = edge
	return style


## 地図の上のボタンの見た目。main は「入る」だけ（ランタンの色）
func _dress(button: Button, main := false) -> void:
	var look := {"normal": PLATE, "hover": PLATE.lightened(0.06), "pressed": PLATE.lightened(0.14), "disabled": Color(PLATE, 0.5)}
	var edge := Color(0.55, 0.68, 0.80, 0.22)
	if main:
		look = {"normal": Color(0.42, 0.235, 0.085), "hover": Color(0.47, 0.27, 0.10), "pressed": Color(0.34, 0.185, 0.065), "disabled": Color(0.07, 0.09, 0.12)}
		edge = Color(LAMP, 0.65)
	for key in look:
		button.add_theme_stylebox_override(key, _plate(look[key], 6, edge if key != "disabled" else Color(0.55, 0.68, 0.80, 0.12)))
	button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	button.add_theme_color_override("font_color", CREAM if main else Color(0.90, 0.93, 0.95))
	button.add_theme_color_override("font_disabled_color", Color(PALE, 0.65))


## 島を粗い粒で描く場所。ダンジョンと同じく、画面の点（400幅のときの1点）を1粒にする
func _build_view() -> void:
	if _art == null:
		_art = load("res://assets/map/island.res")
		_mark = load("res://assets/map/island_mark.res")
	_view = SubViewport.new()
	_view.disable_3d = true
	_view.gui_disable_input = true
	_view.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(_view)
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://scenes/map/island.gdshader")
	mat.set_shader_parameter("art", _art)
	mat.set_shader_parameter("mark", _mark)
	mat.set_shader_parameter("grain", load("res://assets/walk/grain.res"))
	mat.set_shader_parameter("world_size", _world_size)
	mat.set_shader_parameter("squash", sin(Shape.ELEV))
	mat.set_shader_parameter("beam", Vector2(Shape.LIGHTHOUSE[0], Shape.LIGHTHOUSE[1]) * _world_size)
	mat.set_shader_parameter("beam_up", Shape.LIGHTHOUSE_LAMP * cos(Shape.ELEV) * Shape.UNIT)
	mat.set_shader_parameter("beam_sea", Vector2.from_angle(deg_to_rad(Shape.LIGHTHOUSE_SEA[0])))
	mat.set_shader_parameter("beam_wide", cos(deg_to_rad(Shape.LIGHTHOUSE_SEA[1])))
	_island = ColorRect.new()
	_island.color = SEA
	_island.material = mat
	_view.add_child(_island)
	_fx = Control.new()
	_fx.draw.connect(_draw_fx)
	_view.add_child(_fx)
	_party_pic = TextureRect.new()
	_party_pic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_party_pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_party_pic.visible = false
	_view.add_child(_party_pic)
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


## 地図の見える所（見出しの下から説明欄の上まで、横は画面いっぱい）
func _open_area() -> Rect2:
	if _gap == null or _gap.size.y <= 0.0:
		return Rect2(Vector2.ZERO, _map.size)
	return Rect2(Vector2(0, _gap.global_position.y - _map.global_position.y), Vector2(_map.size.x, _gap.size.y))


func _fit() -> void:
	if _map.size.x < 2.0 or _map.size.y < 2.0:
		return
	var k := minf(1.0, 900.0 / maxf(_map.size.x, _map.size.y))
	_view.size = Vector2i((_map.size * k).ceil())
	_island.size = _view.size
	# 画面の割りつけが決まるまでは、いる町をまんなかに
	if not _placed:
		_center_on(_piece_place)
		return
	_clamp_offset()
	_redraw()


## 島と、重ねた札を描き直す
func _redraw() -> void:
	if _map.size.x < 2.0:
		return
	var mat: ShaderMaterial = _island.material
	mat.set_shader_parameter("screen_size", _map.size)
	mat.set_shader_parameter("offset", _offset)
	mat.set_shader_parameter("zoom", _zoom)
	mat.set_shader_parameter("clock", _time)
	# 水色に光るのは「行くと何かある町」だけ（未踏破のダンジョンか、酒場に新しい仲間）。選んでいる町は細い輪
	var rings := PackedVector4Array()
	for p in _world.get("places", []):
		var c := _pos_px(p["id"])
		var wide: float = RING.get(p.get("icon", ""), 56.0)
		if _has_news(p) and rings.size() < 3:
			rings.append(Vector4(c.x, c.y, wide, 1.0))
	if not _selected.is_empty():
		var c := _pos_px(_selected)
		rings.append(Vector4(c.x, c.y, float(RING.get(_place(_selected).get("icon", ""), 56.0)) + 8.0, 2.0))
	while rings.size() < 4:
		rings.append(Vector4.ZERO)
	mat.set_shader_parameter("rings", rings)
	_place_party()
	_view.render_target_update_mode = SubViewport.UPDATE_ONCE
	_fx.queue_redraw()
	_map.queue_redraw()


## お試し戦を選ぶ小さな窓。まわりを押しても閉じる
func _open_trials() -> void:
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.6)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.gui_input.connect(func(ev):
		if ev is InputEventMouseButton and ev.pressed:
			shade.queue_free())
	add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shade.add_child(center)
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.13, 0.13, 0.16)
	style.set_corner_radius_all(10)
	style.set_content_margin_all(16)
	panel.add_theme_stylebox_override("panel", style)
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(260, 0)
	box.add_theme_constant_override("separation", 10)
	panel.add_child(box)
	var head := Label.new()
	head.text = "お試し戦"
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	head.add_theme_font_size_override("font_size", 18)
	box.add_child(head)
	box.add_child(_trial_button("黒帆の頭目", "いつも同じ強さの3人", "boss", true))
	box.add_child(_trial_button("火の嵐", "火の術と風の術", "storm", false))
	var close := Button.new()
	close.text = "閉じる"
	close.flat = true
	close.custom_minimum_size = Vector2(0, 44)
	close.add_theme_font_size_override("font_size", 14)
	close.pressed.connect(func(): shade.queue_free())
	box.add_child(close)


## 上に名前、下に小さく中身を書いたボタン。main なら縁取りする
func _trial_button(title: String, sub: String, kind: String, main: bool) -> Button:
	var button := Button.new()
	button.custom_minimum_size = Vector2(0, 64)
	button.pressed.connect(func(): start_trial.emit(kind))
	if main:
		var style := StyleBoxFlat.new()
		style.bg_color = Color(0.2, 0.26, 0.3)
		style.set_corner_radius_all(4)
		style.set_border_width_all(2)
		style.border_color = OPEN_COLOR
		button.add_theme_stylebox_override("normal", style)
	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 0)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(box)
	for spec in [[title, 18, 1.0], [sub, 12, 0.7]]:
		var l := Label.new()
		l.text = spec[0]
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.add_theme_font_size_override("font_size", spec[1])
		l.modulate.a = spec[2]
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(l)
	return button


func _load_world() -> Dictionary:
	var text := FileAccess.get_file_as_string("res://data/world.json")
	var parsed = JSON.parse_string(text)
	return parsed if parsed is Dictionary else {"places": [], "roads": []}


func _place(id: String) -> Dictionary:
	for p in _world.get("places", []):
		if p["id"] == id:
			return p
	return {}


## 地図の大きさに対する割合 → 画面の位置（いまの見ている位置を引く）
func _to_map(v) -> Vector2:
	return Vector2(float(v[0]) * _world_size.x, float(v[1]) * _world_size.y) * _zoom - _offset


## 島全体が収まる倍率
func _min_zoom() -> float:
	if _map == null or _map.size.x <= 0.0:
		return 0.3
	var area := _open_area().size
	return minf(minf(area.x / _world_size.x, area.y / _world_size.y), 1.0)


## 見ている位置を、島の外に出すぎないようにする。島が見える所より小さい向きは、まんなかに置く
func _clamp_offset() -> void:
	_zoom = clampf(_zoom, _min_zoom(), ZOOM_MAX)
	var shown := _world_size * _zoom
	var area := _open_area()
	for axis in 2:
		if shown[axis] <= area.size[axis]:
			_offset[axis] = (shown[axis] - area.size[axis]) / 2.0 - area.position[axis]
		else:
			_offset[axis] = clampf(_offset[axis], -area.position[axis], shown[axis] - area.end[axis])


## 画面の点 at を動かさずに、倍率を z にする
func _zoom_at(z: float, at: Vector2) -> void:
	_placed = true
	var world_pt := (at + _offset) / _zoom
	_zoom = clampf(z, _min_zoom(), ZOOM_MAX)
	_offset = world_pt * _zoom - at
	_clamp_offset()
	_redraw()


## その町が画面のまんなかに来るように動かす
func _center_on(id: String) -> void:
	var p := _place(id)
	if p.is_empty():
		return
	_offset = Vector2(float(p["pos"][0]) * _world_size.x, float(p["pos"][1]) * _world_size.y) * _zoom - _open_area().get_center()
	_clamp_offset()
	_redraw()


func _process(delta: float) -> void:
	# 波のきらめき・雲の影・工場の煙をゆっくり動かす（見えているときだけ）
	if not is_visible_in_tree() or _map == null:
		return
	_time += delta
	if not _walk_to.is_empty():
		_walk_t += delta
		for fig in _party:
			fig.animate(delta, 4.6 if not _boat.visible else 0.0)
		if _walk_t >= _walk_dur:
			_arrive()
		_redraw()
		return
	_anim_wait -= delta
	if _anim_wait <= 0.0:
		_anim_wait = ANIM_STEP
		for fig in _party:
			fig.animate(ANIM_STEP, 0.0)
		_redraw()


## 地図の上の点（px）→ 画面の位置
func _w2s(v: Vector2) -> Vector2:
	return v * _zoom - _offset


## 名前の札と全体図
func _draw_map() -> void:
	var area := _open_area()
	# 上のボタンと見出しの下を、少し暗くする
	var top := area.position.y + 26.0
	var dark := Color(0.01, 0.02, 0.03, 0.82)
	_map.draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(_map.size.x, 0), Vector2(_map.size.x, top), Vector2(0, top)]), PackedColorArray([dark, dark, Color(dark, 0.0), Color(dark, 0.0)]))
	var font := get_theme_default_font()
	for p in _world.get("places", []):
		var at := _w2s(_pos_px(p["id"]))
		# 画面の外の町の札は出さない（縁に寄せると、ほかの札と重なる）
		if not area.grow(-4.0).has_point(at):
			continue
		var open: bool = p.get("open", false)
		var label: String = p["name"]
		var fs := 15 if open else 13
		var w := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var up := float(LABEL_UP.get(p.get("icon", ""), 40.0)) * _zoom + 6.0
		var box := _keep_label_clear(Rect2(at + Vector2(-w / 2.0 - 8.0, -up - fs - 9.0), Vector2(w + 16.0, fs + 9.0)), area)
		# 行ける町は灯りの色の縁、まだ入れない町は縁なしで少し沈んだ文字
		_map.draw_style_box(_plate(PLATE, 5, Color(LAMP, 0.9) if open else Color(0.55, 0.68, 0.80, 0.16)), box)
		_map.draw_string(font, box.position + Vector2(8.0, fs + 2.5), label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, CREAM if open else PALE)
	_draw_minimap()


## 名前の札が、画面のふち・＋−のボタン・右上の小さな全体図に重ならない位置に動かす
func _keep_label_clear(box: Rect2, area: Rect2) -> Rect2:
	var edge := 8.0
	box.position.x = clampf(box.position.x, edge, area.end.x - box.size.x - edge)
	box.position.y = clampf(box.position.y, area.position.y, area.end.y - box.size.y)
	var avoid: Array[Rect2] = [Rect2(Vector2(0, area.end.y - 104.0), Vector2(64, 104))]
	if not _all_visible():
		avoid.append(_mini_rect().grow(6.0))
	for r in avoid:
		if box.intersects(r):
			# 横に逃がせるほうへずらす。逃がせなければ下へ
			var right := r.end.x + 2.0
			var left := r.position.x - box.size.x - 2.0
			if right + box.size.x <= area.end.x - edge:
				box.position.x = right
			elif left >= edge:
				box.position.x = left
			else:
				box.position.y = r.end.y + 2.0
	return box


## 島の絵の上で動くもの: 工場町の煙と、駒の足もとの影（粗い粒の側に描く）
func _draw_fx() -> void:
	var k := float(_view.size.x) / _map.size.x
	_fx.draw_set_transform(Vector2.ZERO, 0.0, Vector2(k, k))
	var town := _pos_px("factory_town")
	for i in Shape.CHIMNEYS.size():
		var from := town + Vector2(Shape.CHIMNEYS[i][0], Shape.CHIMNEYS[i][1])
		for q in 6:
			var t := fmod(_time * 0.16 + q / 6.0 + i * 0.37, 1.0)
			var at := _w2s(from + Vector2(t * 26.0 + sin(t * 5.0 + i + q) * 3.0, -t * 44.0))
			var glow := maxf(1.0 - t * 5.0, 0.0)
			_fx.draw_circle(at, (2.6 + t * 8.0) * _zoom, Color(0.34 + glow * 0.45, 0.38 + glow * 0.12, 0.43, 0.34 * (1.0 - t) * minf(t * 12.0, 1.0)))
	if _party_pic.visible and _boat != null and not _boat.visible:
		for spot in _party_feet:
			_fx.draw_set_transform(spot * k, 0.0, Vector2(k, k * 0.5))
			_fx.draw_circle(Vector2.ZERO, 6.0 * clampf(_zoom, 0.75, 1.35), Color(0, 0, 0, 0.42))
	_fx.draw_set_transform(Vector2.ZERO)


## 右上の小さな全体図。いま見ている所を枠で示す（押すとそこへ動く）
func _mini_rect() -> Rect2:
	var h := MINI_W * _world_size.y / _world_size.x
	return Rect2(Vector2(_map.size.x - MINI_W - 14.0, _open_area().position.y + 6.0), Vector2(MINI_W, h))


## 島全体が見えているか（このときは全体図を出さない）
func _all_visible() -> bool:
	return _zoom <= _min_zoom() + 0.001


func _draw_minimap() -> void:
	if _all_visible():
		return
	var r := _mini_rect()
	var k := r.size.x / _world_size.x
	_map.draw_style_box(_plate(PLATE, 4), r.grow(4.0))
	_map.draw_texture_rect(_art, r, false, Color(1.7, 1.7, 1.7))
	for p in _world.get("places", []):
		var at: Vector2 = r.position + Vector2(float(p["pos"][0]) * _world_size.x, float(p["pos"][1]) * _world_size.y) * k
		_map.draw_circle(at, 3.4 if p.get("open", false) else 2.4, Color(0, 0, 0, 0.75))
		_map.draw_circle(at, 2.4 if p.get("open", false) else 1.5, LAMP.lightened(0.2) if p.get("open", false) else PALE)
	var area := _open_area()
	var view := Rect2(r.position + (_offset + area.position) / _zoom * k, area.size / _zoom * k).intersection(r)
	_map.draw_rect(view, Color(1, 1, 1, 0.95), false, 1.5)


## 地図をなぞると動かす。動かさずに離したら、いちばん近い町を選ぶ（指で押しやすいよう、少し離れていても拾う）
## 1本指はマウスのまねとしても届くので、動かすのと押すのはマウスの出来事で見る。
## 2本指のつまみ・広げは、指の出来事（ScreenTouch / ScreenDrag）で拡大縮小する。その間は動かすのも押すのも止める
func _on_map_input(event: InputEvent) -> void:
	_placed = true
	if event is InputEventScreenTouch:
		if event.pressed:
			_touches[event.index] = event.position
		else:
			_touches.erase(event.index)
		if _touches.size() >= 2:
			_pinched = true
			_pinch_dist = _two_finger_distance()
		elif _touches.is_empty():
			_pinch_dist = 0.0
		return
	if event is InputEventScreenDrag:
		_touches[event.index] = event.position
		if _touches.size() >= 2 and _pinch_dist > 0.0:
			var d := _two_finger_distance()
			if d > 0.0:
				var keys := _touches.keys()
				var mid: Vector2 = (_touches[keys[0]] + _touches[keys[1]]) / 2.0
				_zoom_at(_zoom * d / _pinch_dist, mid)
				_pinch_dist = d
		return
	if event is InputEventMagnifyGesture:
		_zoom_at(_zoom * event.factor, event.position)
		return
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_WHEEL_DOWN or event.button_index == MOUSE_BUTTON_WHEEL_UP:
			if event.pressed:
				var f := 1.0 / 1.12 if event.button_index == MOUSE_BUTTON_WHEEL_DOWN else 1.12
				_zoom_at(_zoom * f, event.position)
			return
		if event.button_index != MOUSE_BUTTON_LEFT:
			return
		if event.pressed:
			_dragging = true
			_drag_moved = 0.0
			if _touches.size() <= 1:
				_pinched = false
		else:
			_dragging = false
			if _drag_moved < 10.0 and not _pinched:
				_tap(event.position)
	elif event is InputEventMouseMotion and _dragging:
		# 2本指の間は、1本目の指のまねで動かさない（つまみで動いて見えるのを防ぐ）
		if _touches.size() >= 2:
			return
		_drag_moved += event.relative.length()
		_offset -= event.relative
		_clamp_offset()
		_redraw()


func _two_finger_distance() -> float:
	if _touches.size() < 2:
		return 0.0
	var keys := _touches.keys()
	return (_touches[keys[0]] as Vector2).distance_to(_touches[keys[1]])


func _tap(at: Vector2) -> void:
	# 歩いている途中なら、まずすぐ着かせる
	if not _walk_to.is_empty():
		_arrive()
	# 全体図を押したら、そこを画面のまんなかに
	var r := _mini_rect()
	if not _all_visible() and r.grow(4.0).has_point(at):
		var k := _world_size.x / r.size.x
		_offset = (at - r.position) * k * _zoom - _open_area().get_center()
		_clamp_offset()
		_redraw()
		return
	var best := ""
	var best_d := 44.0
	for p in _world.get("places", []):
		var d := at.distance_to(_to_map(p["pos"]))
		if d < best_d:
			best_d = d
			best = p["id"]
	if best != "":
		Sfx.play("swing", 1.4, -8.0)
		_select(best)


func _select(id: String) -> void:
	var p := _place(id)
	if p.is_empty():
		return
	_selected = id
	_title.text = "[b]%s[/b]" % p["name"]
	var natives: Array = p.get("natives", [])
	if p.has("native"):
		natives = [{"id": p["native"], "line": p.get("native_line", "")}]
	var faces: Array[String] = []
	var quotes: Array[String] = []
	for n in natives:
		for m in GameData.data.party:
			if m.id == str(n["id"]) and RunState.has_joined(m):
				faces.append(m.id)
				quotes.append("%s「%s」" % [m.name, str(n["line"])])
	for pair in [[_portrait, 0], [_portrait2, 1]]:
		pair[0].visible = faces.size() > pair[1]
		pair[0].member_id = faces[pair[1]] if faces.size() > pair[1] else ""
	_quote.visible = not quotes.is_empty()
	_quote.text = "\n".join(PackedStringArray(quotes))
	var lines: Array[String] = [str(p.get("desc", ""))]
	# その町のダンジョンの踏破（★ 踏破した ☆ まだ）
	var marks: Array[String] = []
	for g in GameData.data.dungeons:
		if g.town != id:
			continue
		if int(RunState.clears.get(g.id, 0)) > 0:
			marks.append("[color=#f0c860]★%s[/color]" % g.name)
		else:
			marks.append("[color=#9a9a9a]☆%s[/color]" % g.name)
	if not marks.is_empty():
		lines.append(" ".join(PackedStringArray(marks)))
	if p.get("open", false) and RunState.in_dungeon and RunState.dungeon.dungeon != null and RunState.dungeon.dungeon.town == id:
		lines.append("[color=#66f2ff]ダンジョンの途中から続けられる[/color]")
	_info.text = "\n".join(PackedStringArray(lines))
	# 駒がいないなら、そこまで歩いていく
	if id != _piece_place and _walk_to.is_empty():
		_start_walk(id)
	_update_enter()
	_redraw()


## 「入る」ボタン。駒がその町にいて、入れる町のときだけ押せる
func _update_enter() -> void:
	var p := _place(_selected)
	if p.is_empty():
		return
	if not _walk_to.is_empty():
		_enter_button.text = "%sへ移動中" % _place(_walk_to)["name"]
		_enter_button.disabled = true
	elif not p.get("open", false):
		_enter_button.text = "まだ入れない"
		_enter_button.disabled = true
	else:
		_enter_button.text = "%sに入る" % p["name"]
		_enter_button.disabled = false


# --- パーティの駒と道 ---------------------------------------------------------

## 場所ID -> [[となりの場所ID, 道筋（地図の px）, 海か], ...]
var _routes: Dictionary = {}


func _pos_px(id: String) -> Vector2:
	var p := _place(id)
	return Vector2(float(p["pos"][0]), float(p["pos"][1])) * _world_size


## 道と航路をつなぎ目の表にする。道の形は島の絵と同じ曲がり方（逆向きは点を逆に並べる）
func _build_routes() -> void:
	_routes.clear()
	for spec in [["roads", false], ["sea_routes", true]]:
		for r in _world.get(spec[0], []):
			var a := str(r[0])
			var b := str(r[1])
			if _place(a).is_empty() or _place(b).is_empty():
				continue
			var pts: PackedVector2Array = Shape.sea_curve(_pos_px(a), _pos_px(b)) if spec[1] else Shape.road_curve(_pos_px(a), _pos_px(b))
			var back := pts.duplicate()
			back.reverse()
			_routes.get_or_add(a, []).append([b, pts, spec[1]])
			_routes.get_or_add(b, []).append([a, back, spec[1]])


static func _curve_length(pts: PackedVector2Array) -> float:
	var total := 0.0
	for i in range(1, pts.size()):
		total += pts[i - 1].distance_to(pts[i])
	return total


## いちばん短い道順（場所IDの列）。行けなければ空
func _find_path(from: String, to: String) -> Array:
	var dist := {from: 0.0}
	var prev := {}
	var open := [from]
	var done := {}
	while not open.is_empty():
		var best := 0
		for i in open.size():
			if dist[open[i]] < dist[open[best]]:
				best = i
		var cur: String = open[best]
		open.remove_at(best)
		if cur == to:
			break
		done[cur] = true
		for e in _routes.get(cur, []):
			var nb: String = e[0]
			if done.has(nb):
				continue
			var d: float = dist[cur] + _curve_length(e[1])
			if not dist.has(nb) or d < dist[nb]:
				dist[nb] = d
				prev[nb] = [cur, e]
				if not open.has(nb):
					open.append(nb)
	if not prev.has(to):
		return []
	var edges := []
	var at := to
	while at != from:
		edges.push_front(prev[at][1])
		at = prev[at][0]
	return edges


func _start_walk(to: String) -> void:
	var edges := _find_path(_piece_place, to)
	if edges.is_empty():
		return
	_walk_pts = PackedVector2Array()
	_walk_sea.clear()
	for e in edges:
		var pts: PackedVector2Array = e[1]
		for i in pts.size():
			if i == 0 and not _walk_pts.is_empty():
				continue
			_walk_pts.append(pts[i])
			_walk_sea.append(e[2])
	_walk_len = PackedFloat32Array([0.0])
	for i in range(1, _walk_pts.size()):
		_walk_len.append(_walk_len[i - 1] + _walk_pts[i - 1].distance_to(_walk_pts[i]))
	var total := _walk_len[_walk_len.size() - 1]
	_walk_dur = clampf(total / WALK_SPEED, WALK_MIN, WALK_MAX)
	_walk_t = 0.0
	_walk_to = to
	Sfx.play("swing", 0.8, -10.0)


## 着いた。駒の場所をセーブする
func _arrive() -> void:
	if _walk_to.is_empty():
		return
	_piece_place = _walk_to
	_walk_to = ""
	_walk_pts = PackedVector2Array()
	RunState.map_place = _piece_place
	WalkReady.begin(_piece_place)
	RunState.save_game()
	_update_enter()
	_redraw()


## いまの駒の位置（地図の px）と、海の上か、歩いている途中の進み具合（0〜1）
func _piece_state() -> Array:
	if _walk_to.is_empty() or _walk_pts.size() < 2:
		return [_pos_px(_piece_place), false, 1.0]
	var u := smoothstep(0.0, 1.0, clampf(_walk_t / _walk_dur, 0.0, 1.0))
	var d := u * _walk_len[_walk_len.size() - 1]
	var i := 1
	while i < _walk_len.size() - 1 and _walk_len[i] < d:
		i += 1
	var seg := _walk_len[i] - _walk_len[i - 1]
	var k := 0.0 if seg <= 0.0 else (d - _walk_len[i - 1]) / seg
	return [_walk_pts[i - 1].lerp(_walk_pts[i], k), _walk_sea[i], u]


# --- 駒の3人 -------------------------------------------------------------------

## 3人の足もと（画面の px）
var _party_feet: Array[Vector2] = []
var _party_way := Vector2(0.35, 1.0)


## いま出撃する3人を、ダンジョンと同じ姿で小さく描く。先頭がランタンを提げ、海では小舟に乗る
func _build_party() -> void:
	_party_view = SubViewport.new()
	_party_view.transparent_bg = true
	_party_view.render_target_update_mode = SubViewport.UPDATE_ONCE
	_view.add_child(_party_view)
	_party_cam = WalkReady.set_stage(_party_view, Color(0, 0, 0, 0))
	var f := Vector3(0, -sin(Shape.ELEV), -cos(Shape.ELEV))
	_party_cam.basis = Basis(Vector3.RIGHT, Vector3(0, cos(Shape.ELEV), -sin(Shape.ELEV)), -f)
	_party_cam.position = -f * 40.0
	# 壁の灯りはなく、手元のランタンと夜の明るみだけ
	_party_mat = ShaderMaterial.new()
	_party_mat.shader = WalkReady.shader("body")
	var none := Image.create(1, 1, false, Image.FORMAT_RGBA8)
	var black := ImageTexture.create_from_image(none)
	for key in ["light_map", "height_map"]:
		_party_mat.set_shader_parameter(key, black)
	none.fill(Color(0.5, 1.0, 0.5))
	_party_mat.set_shader_parameter("light_dir", ImageTexture.create_from_image(none))
	_party_mat.set_shader_parameter("ambient_col", Vector3(0.26, 0.31, 0.37))
	_party_mat.set_shader_parameter("look", f)
	for member_id in RunState.progress.lineup:
		for d in GameData.data.party:
			if d.id == member_id:
				var fig := Figure.new()
				_party_view.add_child(fig)
				fig.setup(d.id, d.color, _party_mat)
				_party.append(fig)
	if not _party.is_empty():
		# まわりのにじむ光は island.gdshader の hand が受け持つ
		_party[0].carry_lantern(Node3D.new())
	_boat = MeshInstance3D.new()
	var g := Geo.new()
	var wood := Color(0.40, 0.27, 0.16, 0)
	g.lathe(Transform3D(Basis.from_scale(Vector3(0.62, 0.55, 1.75)), Vector3(0, -0.35, 0)), [Vector2(0.55, 0), Vector2(1.0, 1.0), Vector2(0.86, 1.0), Vector2(0.5, 0.35), Vector2(0, 0.35)], 10, wood)
	(_boat as MeshInstance3D).mesh = g.mesh()
	(_boat as MeshInstance3D).material_override = _party_mat
	_party_view.add_child(_boat)
	_party_pic.texture = _party_view.get_texture()
	_party_pic.visible = true
	_redraw()


## 道のり d の所（地図の px）
func _along(d: float) -> Vector2:
	var i := 1
	while i < _walk_len.size() - 1 and _walk_len[i] < d:
		i += 1
	var seg := _walk_len[i] - _walk_len[i - 1]
	return _walk_pts[i - 1].lerp(_walk_pts[i], 0.0 if seg <= 0.0 else clampf((d - _walk_len[i - 1]) / seg, 0.0, 1.0))


func _place_party() -> void:
	if _party_view == null:
		return
	var s := clampf(_zoom, 0.75, 1.35)
	var st := _piece_state()
	var u: float = st[2]
	var walking := not _walk_to.is_empty()
	# 町にいるときは広場の右手前に並び、歩くときは道の上に1列
	var rest := clampf(maxf(1.0 - u * 5.0, (u - 0.8) * 5.0), 0.0, 1.0) if walking else 1.0
	var base := _w2s(st[0]) + Vector2(20, 13) * s * rest
	var k := float(_view.size.x) / _map.size.x
	var one := 21.0 * s
	_party_view.size = Vector2i((PARTY_SIZE * k).ceil())
	_party_cam.size = PARTY_SIZE.y / one
	_party_pic.size = _party_view.size
	_party_pic.position = ((base - PARTY_SIZE * Vector2(0.5, 0.62)) * k).round()
	var deep := sin(Shape.ELEV)
	var total := _walk_len[_walk_len.size() - 1] if walking else 0.0
	var d := smoothstep(0.0, 1.0, clampf(_walk_t / maxf(_walk_dur, 0.01), 0.0, 1.0)) * total
	if walking:
		var way := _along(minf(d + 4.0, total)) - _along(maxf(d - 4.0, 0.0))
		if way.length() > 0.1:
			_party_way = Vector2(way.x, way.y / deep).normalized()
	var facing := _party_way.lerp(Vector2(0.35, 1.0), rest if not walking else 0.0).normalized()
	_party_feet.clear()
	_boat.visible = st[1]
	_boat.rotation.y = atan2(_party_way.x, _party_way.y)
	# カメラのまんなかは絵のまんなか。足もとは少し下に置いてある
	var down := PARTY_SIZE.y * 0.12
	_boat.position = Vector3(0, 0, down / one / deep)
	for i in _party.size():
		var line := Vector2.ZERO
		if walking:
			line = (_along(maxf(d - i * 15.0 * s / _zoom, 0.0)) - (st[0] as Vector2)) * _zoom
		var row: Vector2 = [Vector2(0, 2), Vector2(-14, -2), Vector2(14, -3)][i % 3] * s
		var off := line.lerp(row, rest)
		var y := 0.0
		if st[1]:
			off = Vector2(_party_way.x, _party_way.y * deep) * (1 - i) * 13.0 * s
			y = 0.05
		_party[i].position = Vector3(off.x / one, y, (off.y + down) / one / deep)
		_party[i].rotation.y = atan2(facing.x, facing.y) + (0.0 if walking else [0.0, 0.35, -0.35][i % 3])
		_party_feet.append(base + off)
	if not _party.is_empty():
		_party_mat.set_shader_parameter("hand", _party[0].position + Vector3(0.3, 1.0, 0.45))
	(_island.material as ShaderMaterial).set_shader_parameter("hand", Vector3((base.x + _offset.x) / _zoom, (base.y + _offset.y) / _zoom, 0.42 * clampf(0.2 + _zoom * 0.8, 0.0, 1.0)))
	_party_view.render_target_update_mode = SubViewport.UPDATE_ONCE


## 行くと何かある町か：行ける町で、まだ踏破していないダンジョンがある。
## ヴェルナは酒場に新しい仲間が来ているときも
func _has_news(p: Dictionary) -> bool:
	var id: String = str(p["id"])
	if not _news.has(id):
		var yes := false
		if p.get("open", false):
			for g in GameData.data.dungeons:
				if g.town == id and int(RunState.clears.get(g.id, 0)) == 0:
					yes = true
			if id == "verna" and RunState.new_member_count() > 0:
				yes = true
		_news[id] = yes
	return _news[id]
