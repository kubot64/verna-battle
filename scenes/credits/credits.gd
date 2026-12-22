extends Control
## スタッフロール。ヴェルナとドルムの6つのダンジョンを初めて全部踏破したときに流す。
## 文字は data/credits.json。下から上へ流れ、画面を押しているあいだは速くなる。「スキップ」で飛ばせる。
## 最後に「おわり」を出し、押すと finished を出す（行き先選びへ戻る）。

signal finished

## 1秒に流れる量（画面の点）。押しているあいだは FAST_SCALE 倍
const SPEED := 46.0
const FAST_SCALE := 5.0

var _scroll: VBoxContainer
var _fast := false
var _done := false
var _end_label: Label
var _hint: Label


func _ready() -> void:
	set_process(false)
	# 画面の大きさが決まってから組み立てる（文字の幅と、下から流し始める位置に使う）
	await get_tree().process_frame
	_build()
	set_process(true)


func _build() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.06, 0.07, 0.09)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)

	var data: Dictionary = _read_credits()
	_scroll = VBoxContainer.new()
	_scroll.add_theme_constant_override("separation", 10)
	_scroll.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_scroll)

	_add_label(str(data.get("title", "")), 34, Color(1.0, 0.84, 0.3))
	_add_label(str(data.get("subtitle", "")), 15, Color(1, 1, 1, 0.75))
	_add_space(60)
	_add_record()
	for sec in data.get("sections", []):
		_add_space(36)
		_add_label(str(sec.get("role", "")), 14, Color(0.55, 0.85, 1.0))
		for n in sec.get("names", []):
			_add_label(str(n), 19, Color.WHITE)
	_add_space(80)
	_add_label(str(data.get("thanks", "")), 20, Color(0.6, 0.95, 0.7))
	_add_space(40)

	_scroll.reset_size()
	_scroll.size.x = size.x
	_scroll.position = Vector2(0, size.y)
	_scroll.queue_sort()

	_end_label = Label.new()
	_end_label.text = "おわり\n\n画面を押すと行き先選びへ"
	_end_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_end_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_end_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_end_label.add_theme_font_size_override("font_size", 24)
	_end_label.modulate.a = 0.0
	_end_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_end_label)

	_hint = Label.new()
	_hint.text = "押しているあいだ早送り"
	_hint.add_theme_font_size_override("font_size", 12)
	_hint.modulate = Color(1, 1, 1, 0.45)
	_hint.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	_hint.offset_left = 12
	_hint.offset_top = 12
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_hint)

	var skip := Button.new()
	skip.text = "スキップ"
	skip.flat = true
	skip.add_theme_font_size_override("font_size", 14)
	skip.modulate = Color(1, 1, 1, 0.6)
	skip.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	skip.offset_left = -96
	skip.offset_right = -8
	skip.offset_top = 6
	skip.pressed.connect(_finish_scroll)
	add_child(skip)

	Sfx.play("chime", 0.8)


func _read_credits() -> Dictionary:
	var f := FileAccess.open("res://data/credits.json", FileAccess.READ)
	if f == null:
		return {}
	var v = JSON.parse_string(f.get_as_text())
	return v if v is Dictionary else {}


func _add_label(text: String, font_size: int, color: Color) -> void:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size = Vector2(size.x - 40, 0)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_scroll.add_child(label)


func _add_space(height: float) -> void:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, height)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_scroll.add_child(c)


## この連戦の記録（ダンジョンごとの挑戦回数、閃いた技の数）
func _add_record() -> void:
	_add_label("この旅の記録", 14, Color(0.55, 0.85, 1.0))
	for g in GameData.data.dungeons:
		var tries: int = int(RunState.attempts.get(g.id, 0))
		var clears: int = int(RunState.clears.get(g.id, 0))
		_add_label("%s　挑戦 %d回・踏破 %d回" % [g.name, tries, clears], 15, Color.WHITE)
	var learned := 0
	for m in GameData.data.party:
		learned += RunState.progress.learned.get(m.id, []).size()
	_add_label("閃いた技　%d" % learned, 15, Color.WHITE)


func _gui_input(event: InputEvent) -> void:
	if _scroll == null:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if _done:
			if event.pressed:
				accept_event()
				finished.emit()
			return
		_fast = event.pressed
		accept_event()
	elif event is InputEventScreenTouch:
		if _done:
			return
		_fast = event.pressed


func _process(delta: float) -> void:
	if _done:
		return
	_scroll.position.y -= SPEED * delta * (FAST_SCALE if _fast else 1.0)
	if _scroll.position.y + _scroll.size.y < size.y * 0.35:
		_finish_scroll()


func _finish_scroll() -> void:
	if _done:
		return
	_done = true
	_hint.visible = false
	var tween := create_tween()
	tween.tween_property(_scroll, "modulate:a", 0.0, 0.5)
	tween.tween_property(_end_label, "modulate:a", 1.0, 0.6)
	Sfx.play("awaken")
