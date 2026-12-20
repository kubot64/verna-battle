extends Control
## 戦闘画面。計算は BattleState に任せ、出来事の列を1つずつ表示するだけ。
## 敵と味方は図形（UnitView）で描き、攻撃・閃き・共鳴に小さな動きを付ける。

signal battle_finished(won: bool)

const BattleState = preload("res://scripts/core/battle_state.gd")
const UnitView = preload("res://scenes/battle/unit_view.gd")
const TargetLines = preload("res://scenes/battle/target_lines.gd")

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
	"growth": 1.8,
}
const AWAKEN_COLOR := Color(1.0, 0.84, 0.3)
const RESONANCE_COLOR := Color(0.4, 0.95, 1.0)
## ボタンの最小の大きさ（画面の基準は幅400）
const BUTTON_MIN_SIZE := Vector2(110, 56)
const CHAIN_SHORT := {"starter": "始動", "relay": "中継", "finisher": "締め", "none": ""}
const INFO_COLOR := Color(0.55, 0.85, 1.0)
const GROWTH_COLOR := Color(0.55, 1.0, 0.55)
## 敵の狙い方の説明（戦闘の始めに記録へ出す）
const TARGET_RULE_TEXT := {
	"weakest": "HPの少ない味方を狙う",
	"revenge": "最後に殴ってきた相手を狙い返す",
	"random": "狙う相手は気まぐれ",
}

var battle: BattleState

var _views: Dictionary = {}   # uid -> UnitView
var _commands: Array = []
var _member_index: int = -1
## 前のターンの選択（「前回と同じ」に使う）
var _last_commands: Array = []
## 味方の uid -> その味方が狙う敵の uid（ターンをまたいで引き継ぐ）
var _member_targets: Dictionary = {}
var _accepting_input := false

var _enemy_row: HBoxContainer
var _party_row: HBoxContainer
var _prompt: Label
var _info: RichTextLabel
var _command_box: HFlowContainer
var _log: RichTextLabel
var _banner: Label
var _lines: TargetLines
## この戦闘のあとで伸びた能力（結果の画面で見せる）
var _growth_items: Array = []


func start(encounter_id: String, lap: int = 0) -> void:
	battle = BattleState.new(GameData.data, RunState.rng, RunState.progress)
	battle.setup(encounter_id, lap)
	_build_ui()
	if lap > 0:
		_log_line("%s が現れた（%d巡目。敵が強くなっている）" % [battle.encounter_name, lap + 1])
	else:
		_log_line("%s が現れた" % battle.encounter_name)
	var seen: Dictionary = {}
	for e in battle.enemies:
		if seen.has(e.def_id):
			continue
		seen[e.def_id] = true
		var def = GameData.data.enemies[e.def_id]
		_log_line("　%s: %s" % [def.name, TARGET_RULE_TEXT.get(e.target_rule, "狙う相手は気まぐれ")])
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
	_log.custom_minimum_size = Vector2(0, 100)
	_log.scroll_following = true
	_log.bbcode_enabled = true
	_log.add_theme_font_size_override("normal_font_size", 14)
	root.add_child(_log)

	# 誰が誰を狙っているかの線（味方と敵の図形の上に重ねる）
	_lines = TargetLines.new()
	_lines.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_lines)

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

	# 右上に版を小さく出す（新しい版が届いているか見分けるため）
	var version := Label.new()
	version.text = "版 %s" % GameData.build_id
	version.add_theme_font_size_override("font_size", 11)
	version.modulate = Color(1, 1, 1, 0.45)
	version.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	version.offset_left = -120
	version.offset_right = -8
	version.offset_top = 4
	version.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	version.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(version)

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
	if row == _enemy_row:
		view.set_tappable(true)
		view.tapped.connect(_on_enemy_tapped)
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


## 能力が伸びたことを示す文字を、少し遅らせて浮かべる
func _pop_growth(view, text: String, delay: float) -> void:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 20)
	label.add_theme_color_override("font_color", GROWTH_COLOR)
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	label.add_theme_constant_override("outline_size", 7)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.modulate.a = 0.0
	add_child(label)
	label.reset_size()
	var start_pos: Vector2 = view.body_global_position() - global_position - label.size / 2.0 + Vector2(0, -10)
	label.position = start_pos
	var tween := create_tween()
	tween.tween_interval(delay)
	tween.tween_property(label, "modulate:a", 1.0, 0.1)
	tween.parallel().tween_property(label, "position:y", start_pos.y - 46.0, 1.0)
	tween.tween_property(label, "modulate:a", 0.0, 0.3)
	tween.tween_callback(label.queue_free)


