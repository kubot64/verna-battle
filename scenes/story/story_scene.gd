extends Control
## 短い会話の場面（data/stories.json）。画面を押すと次の台詞、最後まで行くか「とばす」で終わる。
## 話す人の顔は portrait.gd で描く（仲間の id のほか、foreman: ドルムの親方）。

signal finished

const Portrait = preload("res://scenes/common/portrait.gd")
const PAPER := Color(0.93, 0.86, 0.68)

var story_id := ""
var _lines: Array = []
var _index := -1
var _portrait: Control
var _name: Label
var _text: Label
var _more: Label
## 場面に出る人の大きな顔（who -> 顔）。話している人を明るく、ほかを暗くする
var _stage: Dictionary = {}


func _ready() -> void:
	var parsed = JSON.parse_string(FileAccess.get_file_as_string("res://data/stories.json"))
	var story: Dictionary = parsed.get(story_id, {}) if parsed is Dictionary else {}
	_lines = story.get("lines", [])
	var bg := ColorRect.new()
	bg.color = Color(0.1, 0.09, 0.08)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 18)
	margin.add_theme_constant_override("margin_top", 60)
	margin.add_theme_constant_override("margin_bottom", 40)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(margin)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 16)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(root)
	var title := Label.new()
	title.text = str(story.get("title", ""))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", PAPER)
	root.add_child(title)
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(spacer)
	# 場面に出る人を並べる
	var stage := HBoxContainer.new()
	stage.alignment = BoxContainer.ALIGNMENT_CENTER
	stage.add_theme_constant_override("separation", 48)
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(stage)
	for line in _lines:
		var who := str(line.get("who", ""))
		if who == "" or _stage.has(who):
			continue
		var face := Portrait.new()
		face.custom_minimum_size = Vector2(112, 112)
		face.member_id = who
		stage.add_child(face)
		_stage[who] = face
	var spacer2 := Control.new()
	spacer2.size_flags_vertical = Control.SIZE_EXPAND_FILL
	spacer2.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(spacer2)

	# 台詞の枠: 左に顔、右に名前と台詞
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0, 0, 0, 0.45)
	style.border_color = PAPER.darkened(0.3)
	style.set_border_width_all(2)
	style.set_corner_radius_all(10)
	for side in [SIDE_LEFT, SIDE_RIGHT, SIDE_TOP, SIDE_BOTTOM]:
		style.set_content_margin(side, 14)
	panel.add_theme_stylebox_override("panel", style)
	panel.custom_minimum_size = Vector2(0, 170)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(panel)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(row)
	_portrait = Portrait.new()
	_portrait.custom_minimum_size = Vector2(64, 64)
	_portrait.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	row.add_child(_portrait)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(col)
	_name = Label.new()
	_name.add_theme_font_size_override("font_size", 16)
	_name.add_theme_color_override("font_color", PAPER)
	col.add_child(_name)
	_text = Label.new()
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.add_theme_font_size_override("font_size", 17)
	_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_child(_text)
	_more = Label.new()
	_more.text = "▼"
	_more.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_more.add_theme_color_override("font_color", PAPER)
	root.add_child(_more)

	var skip := Button.new()
	skip.text = "とばす"
	skip.flat = true
	skip.add_theme_font_size_override("font_size", 14)
	skip.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	skip.offset_left = -90
	skip.offset_right = -8
	skip.offset_top = 6
	skip.offset_bottom = 44
	skip.pressed.connect(func(): finished.emit())
	add_child(skip)
	_next()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		_next()
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_SPACE, KEY_ENTER]:
		_next()


func _next() -> void:
	_index += 1
	if _index >= _lines.size():
		finished.emit()
		return
	var line: Dictionary = _lines[_index]
	var who := str(line.get("who", ""))
	_portrait.visible = who != ""
	_portrait.member_id = who
	_name.text = _speaker_name(who)
	_name.visible = who != ""
	_text.text = str(line.get("text", ""))
	_text.add_theme_color_override("font_color", Color.WHITE if who != "" else Color(1, 1, 1, 0.75))
	_more.text = "▼" if _index < _lines.size() - 1 else "おわり"
	for k in _stage:
		var on: bool = k == who
		_stage[k].modulate = Color.WHITE if on or who == "" else Color(0.45, 0.45, 0.45)
		_stage[k].scale = Vector2.ONE
		if on:
			_stage[k].pivot_offset = _stage[k].size / 2.0
			create_tween().tween_property(_stage[k], "scale", Vector2.ONE, 0.18).from(Vector2(1.08, 1.08))
	Sfx.play("swing", 1.6, -14.0)


func _speaker_name(who: String) -> String:
	if who == "foreman":
		return "親方"
	for m in GameData.data.party:
		if m.id == who:
			return m.name
	return ""
