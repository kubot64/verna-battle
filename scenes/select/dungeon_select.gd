extends Control
## 行き先（ダンジョン）を選ぶ画面。ダンジョンごとに、難しさ（★）・雰囲気・ボス・これまでの記録を出す。
## 押すとそのダンジョンに入る。どのダンジョンも初めから選べる（★の少ない順がおすすめ）。

signal chosen(dungeon_id: String)
signal show_credits
## セーブしたダンジョンの途中から続ける
signal continue_run
## 記録を消して初めからにする（2回押したとき）
signal reset_save
## 3人のステータスを見る
signal show_status
## 島の地図に戻る
signal back_to_map
## 酒場（仲間の入れ替え）を開く。港町ヴェルナだけ
signal show_tavern

const CARD_HEIGHT := 166.0

## どの町の行き先か（world.json の場所のID）。main が置く
var town := "verna"


func _ready() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.13, 0.13, 0.15)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 14)
	add_child(margin)
	# 低い画面でも下まで見られるよう、指でなぞって上下に動かせるようにする。
	# 中身が短いときは画面の高さまで伸ばし、「記録を消す」と版をいちばん下に置く
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	scroll.scroll_hint_mode = ScrollContainer.SCROLL_HINT_MODE_TOP_AND_BOTTOM
	margin.add_theme_constant_override("margin_top", 30)
	margin.add_child(scroll)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 12)
	root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(root)
	scroll.resized.connect(func(): root.custom_minimum_size.y = scroll.size.y)

	var toggles := preload("res://scenes/common/sound_toggles.gd").new()
	toggles.position = Vector2(4, 0)
	add_child(toggles)

	# 右上: 3人のステータス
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

	# 見出し: 左に「島の地図へ」、まんなかに町の名前と「行き先を選ぶ」
	var head := HBoxContainer.new()
	root.add_child(head)
	var back := Button.new()
	back.text = "◀ 島の地図"
	back.add_theme_font_size_override("font_size", 14)
	back.custom_minimum_size = Vector2(0, 40)
	back.mouse_filter = Control.MOUSE_FILTER_PASS
	back.pressed.connect(func(): back_to_map.emit())
	head.add_child(back)
	var title := Label.new()
	title.text = _town_name()
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 22)
	head.add_child(title)
	# 左のボタンと釣り合わせて、町の名前をまんなかに置く
	var pad := Control.new()
	pad.custom_minimum_size = Vector2(96, 0)
	head.add_child(pad)
	var title2 := Label.new()
	title2.text = "行き先を選ぶ"
	title2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title2.add_theme_font_size_override("font_size", 16)
	root.add_child(title2)
	var sub := Label.new()
	sub.text = "閃いた技と伸びた能力は、どのダンジョンにも持ち越す。\n★の少ない所から挑むのがおすすめ。"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sub.add_theme_font_size_override("font_size", 13)
	sub.modulate = Color(1, 1, 1, 0.7)
	root.add_child(sub)

	# 港町ヴェルナには酒場（出撃する3人の入れ替え）
	if town == "verna":
		root.add_child(_tavern_button())

	# ダンジョンの途中でセーブしてあれば、つづきから
	if RunState.in_dungeon and RunState.dungeon.dungeon.town == town:
		root.add_child(_continue_button())

	for g in GameData.data.dungeons:
		if g.town == town:
			root.add_child(_card(g))

	# 一度スタッフロールを見たら、もう一度見られるようにする
	if RunState.credits_seen:
		var again := Button.new()
		again.text = "スタッフロールをもう一度見る"
		again.flat = true
		again.mouse_filter = Control.MOUSE_FILTER_PASS
		again.add_theme_font_size_override("font_size", 14)
		again.pressed.connect(func(): show_credits.emit())
		root.add_child(again)

	# いちばん下: 記録を消すボタン（2回押すと消える）と版
	var bottom := HBoxContainer.new()
	bottom.size_flags_vertical = Control.SIZE_EXPAND_FILL
	bottom.alignment = BoxContainer.ALIGNMENT_END
	root.add_child(bottom)
	var reset := Button.new()
	reset.flat = true
	reset.mouse_filter = Control.MOUSE_FILTER_PASS
	reset.text = "記録を消す"
	reset.add_theme_font_size_override("font_size", 12)
	reset.modulate = Color(1, 1, 1, 0.5)
	reset.size_flags_vertical = Control.SIZE_SHRINK_END
	reset.pressed.connect(func():
		if reset.text == "記録を消す":
			reset.text = "本当に消す？（もう一度押す）"
			reset.modulate = Color(1.0, 0.55, 0.45, 1.0)
		else:
			reset_save.emit())
	bottom.add_child(reset)
	var version := Label.new()
	version.text = "自動でセーブ　版 %s" % GameData.build_id
	version.add_theme_font_size_override("font_size", 11)
	version.modulate = Color(1, 1, 1, 0.45)
	version.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	version.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	version.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	version.size_flags_vertical = Control.SIZE_SHRINK_END
	bottom.add_child(version)


