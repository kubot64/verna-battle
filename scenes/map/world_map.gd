extends Control
## 島の地図。町を押すと下に説明が出て、行ける町なら「入る」ボタンが出る。
## いま入れるのは港町ヴェルナだけで、入ると3つのダンジョンから行き先を選ぶ画面になる。
## 町と道は data/world.json。ほかの町の名前は仮で、まだ入れない。
## 島は画面より大きく（world.json の size）、指でなぞる（マウスならドラッグ）と動かせる。
## 拡大縮小: 2本指でつまむ・広げる、ホイール、地図の右下の＋/−。縮小は島全体が収まるまで、拡大は ZOOM_MAX まで。

signal enter_town(place_id: String)
signal show_status

const SEA := Color(0.12, 0.2, 0.3)
const LAND := Color(0.36, 0.42, 0.3)
const LAND_EDGE := Color(0.62, 0.6, 0.45)
const MOUNTAIN := Color(0.5, 0.5, 0.46)
const ROAD := Color(0.85, 0.78, 0.6, 0.55)
const OPEN_COLOR := Color(0.4, 0.95, 1.0)
## 右上の小さな全体図の幅
const MINI_W := 78.0
## 拡大の上限（1.0 が地図の元の大きさ）
const ZOOM_MAX := 1.8
const ZOOM_STEP := 1.25
const LOCKED_COLOR := Color(0.75, 0.75, 0.75)
const FOREST := Color(0.24, 0.36, 0.24)
const SAND := Color(0.62, 0.56, 0.38)
const WATER := Color(0.2, 0.34, 0.48)
## 島の形（地図の大きさに対する割合）。手で置いた点を滑らかにつなぐ
const COAST := [
	[0.14, 0.10], [0.28, 0.04], [0.44, 0.06], [0.56, 0.03], [0.72, 0.07], [0.86, 0.15],
	[0.93, 0.30], [0.88, 0.40], [0.95, 0.52], [0.91, 0.66], [0.82, 0.74], [0.74, 0.86],
	[0.60, 0.90], [0.52, 0.95], [0.42, 0.92], [0.30, 0.95], [0.20, 0.86], [0.08, 0.76],
	[0.05, 0.60], [0.10, 0.48], [0.04, 0.34], [0.08, 0.20],
]
## 山（北に連なる山脈）
const MOUNTAINS := [[0.26, 0.15], [0.31, 0.18], [0.36, 0.20], [0.46, 0.17], [0.52, 0.14], [0.58, 0.18],
	[0.22, 0.22], [0.29, 0.25], [0.50, 0.22], [0.63, 0.12], [0.70, 0.17], [0.33, 0.10]]
## 森（木の丸の固まり）
const FORESTS := [[0.73, 0.33, 0.07], [0.78, 0.41, 0.05], [0.30, 0.38, 0.06], [0.84, 0.24, 0.05], [0.64, 0.72, 0.05]]
## 湖（中心と半径）と川（点の列）
const LAKE := [0.62, 0.24, 0.05]
const RIVER := [[0.62, 0.28], [0.64, 0.40], [0.60, 0.50], [0.58, 0.62], [0.55, 0.74], [0.56, 0.86], [0.58, 0.92]]
## 離れ小島の形（中心からの割合。地図の大きさに対して）
const ISLE := [[-0.05, -0.01], [-0.02, -0.035], [0.03, -0.03], [0.055, 0.0], [0.03, 0.03], [-0.03, 0.03]]
const ROUTE := Color(0.6, 0.85, 1.0, 0.6)
## 西の砂漠
const DESERT := [[0.07, 0.50], [0.18, 0.46], [0.28, 0.52], [0.26, 0.66], [0.15, 0.72], [0.07, 0.64]]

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
var _enter_button: Button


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
	title.text = "島の地図"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 24)
	root.add_child(title)
	var sub := Label.new()
	sub.text = "%s　なぞって動かす・2本指で拡大縮小" % str(_world.get("name", ""))
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 12)
	sub.modulate = Color(1, 1, 1, 0.6)
	root.add_child(sub)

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
	panel.custom_minimum_size = Vector2(0, 176)
	root.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	panel.add_child(box)
	_info = RichTextLabel.new()
	_info.bbcode_enabled = true
	_info.fit_content = true
	_info.scroll_active = false
	_info.add_theme_font_size_override("normal_font_size", 14)
	_info.add_theme_font_size_override("bold_font_size", 17)
	box.add_child(_info)
	_enter_button = Button.new()
	_enter_button.custom_minimum_size = Vector2(0, 52)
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

	# 初めは入れる町（ヴェルナ）を選び、そこを画面のまんなかに
	_select(str(_world.get("start", "verna")))
	_center_on.call_deferred(_selected)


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


