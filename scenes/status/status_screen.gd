extends Control
## 仲間のステータス画面（出撃の3人と、酒場の控え）。行き先を選ぶ画面から開く。
## 能力値（初めの値＋戦闘後の成長）、気力、覚えた技と熟練（使った回数）、得意な連携を出す。

signal closed

const FAMILY_NAMES := {"sword": "剣", "martial": "拳", "gun": "銃", "spear": "槍", "dagger": "短刀", "earth": "地の術", "water": "水の術", "fire": "火の術", "wind": "風の術"}
const CHAIN_NAMES := {"starter": "始動", "relay": "中継", "finisher": "締め", "none": ""}
const ACCENT := Color(0.55, 0.85, 1.0)
const GROW := Color(0.55, 1.0, 0.55)
const KEY_STEP := 80.0
## 連携を出す数（多いと長くなりすぎる）
const COMBO_ROWS := 8
const Resonance = preload("res://scripts/core/resonance.gd")

var _scroll: ScrollContainer


func _ready() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.13, 0.13, 0.15)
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
	var title := _label("ステータス", 22, Color.WHITE)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	var back := Button.new()
	back.text = "戻る"
	back.custom_minimum_size = Vector2(96, 44)
	back.add_theme_font_size_override("font_size", 18)
	back.pressed.connect(func(): closed.emit())
	head.add_child(back)

	# 指でなぞる・ホイール・キーで縦に動かす。中の札は入力を素通しにして、
	# なぞりやホイールがこの ScrollContainer まで届くようにする。
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	outer.add_child(scroll)
	_scroll = scroll
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 10)
	scroll.add_child(list)

	# 出撃する3人を先に、そのあと酒場の控え
	var roster: Array = RunState.roster()
	var lineup: Array = []
	for member_id in RunState.progress.lineup:
		for d in roster:
			if d.id == member_id:
				lineup.append(d)
	for m in lineup:
		list.add_child(_member_panel(m))
	list.add_child(_combo_panel())
	var reserves: Array = roster.filter(func(d): return not lineup.has(d))
	if not reserves.is_empty():
		list.add_child(_label("酒場の控え（戦闘に出ないと育たない）", 15, Color(0.93, 0.86, 0.68)))
		for m in reserves:
			list.add_child(_member_panel(m))


## キーボード・ゲームパッドの上下で動かす
func _input(event: InputEvent) -> void:
	if _scroll == null or not is_visible_in_tree():
		return
	var step := 0.0
	if event.is_action_pressed("ui_down", true):
		step = KEY_STEP
	elif event.is_action_pressed("ui_up", true):
		step = -KEY_STEP
	elif event.is_action_pressed("ui_page_down", true):
		step = _scroll.size.y * 0.8
	elif event.is_action_pressed("ui_page_up", true):
		step = -_scroll.size.y * 0.8
	if step != 0.0:
		_scroll.scroll_vertical += int(step)
		get_viewport().set_input_as_handled()


