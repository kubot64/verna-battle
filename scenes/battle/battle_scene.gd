extends Control
## 戦闘画面。計算は BattleState に任せ、出来事の列を1つずつ表示するだけ。
## 敵と味方は図形（UnitView）で描き、攻撃・閃き・共鳴に小さな動きを付ける。

signal battle_finished(won: bool)

const BattleState = preload("res://scripts/core/battle_state.gd")
const UnitView = preload("res://scenes/battle/unit_view.gd")

## 出来事ごとの間（秒）
const DELAYS := {
	"turn_start": 0.25,
	"action": 0.3,
	"damage": 0.45,
	"down": 0.35,
	"awaken": 1.6,
	"resonance": 1.2,
	"battle_end": 0.4,
	"ki_regen": 0.0,
}
const AWAKEN_COLOR := Color(1.0, 0.84, 0.3)
const RESONANCE_COLOR := Color(0.4, 0.95, 1.0)
## ボタンの最小の大きさ（画面の基準は幅400）
const BUTTON_MIN_SIZE := Vector2(110, 56)
## 共鳴の型の説明
const CHAIN_TEXT := {
	"starter": "始動（共鳴の最初になる）",
	"relay": "中継（前にも後ろにもつながる）",
	"finisher": "締め（共鳴の最後になる）",
	"none": "なし（共鳴しない）",
}
const INFO_COLOR := Color(0.55, 0.85, 1.0)

var battle: BattleState

var _views: Dictionary = {}   # uid -> UnitView
var _commands: Array = []
var _member_index: int = -1
var _pending_skill: String = ""

var _enemy_row: HBoxContainer
var _party_row: HBoxContainer
var _prompt: Label
var _info: RichTextLabel
var _command_box: HFlowContainer
var _log: RichTextLabel
var _banner: Label


func start(encounter_id: String) -> void:
	battle = BattleState.new(GameData.data, RunState.rng, RunState.progress)
	battle.setup(encounter_id)
	_build_ui()
	_log_line("%s が現れた" % battle.encounter_name)
	_begin_command_input()


# --- 画面づくり ---------------------------------------------------------

func _build_ui() -> void:
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 12)
	add_child(margin)

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 10)
	margin.add_child(root)

	# スマホの縦画面に合わせ、敵を上、味方を下に並べる
	var field := VBoxContainer.new()
	field.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(field)

	# ダメージの数字が画面の上にはみ出さないよう、敵の上を少し空ける
	var top_space := Control.new()
	top_space.custom_minimum_size = Vector2(0, 28)
	field.add_child(top_space)
	_enemy_row = _make_row()
	field.add_child(_enemy_row)
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	spacer.custom_minimum_size = Vector2(0, 24)
	field.add_child(spacer)
	_party_row = _make_row()
	field.add_child(_party_row)

	_prompt = Label.new()
	_prompt.add_theme_font_size_override("font_size", 18)
	_prompt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(_prompt)

	# 技の説明（技を選ぶとき、狙う敵を選ぶときに出す）
	var info_panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0, 0, 0, 0.35)
	style.set_corner_radius_all(8)
	style.content_margin_left = 12
	style.content_margin_right = 12
	style.content_margin_top = 8
	style.content_margin_bottom = 8
	info_panel.add_theme_stylebox_override("panel", style)
	root.add_child(info_panel)
	_info = RichTextLabel.new()
	_info.bbcode_enabled = true
	_info.fit_content = true
	_info.scroll_active = false
	_info.add_theme_font_size_override("normal_font_size", 15)
	_info.add_theme_font_size_override("bold_font_size", 16)
	info_panel.add_child(_info)

	_command_box = HFlowContainer.new()
	_command_box.alignment = FlowContainer.ALIGNMENT_CENTER
	_command_box.add_theme_constant_override("h_separation", 8)
	_command_box.add_theme_constant_override("v_separation", 8)
	_command_box.custom_minimum_size = Vector2(0, BUTTON_MIN_SIZE.y)
	root.add_child(_command_box)

	_log = RichTextLabel.new()
	_log.custom_minimum_size = Vector2(0, 130)
	_log.scroll_following = true
	_log.bbcode_enabled = true
	_log.add_theme_font_size_override("normal_font_size", 14)
	root.add_child(_log)

	# 閃き・共鳴のときに画面の真ん中に大きく出す表示
	_banner = Label.new()
	_banner.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_banner.offset_bottom = -240
	_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner.add_theme_font_size_override("font_size", 34)
	_banner.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	_banner.add_theme_constant_override("outline_size", 10)
	_banner.visible = false
	add_child(_banner)

	_views.clear()
	for unit in battle.enemies:
		_add_view(unit, _enemy_row)
	for unit in battle.party:
		_add_view(unit, _party_row)