## 結果の画面に出す、この戦闘で伸びた能力と今の値
func _growth_summary() -> String:
	if _growth_items.is_empty():
		return "今回は能力が伸びなかった"
	var lines: Array[String] = ["[color=#%s]この戦闘で伸びた能力[/color]" % GROWTH_COLOR.to_html(false)]
	for m in battle.party:
		var parts: Array[String] = []
		for item in _growth_items:
			if item["member"] == m.uid:
				parts.append("%s %d→%d" % [item["stat_name"], _current_stat(m, item["stat"]) - item["amount"], _current_stat(m, item["stat"])])
		if not parts.is_empty():
			lines.append("%s: %s" % [m.name, "、".join(PackedStringArray(parts))])
	return "\n".join(PackedStringArray(lines))


## 成長を足したあとの能力値（次の戦闘で使う値）
func _current_stat(m, stat: String) -> int:
	var base: int = 0
	for d in GameData.data.party:
		if d.id == m.def_id:
			base = int(d.get(stat))
	return base + battle.progress.get_bonus(m.def_id, stat)


func _set_active(uid: String) -> void:
	for key in _views:
		_views[key].active = key == uid


func _clear_targets() -> void:
	for key in _views:
		_views[key].targeted = false


# --- コマンド入力 -------------------------------------------------------
# 狙う敵は味方ひとりひとりが持つ（前のターンを引き継ぎ、倒れていたらHPが一番少ない敵）。
# その味方の行動を選んでいる間に敵の図形を押すと、その味方の狙いだけが変わる。
# 技を押せばその味方の行動が決まる。2ターン目からは「前回と同じ」で1回押すだけで済む。

func _begin_command_input() -> void:
	_commands.clear()
	_member_index = -1
	_ensure_targets()
	_next_member()


## 味方それぞれの狙いを決める。前の狙いが生きていればそのまま、倒れていればHPが一番少ない敵
func _ensure_targets() -> void:
	var alive_enemies: Array = battle.alive(battle.enemies)
	if alive_enemies.is_empty():
		return
	var weakest = alive_enemies[0]
	for e in alive_enemies:
		if e.hp < weakest.hp:
			weakest = e
	for m in battle.party:
		var current = _target_of(m)
		if current == null:
			_member_targets[m.uid] = weakest.uid


## その味方がいま狙っている敵（生きている敵だけ）
func _target_of(member):
	var uid: String = _member_targets.get(member.uid, "")
	for e in battle.alive(battle.enemies):
		if e.uid == uid:
			return e
	return null


## 選んでいる味方の狙いに赤い輪を付け、全員の狙いを線で見せる
func _show_targets() -> void:
	var current = battle.party[_member_index] if _member_index >= 0 and _member_index < battle.party.size() else null
	var current_target = _target_of(current) if current != null else null
	for key in _views:
		_views[key].targeted = current_target != null and key == current_target.uid
	var pairs: Array = []
	for m in battle.alive(battle.party):
		var t = _target_of(m)
		if t != null:
			pairs.append({"from": _views[m.uid], "to": _views[t.uid], "color": m.color, "active": m == current})
	_lines.set_pairs(pairs)
	_lines.visible = true


func _hide_targets() -> void:
	_lines.set_pairs([])
	_lines.visible = false


func _on_enemy_tapped(view) -> void:
	if not _accepting_input or view.hp <= 0:
		return
	if _member_index < 0 or _member_index >= battle.party.size():
		return
	_member_targets[battle.party[_member_index].uid] = view.unit.uid
	_show_targets()
	_refresh_info()


## 次の生きている味方のコマンド入力へ。全員選び終えたらターンを実行する
func _next_member() -> void:
	_member_index += 1
	while _member_index < battle.party.size() and not battle.party[_member_index].is_alive():
		_member_index += 1
	if _member_index >= battle.party.size():
		_finish_input()
		return

	var member = battle.party[_member_index]
	_accepting_input = true
	_set_active(member.uid)
	_show_targets()
	_prompt.text = "%s の技を選んでください" % member.name
	_refresh_info()
	_clear_buttons()
	for skill_id in member.skills:
		var skill = GameData.data.skills[skill_id]
		var label: String = "%s\n気力 %d" % [skill.name, skill.cost]
		_add_button(label, _on_skill_chosen.bind(skill_id), 15, battle.can_use(member, skill_id))
	if _commands.is_empty() and not _last_commands.is_empty():
		_add_button("前回と同じ", _repeat_last, 16)
	if not _commands.is_empty():
		_add_button("戻る", _back, 16)


func _on_skill_chosen(skill_id: String) -> void:
	var member = battle.party[_member_index]
	_commands.append({"actor": member, "skill": skill_id, "target": _target_of(member)})
	_next_member()


