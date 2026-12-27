extends Control
## 島の地図。町を押すと下に説明が出て、行ける町なら「入る」ボタンが出る。
## いま入れるのは港町ヴェルナだけで、入ると3つのダンジョンから行き先を選ぶ画面になる。
## 町と道は data/world.json。ヴェルナ以外はまだ入れない。
## 島は画面より大きく（world.json の size）、指でなぞる（マウスならドラッグ）と動かせる。
## 拡大縮小: 2本指でつまむ・広げる、ホイール、地図の左下の＋/−。縮小は島全体が収まるまで、拡大は ZOOM_MAX まで。
## パーティの駒: 町を押すと、駒がそこまで道（ネリス島へは船）を通って歩いていく（長くても WALK_MAX 秒。地図を押すとすぐ着く）。
## 駒のいる場所はセーブする（RunState.map_place）。町に入れるのは、駒がその町にいるときだけ。
## 町の説明には、その町の出身の仲間の顔と一言（world.json の native / native_line。2人いる町は natives。まだ来ていない仲間は出さない）、ダンジョンのある町ではその踏破も出す。

signal enter_town(place_id: String)
signal show_status
## お試し戦を始める（kind は trial.gd の "boss" か "storm"）
signal start_trial(kind: String)

const SEA := Color(0.09, 0.17, 0.27)
const OPEN_COLOR := Color(0.4, 0.95, 1.0)
## 右上の小さな全体図の幅
const MINI_W := 78.0
## 拡大の上限（1.0 が地図の元の大きさ）
const ZOOM_MAX := 1.8
const ZOOM_STEP := 1.25
## 古地図の色（町の名前の札、縁取り、方位記号）
const PAPER := Color(0.93, 0.86, 0.68)
const INK := Color(0.27, 0.18, 0.1)
const GOLD := Color(0.78, 0.62, 0.32)
## 雲の影（地図の大きさに対する割合と大きさ）。ゆっくり東へ流れる
const CLOUDS := [[0.1, 0.3, 1.0], [0.55, 0.15, 0.8], [0.35, 0.62, 1.2], [0.8, 0.8, 0.9], [0.2, 0.9, 0.7]]
## 動き（波・雲・煙）を描き直す間隔（秒）
const ANIM_STEP := 1.0 / 24.0
## 駒の歩く速さ（地図の px / 秒）と、移動にかける時間の下限・上限（秒）
const WALK_SPEED := 450.0
const WALK_MIN := 0.6
const WALK_MAX := 2.0
const IslandArt = preload("res://scenes/map/island_art.gd")
const Portrait = preload("res://scenes/common/portrait.gd")

## 島の地形の絵（一度だけ描いて使い回す。地図の画面を開き直しても描き直さない）
static var _art_tex: Texture2D
static var _art_glints: Array = []
## 雲の影（ふちのぼけた形。白で作り、描くときに色を付ける）
static var _cloud_tex: Texture2D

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