func _make_row() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 4)
	return row


func _add_view(unit, row: HBoxContainer) -> void:
	var view := UnitView.new()
	view.setup(unit)
	row.add_child(view)
	_views[unit.uid] = view


func _add_button(text: String, on_pressed: Callable, font_size: int = 18, enabled: bool = true) -> void:
	var button := Button.new()
	button.text = text
	# 指で押しやすい大きさにする（高さ48以上）
	button.custom_minimum_size = BUTTON_MIN_SIZE
	button.add_theme_font_size_override("font_size", font_size)
	button.disabled = not enabled
	button.pressed.connect(on_pressed)
	_command_box.add_child(button)


func _set_info(bbcode: String) -> void:
	_info.text = bbcode
	_info.get_parent().visible = not bbcode.is_empty()


func _clear_buttons() -> void:
	for child in _command_box.get_children():
		child.queue_free()


func _log_line(text: String) -> void:
	_log.append_text(text + "\n")


func _show_banner(text: String, color: Color) -> void:
	_banner.text = text
	_banner.add_theme_color_override("font_color", color)
	_banner.visible = true
	_banner.scale = Vector2.ONE
	_banner.pivot_offset = _banner.size / 2.0
	var tween := create_tween()
	tween.tween_property(_banner, "scale", Vector2(1.15, 1.15), 0.12)
	tween.tween_property(_banner, "scale", Vector2.ONE, 0.18)


## 体の上に数字を出して、上へ動かしながら消す
func _pop_number(view, text: String, color: Color, big: bool) -> void:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 30 if big else 24)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	label.add_theme_constant_override("outline_size", 8)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(label)
	label.reset_size()
	var start_pos: Vector2 = view.body_global_position() - global_position - label.size / 2.0 + Vector2(0, -20)
	label.position = start_pos
	var tween := create_tween().set_parallel(true)
	tween.tween_property(label, "position:y", start_pos.y - 40.0, 0.8)
	tween.tween_property(label, "modulate:a", 0.0, 0.8).set_delay(0.3)
	tween.chain().tween_callback(label.queue_free)


func _set_active(uid: String) -> void:
	for key in _views:
		_views[key].active = key == uid


func _clear_targets() -> void:
	for key in _views:
		_views[key].targeted = false


# --- コマンド入力 -------------------------------------------------------

func _begin_command_input() -> void:
	_commands.clear()
	_member_index = -1
	_next_member()


## 次の生きている味方のコマンド入力へ。全員選び終えたらターンを実行する
func _next_member() -> void:
	_member_index += 1
	while _member_index < battle.party.size() and not battle.party[_member_index].is_alive():
		_member_index += 1
	if _member_index >= battle.party.size():
		_set_active("")
		# ボタンの処理が終わってから実行する（_run_turn は途中で待ちが入るため）
		_run_turn.call_deferred()
		return

	var member = battle.party[_member_index]
	_set_active(member.uid)
	_clear_targets()
	_prompt.text = "%s の行動を選んでください" % member.name
	_set_info(("[b]攻撃[/b]は気力を使わない基本の一撃。[b]技[/b]は気力を使うぶん威力が高く、共鳴の型を持つ。" +
		"\n%s の気力: [color=#%s]%d / %d[/color]（ターンごとに1戻る）") % [
		member.name, INFO_COLOR.to_html(false), member.ki, member.max_ki])
	_clear_buttons()
	for skill_id in member.skills:
		var skill = GameData.data.skills[skill_id]
		var label: String = "%s\n気力 %d" % [skill.name, skill.cost]
		_add_button(label, _on_skill_chosen.bind(skill_id), 15, battle.can_use(member, skill_id))


func _on_skill_chosen(skill_id: String) -> void:
	_pending_skill = skill_id
	var member = battle.party[_member_index]
	_prompt.text = "%s: 狙う敵を選んでください" % member.name
	_set_info(_skill_info(member, skill_id))
	_clear_buttons()
	for enemy in battle.alive(battle.enemies):
		_add_button(enemy.name, _on_target_chosen.bind(enemy))
	_add_button("戻る", _back_to_skills)


func _back_to_skills() -> void:
	_member_index -= 1
	_next_member()