func _draw_map() -> void:
	var rect := Rect2(Vector2.ZERO, _map.size)
	_map.draw_rect(rect, SEA)
	# 波の線（地図ごと動く）
	for i in 14:
		for k in 8:
			var w := Vector2(_world_size.x * (0.03 + k * 0.13 + (i % 2) * 0.06), _world_size.y * (0.04 + i * 0.07)) * _zoom - _offset
			_map.draw_arc(w, 6.0, PI * 1.1, PI * 1.9, 6, Color(1, 1, 1, 0.08), 1.5)
	# 陸（点を滑らかにつないだ形）
	var coast := PackedVector2Array()
	for i in COAST.size():
		var a: Vector2 = _to_map(COAST[i])
		var b: Vector2 = _to_map(COAST[(i + 1) % COAST.size()])
		var c: Vector2 = _to_map(COAST[(i + 2) % COAST.size()])
		var p0: Vector2 = _to_map(COAST[(i - 1 + COAST.size()) % COAST.size()])
		for t in 6:
			coast.append(_catmull(p0, a, b, c, t / 6.0))
	_map.draw_colored_polygon(coast, LAND)
	coast.append(coast[0])
	_map.draw_polyline(coast, LAND_EDGE, 2.0, true)
	# 離れ小島
	for p in _world.get("places", []):
		if p.get("kind", "") != "isle":
			continue
		var isle := PackedVector2Array()
		for i in ISLE.size():
			var q0: Vector2 = _isle_pt(p, ISLE[(i - 1 + ISLE.size()) % ISLE.size()])
			var q1: Vector2 = _isle_pt(p, ISLE[i])
			var q2: Vector2 = _isle_pt(p, ISLE[(i + 1) % ISLE.size()])
			var q3: Vector2 = _isle_pt(p, ISLE[(i + 2) % ISLE.size()])
			for t in 5:
				isle.append(_catmull(q0, q1, q2, q3, t / 5.0))
		_map.draw_colored_polygon(isle, LAND)
		isle.append(isle[0])
		_map.draw_polyline(isle, LAND_EDGE, 2.0, true)
	# 船の航路（海の上の点線）
	for r in _world.get("sea_routes", []):
		var a := _place(r[0])
		var b := _place(r[1])
		if a.is_empty() or b.is_empty():
			continue
		var from := _to_map(a["pos"])
		var to := _to_map(b["pos"])
		var mid := (from + to) / 2.0 + Vector2(-20, 110)
		var prev := from
		for t in range(1, 13):
			var u := t / 12.0
			var pt := from.lerp(mid, u).lerp(mid.lerp(to, u), u)
			if t % 2 == 1:
				_map.draw_line(prev, pt, ROUTE, 2.0, true)
			prev = pt
	# 西の砂漠
	var desert := PackedVector2Array()
	for i in DESERT.size():
		var p0: Vector2 = _to_map(DESERT[(i - 1 + DESERT.size()) % DESERT.size()])
		var a: Vector2 = _to_map(DESERT[i])
		var b: Vector2 = _to_map(DESERT[(i + 1) % DESERT.size()])
		var c: Vector2 = _to_map(DESERT[(i + 2) % DESERT.size()])
		for t in 5:
			desert.append(_catmull(p0, a, b, c, t / 5.0))
	_map.draw_colored_polygon(desert, SAND)
	for i in 6:
		var d: Vector2 = _to_map([0.12 + (i % 3) * 0.05, 0.54 + (i / 3) * 0.07])
		_map.draw_arc(d, 8.0 * _zoom, PI * 1.15, PI * 1.85, 6, Color(0.45, 0.38, 0.22), 2.0)
	# 川と湖
	var river := PackedVector2Array()
	for r in RIVER:
		river.append(_to_map(r))
	_map.draw_polyline(river, WATER, maxf(5.0 * _zoom, 2.0), true)
	_map.draw_circle(_to_map(LAKE), LAKE[2] * _world_size.x * _zoom, WATER)
	# 森（木の丸を固めて描く）
	for fo in FORESTS:
		var center: Vector2 = _to_map(fo)
		var r: float = float(fo[2]) * _world_size.x * _zoom
		for k in 9:
			var ang := k * 2.4
			var rr := r * (0.25 + 0.75 * fmod(k * 0.37, 1.0))
			_map.draw_circle(center + Vector2(cos(ang), sin(ang)) * rr, 11.0 * _zoom, FOREST)
			_map.draw_circle(center + Vector2(cos(ang), sin(ang)) * rr + Vector2(-3, -3) * _zoom, 4.0 * _zoom, FOREST.lightened(0.15))
	# 山
	for m in MOUNTAINS:
		var p: Vector2 = _to_map(m)
		var ms := clampf(_zoom, 0.45, 1.5)
		var tri := PackedVector2Array([p + Vector2(-13, 9) * ms, p + Vector2(0, -12) * ms, p + Vector2(13, 9) * ms])
		_map.draw_colored_polygon(tri, MOUNTAIN)
		_map.draw_colored_polygon(PackedVector2Array([p + Vector2(-4, -6) * ms, p + Vector2(0, -12) * ms, p + Vector2(4, -6) * ms]), Color(0.92, 0.92, 0.95))
	# 道（点線）
	for r in _world.get("roads", []):
		var a := _place(r[0])
		var b := _place(r[1])
		if a.is_empty() or b.is_empty():
			continue
		_map.draw_dashed_line(_to_map(a["pos"]), _to_map(b["pos"]), ROAD, 2.0, 6.0)
	# 町
	var font := get_theme_default_font()
	for p in _world.get("places", []):
		var at: Vector2 = _to_map(p["pos"])
		var open: bool = p.get("open", false)
		var color: Color = OPEN_COLOR if open else LOCKED_COLOR
		var radius := 11.0 if open else 8.0
		if p["id"] == _selected:
			_map.draw_circle(at, radius + 7.0, Color(color, 0.25))
			_map.draw_arc(at, radius + 7.0, 0, TAU, 32, color, 2.0, true)
		_map.draw_circle(at, radius, Color(0.1, 0.1, 0.12))
		_map.draw_circle(at, radius - 3.0, color if open else Color(color, 0.6))
		if p.get("kind", "") == "port":
			# 港の印（錨の代わりに小さな波）
			_map.draw_arc(at + Vector2(0, radius + 5), 5.0, 0.2, PI - 0.2, 8, color, 2.0)
		var label: String = p["name"]
		var fs := 14 if open else 12
		var w := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var pos := at + Vector2(-w / 2.0, -radius - 8)
		pos.x = clampf(pos.x, 4.0, _map.size.x - w - 4.0)
		_map.draw_string_outline(font, pos, label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 4, Color(0, 0, 0, 0.8))
		_map.draw_string(font, pos, label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE if open else Color(1, 1, 1, 0.75))
	_draw_minimap()