func _ready() -> void:
	_world = _load_world()
	var ws = _world.get("size", [1000, 1300])
	_world_size = Vector2(float(ws[0]), float(ws[1]))
	var bg := ColorRect.new()
	bg.color = Color(0.13, 0.13, 0.15)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 12)
	margin.add_theme_constant_override("margin_top", 44)
	add_child(margin)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 10)
	margin.add_child(root)

	var title := Label.new()
	title.text = "%sの地図" % str(_world.get("name", "島"))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 24)
	root.add_child(title)

	# 地図（海・陸・山・道・町を描く）
	_map = Control.new()
	_map.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_map.custom_minimum_size = Vector2(0, 360)
	_map.mouse_default_cursor_shape = Control.CURSOR_DRAG
	_map.clip_contents = true
	_map.draw.connect(_draw_map)
	_map.resized.connect(func():
		_clamp_offset()
		_map.queue_redraw())
	_map.gui_input.connect(_on_map_input)
	root.add_child(_map)
	# ＋/−（地図の上に重ねる）
	var zoom_box := VBoxContainer.new()
	zoom_box.add_theme_constant_override("separation", 6)
	# 左下に置く（右下には離れ小島がある）
	zoom_box.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	zoom_box.offset_left = 8
	zoom_box.offset_top = -108
	zoom_box.offset_right = 54
	zoom_box.offset_bottom = -8
	_map.add_child(zoom_box)
	for spec in [["＋", ZOOM_STEP], ["−", 1.0 / ZOOM_STEP]]:
		var zb := Button.new()
		zb.text = spec[0]
		zb.custom_minimum_size = Vector2(46, 46)
		zb.add_theme_font_size_override("font_size", 24)
		var factor: float = spec[1]
		zb.pressed.connect(func(): _zoom_at(_zoom * factor, _map.size / 2.0))
		zoom_box.add_child(zb)

	# 選んだ町の説明と「入る」ボタン
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0, 0, 0, 0.35)
	style.set_corner_radius_all(8)
	for side in [SIDE_LEFT, SIDE_RIGHT, SIDE_TOP, SIDE_BOTTOM]:
		style.set_content_margin(side, 10)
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
	_quote.add_theme_color_override("font_color", Color(0.93, 0.86, 0.68))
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
	trial.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	trial.offset_left = -196
	trial.offset_right = -110
	trial.offset_top = 4
	trial.offset_bottom = 40
	trial.pressed.connect(_open_trials)
	add_child(trial)

	if _cloud_tex == null:
		_cloud_tex = _make_cloud()
	if _art_tex == null:
		_bake_art()
	_build_routes()
	# 駒は前にいた場所から（なければ始まりの町）
	_piece_place = RunState.map_place if not _place(RunState.map_place).is_empty() else str(_world.get("start", "verna"))
	# 初めは入れる町（ヴェルナ）を選び、そこを画面のまんなかに
	_select(_piece_place)
	_center_on.call_deferred(_selected)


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


## 島全体が画面に収まる倍率
func _min_zoom() -> float:
	if _map == null or _map.size.x <= 0.0:
		return 0.3
	return minf(minf(_map.size.x / _world_size.x, _map.size.y / _world_size.y), 1.0)


## 見ている位置を、島の外に出すぎないようにする。島が画面より小さい向きは、まんなかに置く
func _clamp_offset() -> void:
	_zoom = clampf(_zoom, _min_zoom(), ZOOM_MAX)
	var shown := _world_size * _zoom
	for axis in 2:
		if shown[axis] <= _map.size[axis]:
			_offset[axis] = (shown[axis] - _map.size[axis]) / 2.0
		else:
			_offset[axis] = clampf(_offset[axis], 0.0, shown[axis] - _map.size[axis])


## 画面の点 at を動かさずに、倍率を z にする
func _zoom_at(z: float, at: Vector2) -> void:
	var world_pt := (at + _offset) / _zoom
	_zoom = clampf(z, _min_zoom(), ZOOM_MAX)
	_offset = world_pt * _zoom - at
	_clamp_offset()
	_map.queue_redraw()


## その町が画面のまんなかに来るように動かす
func _center_on(id: String) -> void:
	var p := _place(id)
	if p.is_empty():
		return
	_offset = Vector2(float(p["pos"][0]) * _world_size.x, float(p["pos"][1]) * _world_size.y) * _zoom - _map.size / 2.0
	_clamp_offset()
	_map.queue_redraw()


## ふちがなめらかに消える雲の形を作る
func _make_cloud() -> Texture2D:
	var size := Vector2i(84, 52)
	var img := Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
	for y in size.y:
		for x in size.x:
			var p := Vector2((x + 0.5) / size.x * 4.2 - 2.1, (y + 0.5) / size.y * 2.6 - 1.3)
			var a := 0.0
			for puff in [[0.0, 0.0, 1.0], [0.9, 0.1, 0.8], [-0.85, 0.15, 0.75], [0.35, -0.35, 0.7], [-0.3, 0.35, 0.65]]:
				var d := p.distance_to(Vector2(puff[0], puff[1])) / float(puff[2])
				a = maxf(a, 1.0 - smoothstep(0.35, 1.15, d))
			img.set_pixel(x, y, Color(1, 1, 1, a))
	return ImageTexture.create_from_image(img)