## 選んだ技の説明。威力・気力・共鳴の型・閃きとのかかわりを短く並べる
func _skill_info(member, skill_id: String) -> String:
	var data = GameData.data
	var skill = data.skills[skill_id]
	var lines: Array[String] = []
	lines.append("[b]%s[/b]　威力 %d　気力 %d（残り %d）" % [skill.name, skill.power, skill.cost, member.ki])
	lines.append("型: %s" % CHAIN_TEXT.get(skill.chain, skill.chain))
	if skill.desc != "":
		lines.append(skill.desc)

	var from_here: Array = []
	var not_learned := 0
	for v in data.derivations:
		if v.from == skill_id and (v.family == "" or v.family == member.weapon_family):
			from_here.append(v)
			if not member.skills.has(v.to):
				not_learned += 1
	var awaken_text := "この技からは閃かない"
	if not_learned > 0:
		awaken_text = "あと%d回使うと、新しい技を閃くことがある" % maxi(
			0, from_here[0].need_mastery - battle.progress.get_mastery(member.def_id, skill_id))
		if from_here[0].need_mastery <= battle.progress.get_mastery(member.def_id, skill_id):
			awaken_text = "使うたびに新しい技を閃くことがある（格上の敵ほど閃きやすい）"
	elif not from_here.is_empty():
		awaken_text = "この技から閃く技はもう覚えた"
	lines.append("閃き: %s" % awaken_text)
	lines.append("[color=#%s]同じ敵を続けて狙うと共鳴しやすい[/color]" % INFO_COLOR.to_html(false))
	return "\n".join(PackedStringArray(lines))


func _on_target_chosen(target) -> void:
	_set_info("")
	_commands.append({"actor": battle.party[_member_index], "skill": _pending_skill, "target": target})
	_next_member()


# --- ターンの実行と表示 -------------------------------------------------

func _run_turn() -> void:
	_clear_buttons()
	_prompt.text = ""
	var events: Array = battle.resolve_turn(_commands)
	for ev in events:
		_show_event(ev)
		await get_tree().create_timer(DELAYS.get(ev["type"], 0.3)).timeout
		_banner.visible = false
	_clear_targets()

	if battle.outcome == BattleState.Outcome.ONGOING:
		_begin_command_input()
	else:
		_show_result()


func _show_event(ev: Dictionary) -> void:
	match ev["type"]:
		"turn_start":
			_log_line("-- ターン %d --" % ev["turn"])
		"awaken":
			var view = _views[ev["actor"]]
			view.glow_color = AWAKEN_COLOR
			create_tween().tween_property(view, "glow", 0.0, 1.5).from(1.0)
			_show_banner("閃き！\n%s" % ev["skill_name"], AWAKEN_COLOR)
			_log_line("[color=#%s]★ %s は %s から %s を閃いた！[/color]" % [
				AWAKEN_COLOR.to_html(false), ev["actor_name"], ev["from_name"], ev["skill_name"]])
		"action":
			if ev.has("ki") and _views.has(ev["actor"]):
				_views[ev["actor"]].set_ki(ev["ki"])
			_clear_targets()
			_views[ev["target"]].targeted = true
			var view = _views[ev["actor"]]
			var tween := create_tween()
			tween.tween_property(view, "lunge", 16.0, 0.1)
			tween.tween_property(view, "lunge", 0.0, 0.15)
			_log_line("%s の %s → %s" % [ev["actor_name"], ev["skill_name"], ev["target_name"]])
		"resonance":
			for uid in ev["actor_uids"]:
				var view = _views[uid]
				view.glow_color = RESONANCE_COLOR
				create_tween().tween_property(view, "glow", 0.0, 1.1).from(1.0)
			_show_banner("共鳴 ×%d！\n%s" % [ev["count"], "＋".join(PackedStringArray(ev["skill_names"]))], RESONANCE_COLOR)
			_log_line("[color=#%s]◆ 共鳴 ×%d: %s[/color]" % [
				RESONANCE_COLOR.to_html(false), ev["count"], " → ".join(PackedStringArray(ev["actor_names"]))])
		"damage":
			var view = _views[ev["target"]]
			view.set_hp(ev["hp"])
			create_tween().tween_property(view, "shake", 0.0, 0.35).from(1.0)
			create_tween().tween_property(view, "flash", 0.0, 0.25).from(0.9)
			var linked: bool = ev.get("linked", false)
			_pop_number(view, str(ev["amount"]), RESONANCE_COLOR if linked else Color.WHITE, linked)
			_log_line("　%s に %d のダメージ%s" % [ev["target_name"], ev["amount"], "（共鳴）" if linked else ""])
		"down":
			_views[ev["target"]].set_hp(0)
			_log_line("　%s は倒れた" % ev["target_name"])
		"ki_regen":
			for m in battle.party:
				_views[m.uid].set_ki(m.ki)
		"battle_end":
			_log_line("勝利！" if ev["outcome"] == "win" else "全滅した…")


func _show_result() -> void:
	var won := battle.outcome == BattleState.Outcome.WIN
	_prompt.text = "勝利しました" if won else "全滅しました"
	_set_info("")
	_clear_buttons()
	_add_button("次の戦闘へ", func(): battle_finished.emit(won))