## 1人ぶんの札
func _member_panel(m) -> PanelContainer:
	var progress = RunState.progress
	var panel := _panel(m.color)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 3)
	panel.add_child(box)

	var top := HBoxContainer.new()
	box.add_child(top)
	top.add_theme_constant_override("separation", 10)
	var name_label := _label(m.name, 20, m.color.lightened(0.25))
	top.add_child(name_label)
	if m.title != "":
		var title_label := _label(m.title, 14, Color(1, 1, 1, 0.85))
		title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		title_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		title_label.size_flags_vertical = Control.SIZE_SHRINK_END
		top.add_child(title_label)
	else:
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# 武器・術は名前の下の段に出す（横に並べると、細い画面で札の幅が画面からはみ出す）
	var weapon_text := "術: %s（杖や扇の攻撃力 %d）" % [FAMILY_NAMES.get(m.weapon_family, "?"), m.weapon_atk] if m.element != "" else "武器: %s（攻撃力 %d）" % [FAMILY_NAMES.get(m.weapon_family, "?"), m.weapon_atk]
	var weapon := _label(weapon_text, 13, Color(1, 1, 1, 0.75))
	weapon.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(weapon)
	if m.profile != "":
		var prof := _label(m.profile, 12, Color(1, 1, 1, 0.6))
		prof.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		box.add_child(prof)

	# 能力値。伸びたぶんは緑で「（+3）」と出す
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 18)
	grid.add_theme_constant_override("v_separation", 2)
	box.add_child(grid)
	var max_hp: int = m.max_hp + progress.get_bonus(m.id, "max_hp")
	var hp_text := "%d" % max_hp
	if RunState.in_dungeon and progress.carry_hp.has(m.id):
		hp_text = "%d / %d" % [mini(int(progress.carry_hp[m.id]), max_hp), max_hp]
	grid.add_child(_stat("HP", hp_text, progress.get_bonus(m.id, "max_hp")))
	grid.add_child(_stat("気力", "%d" % m.max_ki, 0))
	grid.add_child(_stat("腕力", "%d" % (m.strength + progress.get_bonus(m.id, "strength")), progress.get_bonus(m.id, "strength")))
	grid.add_child(_stat("素早さ", "%d" % (m.agility + progress.get_bonus(m.id, "agility")), progress.get_bonus(m.id, "agility")))
	grid.add_child(_stat("守り", "%d" % (m.defense + progress.get_bonus(m.id, "defense")), progress.get_bonus(m.id, "defense")))

	# 技。覚えた順に、威力・気力・型・熟練
	box.add_child(_label("技", 14, ACCENT))
	for skill_id in progress.skills_for(m.id, m.skills):
		var skill = GameData.data.skills.get(skill_id)
		if skill == null:
			continue
		var skill_name: String = skill.name
		if skill_id == "attack":
			skill_name = str(GameData.data.rules.get("attack_names", {}).get(m.weapon_family, skill.name))
		var detail: String
		if not skill.defend.is_empty():
			detail = "守り　気力+%d" % int(skill.defend.get("ki", 0)) if skill.cost == 0 else "守り　気力%d" % skill.cost
		elif skill.target == "ally":
			detail = "回復　気力%d" % skill.cost
		elif skill.target == "party":
			detail = ("全員回復" if skill.heal > 0 else "全員の補助") + "　気力%d" % skill.cost
		elif skill.element != "":
			detail = "%s 威力%d　気力%d　%s" % [str(GameData.data.rules.get("element_names", {}).get(skill.element, "")), skill.power, skill.cost, "全体" if skill.target == "all" else CHAIN_NAMES.get(skill.chain, "")]
		elif skill_id == "attack":
			detail = "威力%d　気力+%d" % [skill.power, int(GameData.data.rules.get("ki_gain_on_attack", 1))]
		else:
			detail = "威力%s　気力%d　%s" % [str(skill.power) + ("×%d" % skill.hits if skill.hits > 1 else ""), skill.cost, CHAIN_NAMES.get(skill.chain, "")]
		var row := HBoxContainer.new()
		box.add_child(row)
		var n := _label(skill_name, 14, Color.WHITE)
		n.custom_minimum_size = Vector2(118, 0)
		n.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		row.add_child(n)
		var d := _label(detail, 12, Color(1, 1, 1, 0.7))
		d.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		# 長い説明は折り返して、札の幅を画面の幅におさめる
		d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		row.add_child(d)
		row.add_child(_label("熟練 %d" % progress.get_mastery(m.id, skill_id), 12, Color(1, 1, 1, 0.7)))
	return panel


## 得意な連携。決めた回数の多い順に、出撃の3人が使える技の組み合わせだけ出す。確率や回数は出さない
func _combo_panel() -> PanelContainer:
	var panel := _panel(ACCENT)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 3)
	panel.add_child(box)
	var head := _label("連携（同じ組み合わせで決めるほど出やすい）", 13, ACCENT)
	head.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(head)
	var progress = RunState.progress
	var skills: Dictionary = GameData.data.skills
	var known: Array = []
	for d in GameData.data.party:
		if progress.lineup.has(d.id):
			known.append_array(progress.skills_for(d.id, d.skills))
	var groups := {"best": [], "used": []}
	for key in progress.combos:
		var ids: PackedStringArray = str(key).split(">")
		var stage := Resonance.combo_stage(progress.combos[key], GameData.data.rules)
		if stage != "" and known.has(ids[0]) and known.has(ids[1]):
			groups[stage].append({"text": "%s → %s" % [skills[ids[0]].name, skills[ids[1]].name], "n": progress.combos[key]})
	var left := COMBO_ROWS
	for spec in [["best", "得意な連携", Color.WHITE], ["used", "なじんできた連携", Color(1, 1, 1, 0.7)]]:
		var list: Array = groups[spec[0]]
		list.sort_custom(func(a, b): return a["n"] > b["n"])
		list = list.slice(0, left)
		left -= list.size()
		if list.is_empty():
			continue
		box.add_child(_label(spec[1], 12, Color(1, 1, 1, 0.55)))
		for item in list:
			box.add_child(_label("　" + item["text"], 14, spec[2]))
	if left == COMBO_ROWS:
		box.add_child(_label("まだない", 14, Color(1, 1, 1, 0.7)))
	return panel


func _stat(stat_name: String, value: String, grown: int) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.custom_minimum_size = Vector2(150, 0)
	var n := _label(stat_name, 14, Color(1, 1, 1, 0.65))
	n.custom_minimum_size = Vector2(56, 0)
	row.add_child(n)
	row.add_child(_label(value, 16, Color.WHITE))
	if grown > 0:
		row.add_child(_label("（+%d）" % grown, 12, GROW))
	return row


func _panel(color: Color) -> PanelContainer:
	var panel := PanelContainer.new()
	# PanelContainer は初めから入力を止めるので、素通しにしてスクロールを効かせる
	panel.mouse_filter = Control.MOUSE_FILTER_PASS
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.18, 0.18, 0.21)
	style.set_corner_radius_all(10)
	style.set_border_width_all(2)
	style.border_color = color.darkened(0.2)
	style.content_margin_left = 12
	style.content_margin_right = 12
	style.content_margin_top = 8
	style.content_margin_bottom = 10
	panel.add_theme_stylebox_override("panel", style)
	return panel


func _label(text: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label