## 島の地形を SubViewport に一度だけ描き、絵（縮小用の段階つき）にして取っておく
func _bake_art() -> void:
	var art := preload("res://scenes/map/island_art.gd").new()
	art.world = _world
	art.world_size = _world_size
	var vp := SubViewport.new()
	vp.size = Vector2i(_world_size * art.ART_SCALE)
	vp.disable_3d = true
	vp.transparent_bg = false
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	vp.add_child(art)
	add_child(vp)
	await RenderingServer.frame_post_draw
	if not is_instance_valid(vp):
		return
	_art_glints = art.glints.duplicate()
	var img := vp.get_texture().get_image()
	if img != null and not img.is_empty():
		img.generate_mipmaps()
		_art_tex = ImageTexture.create_from_image(img)
		vp.queue_free()
	else:
		_art_tex = vp.get_texture()
	if is_instance_valid(_map):
		_map.queue_redraw()


func _process(delta: float) -> void:
	# 波のきらめき・雲の影・工場の煙をゆっくり動かす（見えているときだけ）
	if not is_visible_in_tree() or _map == null:
		return
	_time += delta
	if not _walk_to.is_empty():
		_walk_t += delta
		if _walk_t >= _walk_dur:
			_arrive()
		_map.queue_redraw()
		return
	_anim_wait -= delta
	if _anim_wait <= 0.0:
		_anim_wait = ANIM_STEP
		_map.queue_redraw()


## 地図の上の点（px）→ 画面の位置
func _w2s(v: Vector2) -> Vector2:
	return v * _zoom - _offset


