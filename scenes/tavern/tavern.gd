extends Control
## 港町ヴェルナの酒場「潮風亭」。出撃する3人をここで入れ替える。
## 出撃の札を押すと控えに回り、控えの札を押すと出撃に加わる。3人そろえると戻れる。
## 戦闘に出た仲間だけが育つ（控えは育たない）。新しく来た仲間は、来た時の出撃メンバーの成長に合わせて加わる。

signal closed

const Portrait = preload("res://scenes/common/portrait.gd")
const PAPER := Color(0.93, 0.86, 0.68)
const ACCENT := Color(0.4, 0.95, 1.0)
const ELEMENT_COLORS := {"earth": Color(0.85, 0.65, 0.35), "water": Color(0.45, 0.75, 1.0), "fire": Color(1.0, 0.5, 0.35), "wind": Color(0.5, 0.95, 0.6)}
const FAMILY_NAMES := {"sword": "剣", "martial": "拳", "gun": "銃", "earth": "地の術", "water": "水の術", "fire": "火の術", "wind": "風の術"}

var _lineup: Array = []
## 出撃が3人そろっているときに先に押した控えの仲間。次に押した出撃の仲間と入れ替える
var _pick := ""
var _list: VBoxContainer
var _note: Label
var _done: Button
var _back: Button


func _ready() -> void:
	_lineup = RunState.progress.lineup.duplicate()
	var bg := ColorRect.new()
	bg.color = Color(0.14, 0.11, 0.09)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)

	var outer := VBoxContainer.new()
	outer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	outer.offset_left = 12
	outer.offset_right = -12
	outer.offset_top = 10
	outer.offset_bottom = -10
	outer.add_theme_constant_override("separation", 8)
	add_child(outer)

	var head := HBoxContainer.new()
	outer.add_child(head)
	_back = Button.new()
	_back.text = "◀ 戻る"
	_back.custom_minimum_size = Vector2(90, 42)
	_back.add_theme_font_size_override("font_size", 15)
	_back.pressed.connect(_close)
	head.add_child(_back)
	var title := Label.new()
	title.text = "酒場「潮風亭」"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 21)
	title.add_theme_color_override("font_color", PAPER)
	head.add_child(title)
	var pad := Control.new()
	pad.custom_minimum_size = Vector2(90, 0)
	head.add_child(pad)

	_note = Label.new()
	_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_note.add_theme_font_size_override("font_size", 13)
	outer.add_child(_note)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	scroll.scroll_hint_mode = ScrollContainer.SCROLL_HINT_MODE_TOP_AND_BOTTOM
	outer.add_child(scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 8)
	scroll.add_child(_list)

	_done = Button.new()
	_done.custom_minimum_size = Vector2(0, 52)
	_done.add_theme_font_size_override("font_size", 18)
	_done.pressed.connect(_close)
	outer.add_child(_done)

	# 酒場に来た仲間は、もう会ったことにする
	for d in RunState.roster():
		if not RunState.seen_members.has(d.id):
			RunState.seen_members.append(d.id)
	_rebuild()


func _rebuild() -> void:
	for c in _list.get_children():
		c.queue_free()
	var roster: Array = RunState.roster()
	_list.add_child(_section("出撃する仲間（%d / 3）" % _lineup.size()))
	for member_id in _lineup:
		for d in roster:
			if d.id == member_id:
				_list.add_child(_card(d, true))
	var waiting: Array = roster.filter(func(d): return not _lineup.has(d.id))
	_list.add_child(_section("酒場で待つ仲間"))
	if waiting.is_empty():
		_list.add_child(_small("いまは誰もいない"))
	for d in waiting:
		_list.add_child(_card(d, false))
	var later: Array = GameData.data.party.filter(func(d): return not RunState.has_joined(d))
	if not later.is_empty():
		_list.add_child(_section("まだ来ていない仲間"))
		for d in later:
			_list.add_child(_small("？？？（%s）　%s" % [d.title, RunState.join_hint(d)]))
	var ready := _lineup.size() == 3
	_done.text = "この3人で出かける" if ready else "出撃する仲間をあと%d人選ぶ" % (3 - _lineup.size())
	_done.disabled = not ready
	_back.disabled = not ready
	if _pick != "":
		var pick_name := ""
		for d in roster:
			if d.id == _pick:
				pick_name = d.name
		_note.text = "%s と入れ替える、出撃の仲間を押す（もう一度押すとやめる）" % pick_name
		_note.add_theme_color_override("font_color", Color(1.0, 0.85, 0.45))
	else:
		_note.text = "札を押すと、出撃と控えを入れ替える。戦闘に出た仲間だけが育つ。"
		_note.add_theme_color_override("font_color", Color(1, 1, 1, 0.7))


