extends Control
## 大陸マップ。町を押すと下に説明が出て、行ける町なら「入る」ボタンが出る。
## いま入れるのは港町ヴェルナだけで、入ると3つのダンジョンから行き先を選ぶ画面になる。
## 町と道は data/world.json。ほかの町の名前は仮で、まだ入れない。

signal enter_town(place_id: String)
signal show_status

const SEA := Color(0.12, 0.2, 0.3)
const LAND := Color(0.36, 0.42, 0.3)
const LAND_EDGE := Color(0.62, 0.6, 0.45)
const MOUNTAIN := Color(0.5, 0.5, 0.46)
const ROAD := Color(0.85, 0.78, 0.6, 0.55)
const OPEN_COLOR := Color(0.4, 0.95, 1.0)
const LOCKED_COLOR := Color(0.75, 0.75, 0.75)
## 大陸の形（地図の枠に対する割合）。手で置いた点を滑らかにつなぐ
const COAST := [
	[0.20, 0.12], [0.33, 0.05], [0.50, 0.07], [0.62, 0.04], [0.76, 0.10], [0.86, 0.22],
	[0.90, 0.38], [0.86, 0.50], [0.92, 0.62], [0.84, 0.74], [0.70, 0.78], [0.60, 0.88],
	[0.48, 0.86], [0.40, 0.92], [0.30, 0.84], [0.18, 0.80], [0.12, 0.66], [0.16, 0.54],
	[0.08, 0.42], [0.12, 0.28],
]
## 山（北に連なる）
const MOUNTAINS := [[0.30, 0.22], [0.36, 0.25], [0.44, 0.21], [0.52, 0.18], [0.24, 0.30], [0.58, 0.24]]

var _world: Dictionary = {}
var _selected := ""
var _map: Control
var _info: RichTextLabel
var _enter_button: Button


func _ready() -> void:
	_world = _load_world()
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
	title.text = "大陸マップ"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 24)
	root.add_child(title)
	var sub := Label.new()
	sub.text = "%s　町を押すと説明が出る" % str(_world.get("name", ""))
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 12)
	sub.modulate = Color(1, 1, 1, 0.6)
	root.add_child(sub)

	# 地図（海・陸・山・道・町を描く）
	_map = Control.new()
	_map.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_map.custom_minimum_size = Vector2(0, 360)
	_map.clip_contents = true
	_map.draw.connect(_draw_map)
	_map.resized.connect(_map.queue_redraw)
	_map.gui_input.connect(_on_map_input)
	root.add_child(_map)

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

	# 初めは入れる町（ヴェルナ）を選んでおく
	_select("verna")


func _load_world() -> Dictionary:
	var text := FileAccess.get_file_as_string("res://data/world.json")
	var parsed = JSON.parse_string(text)
	return parsed if parsed is Dictionary else {"places": [], "roads": []}


func _place(id: String) -> Dictionary:
	for p in _world.get("places", []):
		if p["id"] == id:
			return p
	return {}


## 地図の枠に対する割合 → 画面の位置
func _to_map(v) -> Vector2:
	return Vector2(float(v[0]) * _map.size.x, float(v[1]) * _map.size.y)


func _draw_map() -> void:
	var rect := Rect2(Vector2.ZERO, _map.size)
	_map.draw_rect(rect, SEA)
	# 波の線
	for i in 9:
		var y := _map.size.y * (0.08 + i * 0.11)
		for k in 4:
			var x := _map.size.x * (0.05 + k * 0.27 + (i % 2) * 0.12)
			_map.draw_arc(Vector2(x, y), 6.0, PI * 1.1, PI * 1.9, 6, Color(1, 1, 1, 0.08), 1.5)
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
	# 山
	for m in MOUNTAINS:
		var p: Vector2 = _to_map(m)
		var tri := PackedVector2Array([p + Vector2(-13, 9), p + Vector2(0, -12), p + Vector2(13, 9)])
		_map.draw_colored_polygon(tri, MOUNTAIN)
		_map.draw_colored_polygon(PackedVector2Array([p + Vector2(-4, -6), p + Vector2(0, -12), p + Vector2(4, -6)]), Color(0.92, 0.92, 0.95))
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


static func _catmull(p0: Vector2, p1: Vector2, p2: Vector2, p3: Vector2, t: float) -> Vector2:
	var t2 := t * t
	var t3 := t2 * t
	return 0.5 * ((2.0 * p1) + (-p0 + p2) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2 + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3)


## 地図を押したら、いちばん近い町を選ぶ（指で押しやすいよう、少し離れていても拾う）
func _on_map_input(event: InputEvent) -> void:
	var pressed := false
	var at := Vector2.ZERO
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		pressed = true
		at = event.position
	if not pressed:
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