func _draw_map() -> void:
	var area := _map.size
	_map.draw_rect(Rect2(Vector2.ZERO, area), SEA)
	if _art_tex != null:
		_map.draw_texture_rect(_art_tex, Rect2(-_offset, _world_size * _zoom), false)
	var view := Rect2(Vector2(-40, -40), area + Vector2(80, 80))
	# 雲の影（地図ごと動き、さらにゆっくり東へ流れる）
	for c in CLOUDS:
		var x := fmod(float(c[0]) * _world_size.x + _time * 7.0, _world_size.x + 300.0) - 150.0
		var at := _w2s(Vector2(x, float(c[1]) * _world_size.y))
		var k: float = float(c[2]) * 60.0 * _zoom
		if not view.grow(k * 2.0).has_point(at):
			continue
		_map.draw_texture_rect(_cloud_tex, Rect2(at - Vector2(k * 2.1, k * 1.3), Vector2(k * 4.2, k * 2.6)), false, Color(0.04, 0.07, 0.12, 0.30))
	# 海岸の外の波のきらめき
	for g in _art_glints:
		var at := _w2s(g[0])
		if not view.has_point(at):
			continue
		var a := sin(_time * 1.6 + g[1])
		if a <= 0.2:
			continue
		var w := (3.0 + a * 4.0) * clampf(_zoom, 0.6, 1.4)
		_map.draw_arc(at, w, PI * 1.15, PI * 1.85, 6, Color(0.9, 0.96, 1.0, (a - 0.2) * 0.55), 1.5, true)
	# 町の印。選んでいる町は羊皮紙色の輪。
	# 水色に光るのは「行くと何かある町」だけ（未踏破のダンジョンか、酒場に新しい仲間）
	var font := get_theme_default_font()
	var s := clampf(_zoom, 0.75, 1.35)
	var pulse := 0.5 + 0.5 * sin(_time * 3.0)
	for p in _world.get("places", []):
		var at := _w2s(Vector2(float(p["pos"][0]), float(p["pos"][1])) * _world_size)
		var foot := at + Vector2(0, 4) * s
		if _has_news(p):
			_map.draw_circle(foot, 22.0 * s, Color(OPEN_COLOR, 0.12 + 0.14 * pulse))
			_map.draw_arc(foot, 22.0 * s, 0, TAU, 40, Color(OPEN_COLOR, 0.55 + 0.35 * pulse), 2.0, true)
		if p["id"] == _selected:
			_map.draw_arc(foot, 26.0 * s, 0, TAU, 40, Color(PAPER, 0.6 + 0.35 * pulse), 2.0, true)
		_draw_icon(str(p.get("icon", p.get("kind", ""))), at, s)
	_draw_piece(s)
	# 名前の札（羊皮紙の色。行ける町は水色の縁）
	for p in _world.get("places", []):
		var at := _w2s(Vector2(float(p["pos"][0]), float(p["pos"][1])) * _world_size)
		var open: bool = p.get("open", false)
		var label: String = p["name"]
		var fs := 14 if open else 12
		var w := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var box := Rect2(at + Vector2(-w / 2.0 - 6.0, -32.0 * s - fs - 6.0), Vector2(w + 12.0, fs + 7.0))
		# 画面の外の町の札は出さない（縁に寄せると、ほかの札と重なる）
		if not Rect2(Vector2.ZERO, area).grow(-4.0).has_point(at):
			continue
		box = _keep_label_clear(box, area)
		_map.draw_rect(Rect2(box.position + Vector2(2, 2), box.size), Color(0, 0, 0, 0.3))
		_map.draw_rect(box, PAPER if open else PAPER.darkened(0.12))
		_map.draw_rect(box, OPEN_COLOR.darkened(0.25) if open else INK, false, 1.5 if open else 1.0)
		_map.draw_string(font, box.position + Vector2(6.0, fs + 1.0), label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, INK)
	_draw_frame(area)
	_draw_compass(Vector2(38, 46))
	_draw_minimap()