func _section(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 15)
	label.add_theme_color_override("font_color", PAPER)
	return label


func _small(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", 12)
	label.add_theme_color_override("font_color", Color(1, 1, 1, 0.55))
	return label


## 1人ぶんの札。押すと出撃と控えを入れ替える
func _card(d, in_lineup: bool) -> Button:
	var button := Button.new()
	button.custom_minimum_size = Vector2(0, 84)
	button.mouse_filter = Control.MOUSE_FILTER_PASS
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.22, 0.2, 0.17) if in_lineup else Color(0.17, 0.16, 0.15)
	style.set_corner_radius_all(10)
	style.set_border_width_all(2)
	style.border_color = ACCENT if in_lineup else Color(0.4, 0.36, 0.3)
	if d.id == _pick:
		# 入れ替えるために選んでいる控えの仲間
		style.border_color = Color(1.0, 0.85, 0.45)
		style.set_border_width_all(3)
	button.add_theme_stylebox_override("normal", style)
	var hover := style.duplicate()
	hover.bg_color = style.bg_color.lightened(0.08)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", hover)
	button.pressed.connect(_toggle.bind(d.id))
	var row := HBoxContainer.new()
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 10
	row.offset_right = -10
	row.add_theme_constant_override("separation", 10)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(row)
	var face := Portrait.new()
	face.member_id = d.id
	face.custom_minimum_size = Vector2(56, 56)
	face.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(face)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 1)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(col)
	var name := Label.new()
	name.text = "%s　%s" % [d.name, d.title]
	name.add_theme_font_size_override("font_size", 16)
	col.add_child(name)
	var kind := Label.new()
	kind.text = FAMILY_NAMES.get(d.weapon_family, d.weapon_family)
	kind.add_theme_font_size_override("font_size", 12)
	kind.add_theme_color_override("font_color", ELEMENT_COLORS.get(d.element, Color(0.8, 0.8, 0.8)))
	col.add_child(kind)
	var p = RunState.progress
	var stats := Label.new()
	stats.text = "HP %d　腕力 %d　素早さ %d　守り %d　技 %d" % [
		d.max_hp + p.get_bonus(d.id, "max_hp"), d.strength + p.get_bonus(d.id, "strength"),
		d.agility + p.get_bonus(d.id, "agility"), d.defense + p.get_bonus(d.id, "defense"),
		p.skills_for(d.id, d.skills).filter(func(s): return s != "attack" and s != "guard").size()]
	stats.add_theme_font_size_override("font_size", 12)
	stats.add_theme_color_override("font_color", Color(1, 1, 1, 0.75))
	col.add_child(stats)
	var tag := Label.new()
	tag.text = "出撃" if in_lineup else ("選んだ" if d.id == _pick else "控え")
	tag.add_theme_font_size_override("font_size", 13)
	tag.add_theme_color_override("font_color", ACCENT if in_lineup else Color(1, 1, 1, 0.5))
	tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(tag)
	return button


func _toggle(member_id: String) -> void:
	if _lineup.has(member_id):
		if _pick != "":
			# 先に選んだ控えの仲間と、同じ場所で入れ替える
			_lineup[_lineup.find(member_id)] = _pick
			_pick = ""
			Sfx.play("heal_cast", 1.2, -6.0)
		else:
			_lineup.erase(member_id)
			Sfx.play("swing", 1.3, -8.0)
	elif _lineup.size() < 3:
		_lineup.append(member_id)
		_pick = ""
		Sfx.play("heal_cast", 1.2, -6.0)
	else:
		# 出撃が3人そろっているときは、控えを先に押してから、入れ替える出撃の仲間を押す
		_pick = "" if _pick == member_id else member_id
		Sfx.play("swing", 1.5, -10.0)
	_rebuild()


func _close() -> void:
	if _lineup.size() != 3:
		return
	RunState.progress.lineup = _lineup.duplicate()
	RunState.save_game()
	closed.emit()