## 酒場へ。ダンジョンの途中は入れ替えられない。新しい仲間が来ていれば知らせる
func _tavern_button() -> Button:
	var button := Button.new()
	button.custom_minimum_size = Vector2(0, 54)
	button.mouse_filter = Control.MOUSE_FILTER_PASS
	var names: Array[String] = []
	for member_id in RunState.progress.lineup:
		for d in GameData.data.party:
			if d.id == member_id:
				names.append(d.name)
	var fresh: int = RunState.new_member_count()
	var line := "酒場「潮風亭」　仲間を入れ替える"
	if fresh > 0:
		line += "（新しい仲間 %d人）" % fresh
	button.text = "%s\nいまの3人: %s" % [line, "・".join(PackedStringArray(names))]
	button.add_theme_font_size_override("font_size", 14)
	if fresh > 0:
		button.add_theme_color_override("font_color", Color(1.0, 0.84, 0.3))
	if RunState.in_dungeon:
		button.disabled = true
		button.text = "酒場「潮風亭」（ダンジョンの途中は入れ替えられない）\nいまの3人: %s" % "・".join(PackedStringArray(names))
	button.pressed.connect(func(): show_tavern.emit())
	return button


## つづきから。ダンジョンの名前と、何戦目からかを出す
func _continue_button() -> Button:
	var run = RunState.dungeon
	var button := Button.new()
	button.custom_minimum_size = Vector2(0, 64)
	button.mouse_filter = Control.MOUSE_FILTER_PASS
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.2, 0.32, 0.36)
	style.set_corner_radius_all(10)
	style.set_border_width_all(2)
	style.border_color = Color(0.4, 0.95, 1.0)
	button.add_theme_stylebox_override("normal", style)
	var hover := style.duplicate()
	hover.bg_color = Color(0.26, 0.4, 0.45)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", hover)
	button.pressed.connect(func():
		Sfx.play("heal_cast")
		continue_run.emit())
	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 2)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(box)
	var head := _label("つづきから　%s %d / %d 戦目" % [run.dungeon.name, run.floor_index + 1, run.floor_count()], 18, Color(0.4, 0.95, 1.0))
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(head)
	var note := _label("ほかの行き先を選ぶと、いまの挑戦はやめになる", 11, Color(1, 1, 1, 0.6))
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(note)
	return button


## ダンジョン1つぶんの札。押すとそのダンジョンに入る
func _card(g) -> Button:
	var button := Button.new()
	button.custom_minimum_size = Vector2(0, CARD_HEIGHT)
	button.mouse_filter = Control.MOUSE_FILTER_PASS
	var style := StyleBoxFlat.new()
	style.bg_color = g.bg.lightened(0.08)
	style.set_corner_radius_all(10)
	style.set_border_width_all(2)
	style.border_color = g.bg.lightened(0.35)
	button.add_theme_stylebox_override("normal", style)
	var hover := style.duplicate()
	hover.bg_color = g.bg.lightened(0.16)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", hover)
	button.pressed.connect(func():
		Sfx.play("heal_cast")
		chosen.emit(g.id))

	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.offset_left = 14
	box.offset_right = -14
	box.offset_top = 10
	box.offset_bottom = -10
	box.add_theme_constant_override("separation", 4)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(box)

	var head := HBoxContainer.new()
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(head)
	head.add_child(_label(g.name, 20, Color.WHITE, true))
	var stars := _label("★".repeat(g.stars) + "☆".repeat(maxi(3 - g.stars, 0)), 16 if g.stars <= 3 else 13, Color(1.0, 0.84, 0.3))
	stars.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	stars.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(stars)

	var desc := _label(g.desc, 13, Color(1, 1, 1, 0.85))
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(desc)
	box.add_child(_label("ボス: %s　全%d戦" % [_boss_name(g), g.floors.size()], 13, Color(1.0, 0.62, 0.2)))
	box.add_child(_label(_record(g), 12, Color(0.6, 0.95, 0.7)))
	box.add_child(_label(_learn_text(g), 12, Color(1.0, 0.84, 0.3)))
	return button


## 町の名前（world.json から）
func _town_name() -> String:
	var parsed = JSON.parse_string(FileAccess.get_file_as_string("res://data/world.json"))
	if parsed is Dictionary:
		for p in parsed.get("places", []):
			if p.get("id", "") == town:
				return str(p.get("name", town))
	return town


func _label(text: String, font_size: int, color: Color, _bold: bool = false) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


func _boss_name(g) -> String:
	var last: Array = g.floors[g.floors.size() - 1]
	var enc = GameData.data.find_encounter(last[0])
	return enc.name if enc != null else "?"


## このダンジョンで閃ける技の数と、もう覚えた数
func _learn_text(g) -> String:
	var targets: Dictionary = {}
	for v in GameData.data.derivations:
		if v.dungeons.has(g.id):
			targets[v.to] = v.family
	var learned := 0
	for skill_id in targets:
		for m in RunState.roster():
			if m.weapon_family == targets[skill_id] and RunState.progress.learned.get(m.id, []).has(skill_id):
				learned += 1
	# 数えるのは、この地だけで閃く剣・拳・銃の技。術の派生技はどの地でも閃くので数に入れない
	return "★ この地で閃く剣・拳・銃の技: %d / %d 覚えた（術の技はどこでも閃く）" % [learned, targets.size()]


func _record(g) -> String:
	var clears: int = int(RunState.clears.get(g.id, 0))
	var tries: int = int(RunState.attempts.get(g.id, 0))
	if tries == 0:
		return "まだ挑んでいない"
	if clears > 0:
		return "踏破 %d回（挑戦 %d回）。次は敵が強くなっている" % [clears, tries]
	return "挑戦 %d回。いちばん奥は %d / %d 戦目" % [tries, int(RunState.best_floor.get(g.id, 0)), g.floors.size()]