## 町の印。種類ごとに形を変える（港・城・鉱山・工場・市場・遺跡・小島）
func _draw_icon(kind: String, at: Vector2, s: float) -> void:
	var o := at
	var P := func(pts: Array) -> PackedVector2Array:
		var out := PackedVector2Array()
		for q in pts:
			out.append(o + Vector2(q[0], q[1]) * s)
		return out
	var fill := func(pts: Array, col: Color) -> void:
		var poly: PackedVector2Array = P.call(pts)
		_map.draw_colored_polygon(poly, col)
		poly.append(poly[0])
		_map.draw_polyline(poly, INK, 1.2, true)
	var wall := Color(0.86, 0.8, 0.68)
	var roof := Color(0.72, 0.3, 0.22)
	var stone := Color(0.62, 0.6, 0.56)
	# 足もとの影
	_map.draw_set_transform(o + Vector2(2, 9) * s, 0.0, Vector2(1.0, 0.38))
	_map.draw_circle(Vector2.ZERO, 17.0 * s, Color(0, 0, 0, 0.32))
	_map.draw_set_transform(Vector2.ZERO)
	match kind:
		"port":
			# 桟橋と家と帆船
			_map.draw_line(o + Vector2(-2, 8) * s, o + Vector2(-2, 18) * s, Color(0.45, 0.3, 0.18), 3.0 * s)
			fill.call([[-15, 8], [-15, -2], [-9, -8], [-3, -2], [-3, 8]], wall)
			fill.call([[-16, -1], [-9, -9], [-2, -1]], roof)
			fill.call([[-3, 8], [-3, -4], [3, -10], [9, -4], [9, 8]], wall)
			fill.call([[-4, -3], [3, -11], [10, -3]], Color(0.25, 0.4, 0.62))
			fill.call([[6, 12], [20, 12], [17, 17], [9, 17]], Color(0.45, 0.3, 0.18))
			_map.draw_line(o + Vector2(13, 12) * s, o + Vector2(13, -6) * s, INK, 1.5)
			fill.call([[14, -5], [21, 9], [14, 9]], Color(0.97, 0.95, 0.88))
		"castle":
			# 城壁・塔ふたつ・旗
			fill.call([[-14, 9], [-14, -2], [14, -2], [14, 9]], stone)
			for x in [-14, -6, 2, 10]:
				fill.call([[x, -2], [x, -5], [x + 4, -5], [x + 4, -2]], stone)
			fill.call([[-19, 9], [-19, -10], [-11, -10], [-11, 9]], stone.lightened(0.1))
			fill.call([[11, 9], [11, -10], [19, -10], [19, 9]], stone.darkened(0.08))
			fill.call([[-20, -10], [-15, -20], [-10, -10]], Color(0.25, 0.32, 0.55))
			fill.call([[10, -10], [15, -20], [20, -10]], Color(0.25, 0.32, 0.55))
			fill.call([[-4, 9], [-4, 2], [0, -1], [4, 2], [4, 9]], Color(0.3, 0.22, 0.14))
			_map.draw_line(o + Vector2(15, -20) * s, o + Vector2(15, -28) * s, INK, 1.2)
			fill.call([[15, -28], [23, -26], [15, -23]], Color(0.85, 0.2, 0.2))
		"mine":
			# 岩山の坑道の口と、線路
			fill.call([[-20, 10], [-14, -6], [-4, -14], [8, -10], [18, -2], [21, 10]], Color(0.5, 0.45, 0.4))
			fill.call([[-6, 10], [-6, 0], [0, -6], [6, 0], [6, 10]], Color(0.12, 0.1, 0.09))
			_map.draw_line(o + Vector2(-7, 0) * s, o + Vector2(7, 0) * s, Color(0.55, 0.38, 0.2), 2.5 * s)
			_map.draw_line(o + Vector2(-7, 0) * s, o + Vector2(-7, 10) * s, Color(0.55, 0.38, 0.2), 2.5 * s)
			_map.draw_line(o + Vector2(7, 0) * s, o + Vector2(7, 10) * s, Color(0.55, 0.38, 0.2), 2.5 * s)
			for k in 4:
				_map.draw_line(o + Vector2(-3 + k * 2, 11 + k * 2) * s, o + Vector2(5 + k * 2, 11 + k * 2) * s, INK, 1.0)
			fill.call([[10, 10], [10, 3], [15, -1], [20, 3], [20, 10]], wall)
		"factory":
			# のこぎり屋根の工場と煙突ふたつ（煙はゆっくり上る）
			fill.call([[-18, 9], [-18, -2], [-12, -8], [-12, -2], [-4, -8], [-4, -2], [4, -8], [4, -2], [12, -8], [12, 9]], Color(0.6, 0.42, 0.34))
			fill.call([[13, 9], [13, -20], [18, -20], [18, 9]], Color(0.42, 0.34, 0.3))
			fill.call([[5, -2], [5, -16], [9, -16], [9, -2]], Color(0.42, 0.34, 0.3))
			for wx in [-14, -7, 0, 6]:
				_map.draw_rect(Rect2(o + Vector2(wx, 1) * s, Vector2(3, 3) * s), Color(1.0, 0.85, 0.45))
			for chim in [[15.5, -20, 0.0], [7, -16, 1.7]]:
				for k in 4:
					var t := fmod(_time * 0.35 + k * 0.25 + chim[2], 1.0)
					var at2: Vector2 = o + (Vector2(chim[0], chim[1]) + Vector2(t * 10.0 + sin(t * 6.0 + k) * 2.0, -t * 22.0)) * s
					_map.draw_circle(at2, (2.5 + t * 5.0) * s, Color(0.85, 0.85, 0.85, 0.45 * (1.0 - t)))
		"market":
			# しまの天幕ふたつと荷
			fill.call([[-18, 8], [-10, -12], [-2, 8]], Color(0.95, 0.9, 0.78))
			fill.call([[-14, 8], [-10, -12], [-6, 8]], Color(0.75, 0.25, 0.2))
			fill.call([[0, 8], [8, -16], [17, 8]], Color(0.95, 0.9, 0.78))
			fill.call([[4, 8], [8, -16], [12, 8]], Color(0.2, 0.45, 0.6))
			_map.draw_line(o + Vector2(8, -16) * s, o + Vector2(8, -22) * s, INK, 1.2)
			fill.call([[8, -22], [14, -20], [8, -18]], Color(0.95, 0.75, 0.2))
			fill.call([[17, 10], [17, 4], [22, 4], [22, 10]], Color(0.6, 0.42, 0.24))
		"ruins":
			# 折れた柱と、落ちた石
			fill.call([[-16, -1], [12, -1], [12, 3], [-16, 3]], stone.lightened(0.1))
			fill.call([[-16, 3], [-16, 10], [16, 10], [16, 3]], stone.darkened(0.05))
			fill.call([[-13, -1], [-13, -18], [-8, -18], [-8, -1]], stone.lightened(0.2))
			fill.call([[-3, -1], [-3, -12], [0, -14], [2, -11], [2, -1]], stone.lightened(0.2))
			fill.call([[7, -1], [7, -7], [9, -9], [12, -6], [12, -1]], stone.lightened(0.2))
			fill.call([[-15, -18], [-6, -18], [-6, -21], [-15, -21]], stone)
			fill.call([[14, 10], [15, 5], [21, 6], [21, 10]], stone)
			_map.draw_line(o + Vector2(-10, -14) * s, o + Vector2(-10, -4) * s, Color(0.3, 0.5, 0.25, 0.8), 1.5)
		"isle":
			# 小屋とヤシの木
			fill.call([[-12, 9], [-12, 1], [-6, -4], [0, 1], [0, 9]], wall)
			fill.call([[-13, 2], [-6, -5], [1, 2]], Color(0.7, 0.55, 0.3))
			_map.draw_line(o + Vector2(8, 10) * s, o + Vector2(5, -10) * s, Color(0.5, 0.35, 0.2), 2.5 * s)
			for leaf in [[-1, -1], [1, -1], [-0.6, 0.5], [0.8, 0.6]]:
				_map.draw_line(o + Vector2(5, -10) * s, o + (Vector2(5, -10) + Vector2(leaf[0] * 11, leaf[1] * 6 + 3)) * s, Color(0.2, 0.5, 0.25), 3.0 * s)
		_:
			fill.call([[-8, 8], [-8, -2], [0, -9], [8, -2], [8, 8]], wall)