## 右上の小さな全体図。いま見ている所を枠で示す（押すとそこへ動く）
func _mini_rect() -> Rect2:
	var h := MINI_W * _world_size.y / _world_size.x
	return Rect2(Vector2(_map.size.x - MINI_W - 6.0, 6.0), Vector2(MINI_W, h))


## 島全体が見えているか（このときは全体図を出さない）
func _all_visible() -> bool:
	return _zoom <= _min_zoom() + 0.001


func _draw_minimap() -> void:
	if _all_visible():
		return
	var r := _mini_rect()
	var k := r.size.x / _world_size.x
	_map.draw_rect(r.grow(2.0), Color(0, 0, 0, 0.55))
	_map.draw_rect(r, SEA.darkened(0.2))
	var shape := PackedVector2Array()
	for c in COAST:
		shape.append(r.position + Vector2(float(c[0]) * _world_size.x, float(c[1]) * _world_size.y) * k)
	_map.draw_colored_polygon(shape, LAND)
	for p in _world.get("places", []):
		if p.get("kind", "") == "isle":
			var c: Vector2 = r.position + Vector2(float(p["pos"][0]) * _world_size.x, float(p["pos"][1]) * _world_size.y) * k
			_map.draw_circle(c, 3.5, LAND)
	for p in _world.get("places", []):
		var at: Vector2 = r.position + Vector2(float(p["pos"][0]) * _world_size.x, float(p["pos"][1]) * _world_size.y) * k
		_map.draw_circle(at, 2.5 if p.get("open", false) else 1.8, OPEN_COLOR if p.get("open", false) else LOCKED_COLOR)
	var view := Rect2(r.position + _offset / _zoom * k, _map.size / _zoom * k).intersection(r)
	_map.draw_rect(view, Color(1, 1, 1, 0.9), false, 1.5)


func _isle_pt(p: Dictionary, d) -> Vector2:
	return _to_map([float(p["pos"][0]) + float(d[0]), float(p["pos"][1]) + float(d[1]) * _world_size.x / _world_size.y * 1.0])


static func _catmull(p0: Vector2, p1: Vector2, p2: Vector2, p3: Vector2, t: float) -> Vector2:
	var t2 := t * t
	var t3 := t2 * t
	return 0.5 * ((2.0 * p1) + (-p0 + p2) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2 + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3)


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
	var lines: Array[String] = []
	lines.append("[b]%s[/b]" % p["name"])
	lines.append(str(p.get("desc", "")))
	if p.get("open", false):
		if id == "verna" and RunState.in_dungeon:
			lines.append("[color=#66f2ff]ダンジョンの途中から続けられる[/color]")
		_enter_button.text = "%sに入る" % p["name"]
		_enter_button.disabled = false
	else:
		lines.append("[color=#bbbbbb]まだ行けない（名前は仮）[/color]")
		_enter_button.text = "まだ行けない"
		_enter_button.disabled = true
	_info.text = "\n".join(PackedStringArray(lines))
	_map.queue_redraw()
