extends Control
## 戦闘画面。計算は BattleState に任せ、出来事の列を1つずつ表示するだけ。
## 1週目は見た目を作り込まず、文字とボタンだけで組む。

signal battle_finished(won: bool)

const BattleState = preload("res://scripts/core/battle_state.gd")

## 出来事を1つ表示するごとの間（秒）
const EVENT_DELAY := 0.35
## 開眼を見せる間（秒）
const AWAKEN_DELAY := 1.6
## 開眼の表示の色
const AWAKEN_COLOR := Color(1.0, 0.84, 0.3)
## ボタンの最小の大きさ（画面の基準は幅400）
const BUTTON_MIN_SIZE := Vector2(110, 52)

var battle: BattleState

var _labels: Dictionary = {}   # uid -> Label
var _units: Dictionary = {}    # uid -> Battler
var _commands: Array = []
var _member_index: int = -1
var _pending_skill: String = ""

var _party_box: VBoxContainer
var _enemy_box: VBoxContainer
var _prompt: Label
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
		margin.add_theme_constant_override("margin_" + side, 16)
	add_child(margin)

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 16)
	margin.add_child(root)

	# スマホの縦画面に合わせ、敵を上、味方を下に並べる
	var field := VBoxContainer.new()
	field.add_theme_constant_override("separation", 12)
	field.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(field)

	_enemy_box = VBoxContainer.new()
	field.add_child(_enemy_box)
	_party_box = VBoxContainer.new()
	field.add_child(_party_box)

	_prompt = Label.new()
	_prompt.add_theme_font_size_override("font_size", 18)
	_prompt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	root.add_child(_prompt)

	_command_box = HFlowContainer.new()
	_command_box.add_theme_constant_override("h_separation", 8)
	_command_box.add_theme_constant_override("v_separation", 8)
	root.add_child(_command_box)

	_log = RichTextLabel.new()
	_log.custom_minimum_size = Vector2(0, 200)
	_log.scroll_following = true
	_log.add_theme_font_size_override("normal_font_size", 14)
	_log.bbcode_enabled = true
	root.add_child(_log)

	# 開眼したときに画面の真ん中に大きく出す表示
	_banner = Label.new()
	_banner.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner.add_theme_font_size_override("font_size", 34)
	_banner.add_theme_color_override("font_color", AWAKEN_COLOR)
	_banner.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	_banner.add_theme_constant_override("outline_size", 10)
	_banner.visible = false
	add_child(_banner)

	_add_header(_enemy_box, "敵")
	_add_header(_party_box, "味方")
	for unit in battle.party:
		_add_unit_label(unit, _party_box)
	for unit in battle.enemies:
		_add_unit_label(unit, _enemy_box)


func _add_header(box: VBoxContainer, text: String) -> void:
	var header := Label.new()
	header.text = text
	box.add_child(header)


func _add_unit_label(unit, box: VBoxContainer) -> void:
	var label := Label.new()
	label.add_theme_font_size_override("font_size", 18)
	box.add_child(label)
	_labels[unit.uid] = label
	_units[unit.uid] = unit
	_update_label(unit.uid)


## hp を渡すと、その値で表示する。計算はターンの最後まで先に済んでいるので、
## 出来事を順に見せるときは出来事が持つ HP を使う
func _update_label(uid: String, hp: int = -1) -> void:
	var unit = _units[uid]
	var label: Label = _labels[uid]
	var shown_hp: int = unit.hp if hp < 0 else hp
	label.text = "%s　HP %d / %d" % [unit.name, shown_hp, unit.max_hp]
	label.modulate = Color(1, 1, 1) if shown_hp > 0 else Color(0.5, 0.5, 0.5)


func _add_button(text: String, on_pressed: Callable) -> void:
	var button := Button.new()
	button.text = text
	# 指で押しやすい大きさにする（高さ48以上）
	button.custom_minimum_size = BUTTON_MIN_SIZE
	button.add_theme_font_size_override("font_size", 18)
	button.pressed.connect(on_pressed)
	_command_box.add_child(button)


func _clear_buttons() -> void:
	for child in _command_box.get_children():
		child.queue_free()


func _log_line(text: String) -> void:
	_log.append_text(text + "\n")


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
		# ボタンの処理が終わってから実行する（_run_turn は途中で待ちが入るため）
		_run_turn.call_deferred()
		return

	var member = battle.party[_member_index]
	_prompt.text = "%s の行動を選んでください" % member.name
	_clear_buttons()
	for skill_id in member.skills:
		var skill = GameData.data.skills[skill_id]
		_add_button(skill.name, _on_skill_chosen.bind(skill_id))


func _on_skill_chosen(skill_id: String) -> void:
	_pending_skill = skill_id
	var member = battle.party[_member_index]
	_prompt.text = "%s: 狙う敵を選んでください" % member.name
	_clear_buttons()
	for enemy in battle.alive(battle.enemies):
		_add_button(enemy.name, _on_target_chosen.bind(enemy))


func _on_target_chosen(target) -> void:
	_commands.append({"actor": battle.party[_member_index], "skill": _pending_skill, "target": target})
	_next_member()


# --- ターンの実行と表示 -------------------------------------------------

func _run_turn() -> void:
	_clear_buttons()
	_prompt.text = ""
	var events: Array = battle.resolve_turn(_commands)
	for ev in events:
		_show_event(ev)
		var delay := AWAKEN_DELAY if ev["type"] == "awaken" else EVENT_DELAY
		await get_tree().create_timer(delay).timeout
		_banner.visible = false

	if battle.outcome == BattleState.Outcome.ONGOING:
		_begin_command_input()
	else:
		_show_result()


func _show_event(ev: Dictionary) -> void:
	match ev["type"]:
		"turn_start":
			_log_line("-- ターン %d --" % ev["turn"])
		"awaken":
			_banner.text = "閃き！\n%s" % ev["skill_name"]
			_banner.visible = true
			_log_line("[color=#%s]★ %s は %s から %s を閃いた！[/color]" % [
				AWAKEN_COLOR.to_html(false), ev["actor_name"], ev["from_name"], ev["skill_name"]])
		"action":
			_log_line("%s の %s → %s" % [ev["actor_name"], ev["skill_name"], ev["target_name"]])
		"damage":
			_log_line("　%s に %d のダメージ" % [ev["target_name"], ev["amount"]])
			_update_label(ev["target"], ev["hp"])
		"down":
			_log_line("　%s は倒れた" % ev["target_name"])
			_update_label(ev["target"], 0)
		"battle_end":
			_log_line("勝利！" if ev["outcome"] == "win" else "全滅した…")


func _show_result() -> void:
	var won := battle.outcome == BattleState.Outcome.WIN
	_prompt.text = "勝利しました" if won else "全滅しました"
	_clear_buttons()
	_add_button("次の戦闘へ", func(): battle_finished.emit(won))