## 画面のふちの古地図らしい縁取り（ふちを暗く、二重の線と角の飾り）
func _draw_frame(area: Vector2) -> void:
	var dark := Color(0.12, 0.08, 0.04, 0.5)
	var clear := Color(0.12, 0.08, 0.04, 0.0)
	var d := 22.0
	var rects := [
		[Vector2(0, 0), Vector2(area.x, 0), Vector2(area.x - d, d), Vector2(d, d)],
		[Vector2(0, area.y), Vector2(area.x, area.y), Vector2(area.x - d, area.y - d), Vector2(d, area.y - d)],
		[Vector2(0, 0), Vector2(0, area.y), Vector2(d, area.y - d), Vector2(d, d)],
		[Vector2(area.x, 0), Vector2(area.x, area.y), Vector2(area.x - d, area.y - d), Vector2(area.x - d, d)],
	]
	for r in rects:
		_map.draw_polygon(PackedVector2Array(r), PackedColorArray([dark, dark, clear, clear]))
	_map.draw_rect(Rect2(Vector2(1.5, 1.5), area - Vector2(3, 3)), INK, false, 3.0)
	_map.draw_rect(Rect2(Vector2(6, 6), area - Vector2(12, 12)), Color(GOLD, 0.85), false, 1.2)
	for c in [Vector2(6, 6), Vector2(area.x - 6, 6), Vector2(6, area.y - 6), Vector2(area.x - 6, area.y - 6)]:
		_map.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -5), c + Vector2(5, 0), c + Vector2(0, 5), c + Vector2(-5, 0)]), GOLD)
		_map.draw_circle(c, 1.6, INK)