## ひとつ前の味方の選択を取り消して選び直す
func _back() -> void:
	if _commands.is_empty():
		return
	var last: Dictionary = _commands.pop_back()
	_member_index = battle.party.find(last["actor"]) - 1
	_next_member()


## 前のターンと同じ技で、それぞれの狙いに向かって全員が行動する。
## 気力が足りなければ攻撃に切り替える
func _repeat_last() -> void:
	_commands.clear()
	for member in battle.alive(battle.party):
		var skill_id := "attack"
		for c in _last_commands:
			if c["actor"] == member and battle.can_use(member, c["skill"]):
				skill_id = c["skill"]
		_commands.append({"actor": member, "skill": skill_id, "target": _target_of(member)})
	_finish_input()


func _finish_input() -> void:
	_accepting_input = false
	_set_active("")
	_hide_targets()
	_clear_targets()
	_set_info("")
	_clear_buttons()
	# ボタンの処理が終わってから実行する（_run_turn は途中で待ちが入るため）
	_run_turn.call_deferred()


## 狙い・気力・手持ちの技を短く並べる
func _refresh_info() -> void:
	if _member_index < 0 or _member_index >= battle.party.size():
		return
	var member = battle.party[_member_index]
	var data = GameData.data
	var target = _target_of(member)
	var lines: Array[String] = []
	var target_name: String = target.name if target != null else "-"
	if battle.alive(battle.enemies).size() > 1:
		lines.append("%sの狙い: [b]%s[/b]（敵を押すと変わる）" % [member.name, target_name])
	else:
		lines.append("%sの狙い: [b]%s[/b]" % [member.name, target_name])
	lines.append("気力 [color=#%s]%d / %d[/color]　攻撃は気力0、技は気力を使って強い" % [
		INFO_COLOR.to_html(false), member.ki, member.max_ki])
	var any_awaken := false
	for skill_id in member.skills:
		var skill = data.skills[skill_id]
		var mark := ""
		for v in data.derivations:
			if v.from == skill_id and (v.family == "" or v.family == member.weapon_family) and not member.skills.has(v.to):
				mark = " ★"
				any_awaken = true
		lines.append("・%s　威力%d　気力%d　%s%s" % [
			skill.name, skill.power, skill.cost, CHAIN_SHORT.get(skill.chain, ""), mark])
	if any_awaken:
		lines.append("[color=#%s]★ 使い続けると新しい技を閃くことがある[/color]" % AWAKEN_COLOR.to_html(false))
	_set_info("\n".join(PackedStringArray(lines)))


# --- ターンの実行と表示 -------------------------------------------------

func _run_turn() -> void:
	_clear_buttons()
	_prompt.text = ""
	_last_commands = _commands.duplicate()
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
			var view = _views[ev["actor"]]
			if ev["target"] == "all":
				# 全体攻撃: 相手側の生きている全員に印を付ける
				var foes: Array = battle.enemies if battle.party.has(view.unit) else battle.party
				for u in foes:
					if u.is_alive():
						_views[u.uid].targeted = true
				_show_banner(ev["skill_name"], Color(1.0, 0.55, 0.45))
			else:
				_views[ev["target"]].targeted = true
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
		"growth":
			_growth_items = ev["items"]
			_show_banner("成長！", GROWTH_COLOR)
			# 味方ごとにまとめて、図形の上に「+1 腕力」などを順に浮かべる
			var per_member: Dictionary = {}
			for item in _growth_items:
				if not per_member.has(item["member"]):
					per_member[item["member"]] = []
				per_member[item["member"]].append(item)
			for uid in per_member:
				var view = _views[uid]
				view.glow_color = GROWTH_COLOR
				create_tween().tween_property(view, "glow", 0.0, 1.4).from(0.8)
				var k := 0
				for item in per_member[uid]:
					_pop_growth(view, "+%d %s" % [item["amount"], item["stat_name"]], k * 0.35)
					k += 1
				_log_line("[color=#%s]▲ %s: %s[/color]" % [GROWTH_COLOR.to_html(false), per_member[uid][0]["name"],
					"、".join(PackedStringArray(per_member[uid].map(func(it): return "%s +%d" % [it["stat_name"], it["amount"]])))])


func _show_result() -> void:
	var won := battle.outcome == BattleState.Outcome.WIN
	_prompt.text = "勝利しました" if won else "全滅しました"
	_set_active("")
	_lines.visible = false
	_set_info(_growth_summary())
	_clear_buttons()
	_add_button("次の戦闘へ", func(): battle_finished.emit(won))