## 名前の札が、地図の縁取り・左上の方位記号・右上の小さな全体図に重ならない位置に動かす
func _keep_label_clear(box: Rect2, area: Vector2) -> Rect2:
	var edge := 26.0
	box.position.x = clampf(box.position.x, edge, area.x - box.size.x - edge)
	box.position.y = clampf(box.position.y, edge, area.y - box.size.y - edge)
	var avoid: Array[Rect2] = [Rect2(Vector2(8, 8), Vector2(62, 68))]
	if not _all_visible():
		avoid.append(_mini_rect().grow(6.0))
	for r in avoid:
		if box.intersects(r):
			# 横に逃がせるほうへずらす。逃がせなければ下へ
			var right := r.end.x + 2.0
			var left := r.position.x - box.size.x - 2.0
			if right + box.size.x <= area.x - edge:
				box.position.x = right
			elif left >= edge:
				box.position.x = left
			else:
				box.position.y = r.end.y + 2.0
	return box


## 方位記号（左上）
func _draw_compass(c: Vector2) -> void:
	var r := 22.0
	_map.draw_circle(c, r + 3.0, Color(PAPER, 0.75))
	_map.draw_arc(c, r + 3.0, 0, TAU, 40, INK, 1.2, true)
	_map.draw_arc(c, r - 3.0, 0, TAU, 40, Color(INK, 0.5), 1.0, true)
	for i in 8:
		var a := -PI / 2.0 + i * PI / 4.0
		var long := i % 2 == 0
		var tip := c + Vector2(cos(a), sin(a)) * (r if long else r * 0.6)
		var side := Vector2(cos(a + PI / 2.0), sin(a + PI / 2.0)) * (4.5 if long else 3.0)
		_map.draw_colored_polygon(PackedVector2Array([c, tip, c + side]), INK if long else Color(INK, 0.7))
		_map.draw_colored_polygon(PackedVector2Array([c, tip, c - side]), GOLD if long else PAPER.darkened(0.2))
	_map.draw_circle(c, 2.5, Color(0.8, 0.2, 0.15))
	var font := get_theme_default_font()
	_map.draw_string_outline(font, c + Vector2(-4.5, -r - 5.0), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, 5, PAPER)
	_map.draw_string(font, c + Vector2(-4.5, -r - 5.0), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, INK)


## 右上の小さな全体図。いま見ている所を枠で示す（押すとそこへ動く）
func _mini_rect() -> Rect2:
	var h := MINI_W * _world_size.y / _world_size.x
	return Rect2(Vector2(_map.size.x - MINI_W - 12.0, 12.0), Vector2(MINI_W, h))


## 島全体が見えているか（このときは全体図を出さない）
func _all_visible() -> bool:
	return _zoom <= _min_zoom() + 0.001


func _draw_minimap() -> void:
	if _all_visible():
		return
	var r := _mini_rect()
	var k := r.size.x / _world_size.x
	_map.draw_rect(r.grow(3.0), INK)
	_map.draw_rect(r.grow(1.5), GOLD)
	if _art_tex != null:
		_map.draw_texture_rect(_art_tex, r, false)
	else:
		_map.draw_rect(r, SEA)
	for p in _world.get("places", []):
		var at: Vector2 = r.position + Vector2(float(p["pos"][0]) * _world_size.x, float(p["pos"][1]) * _world_size.y) * k
		_map.draw_circle(at, 2.8 if p.get("open", false) else 2.0, INK)
		_map.draw_circle(at, 2.0 if p.get("open", false) else 1.3, OPEN_COLOR if p.get("open", false) else PAPER)
	var view := Rect2(r.position + _offset / _zoom * k, _map.size / _zoom * k).intersection(r)
	_map.draw_rect(view, Color(1, 1, 1, 0.95), false, 1.5)


## 地図をなぞると動かす。動かさずに離したら、いちばん近い町を選ぶ（指で押しやすいよう、少し離れていても拾う）
## 1本指はマウスのまねとしても届くので、動かすのと押すのはマウスの出来事で見る。
## 2本指のつまみ・広げは、指の出来事（ScreenTouch / ScreenDrag）で拡大縮小する。その間は動かすのも押すのも止める
func _on_map_input(event: InputEvent) -> void:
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
		_map.queue_redraw()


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
		_offset = (at - r.position) * k * _zoom - _map.size / 2.0
		_clamp_offset()
		_map.queue_redraw()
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
	_map.queue_redraw()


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
			var pts: PackedVector2Array = IslandArt.sea_curve(_pos_px(a), _pos_px(b)) if spec[1] else IslandArt.road_curve(_pos_px(a), _pos_px(b))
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
	_map.queue_redraw()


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


## パーティの駒（3人の色の小さな頭を木の台にのせたもの。海の上では小舟に乗る）
func _draw_piece(s: float) -> void:
	s *= 1.25
	var st := _piece_state()
	var u: float = st[2]
	# 町にいるときは印の右下に置き、歩くときは道の上へ寄せる
	var rest := clampf(maxf(1.0 - u * 5.0, (u - 0.8) * 5.0), 0.0, 1.0) if not _walk_to.is_empty() else 1.0
	var at := _w2s(st[0]) + Vector2(20, 10) * s * rest
	var walking := not _walk_to.is_empty()
	var bob := -absf(sin(_time * 14.0)) * 3.0 * s if walking else 0.0
	_map.draw_set_transform(at + Vector2(1, 6) * s, 0.0, Vector2(1.0, 0.4))
	_map.draw_circle(Vector2.ZERO, 14.0 * s, Color(0, 0, 0, 0.35))
	_map.draw_set_transform(Vector2.ZERO)
	if st[1]:
		_map.draw_colored_polygon(PackedVector2Array([at + Vector2(-16, 0) * s, at + Vector2(16, 0) * s, at + Vector2(11, 7) * s, at + Vector2(-11, 7) * s]), Color(0.5, 0.33, 0.2))
		_map.draw_line(at + Vector2(-16, 0) * s, at + Vector2(16, 0) * s, INK, 1.2)
	else:
		_map.draw_set_transform(at + Vector2(0, 2) * s, 0.0, Vector2(1.0, 0.45))
		_map.draw_circle(Vector2.ZERO, 13.0 * s, Color(0.55, 0.38, 0.22))
		_map.draw_arc(Vector2.ZERO, 13.0 * s, 0, TAU, 24, INK, 1.5, true)
		_map.draw_set_transform(Vector2.ZERO)
	# 駒の3人は、いま出撃する仲間の色
	var party: Array = []
	for member_id in RunState.progress.lineup:
		for d in GameData.data.party:
			if d.id == member_id:
				party.append(d)
	for i in party.size():
		var hx := (i - (party.size() - 1) / 2.0) * 8.5
		var h := at + Vector2(hx, -6.0 - (2.0 if i == 1 else 0.0)) * s + Vector2(0, bob if (i + int(_time * 7.0)) % 2 == 0 else bob * 0.5)
		_map.draw_circle(h, 5.8 * s, INK)
		_map.draw_circle(h, 4.8 * s, party[i].color)
		_map.draw_circle(h + Vector2(-1.6, -0.6) * s, 0.9 * s, Color(0, 0, 0, 0.8))
		_map.draw_circle(h + Vector2(1.6, -0.6) * s, 0.9 * s, Color(0, 0, 0, 0.8))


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
