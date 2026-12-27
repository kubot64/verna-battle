extends Control
## 戦闘画面。計算は BattleState に任せ、出来事の列を1つずつ表示するだけ。
## 敵と味方は図形（UnitView）で描き、攻撃・閃き・共鳴に小さな動きを付ける。

## choice は結果の画面で押したボタン: "next"（次の戦闘へ）、"again"（もう一度挑む）、"select"（行き先を選ぶ）
signal battle_finished(won: bool, choice: String)
## 勝ち負けが決まって結果の画面を出すとき（ボタンを押す前）。ここでセーブする
signal battle_resolved(won: bool)

const BattleState = preload("res://scripts/core/battle_state.gd")
const UnitView = preload("res://scenes/battle/unit_view.gd")
const TargetLines = preload("res://scenes/battle/target_lines.gd")
const ArmLinks = preload("res://scenes/battle/arm_links.gd")
const ImpactFx = preload("res://scenes/battle/impact_fx.gd")
const MotifFx = preload("res://scenes/battle/motif_fx.gd")
const StormFx = preload("res://scenes/battle/storm_fx.gd")
const Trial = preload("res://scripts/core/trial.gd")
const Awakening = preload("res://scripts/core/awakening.gd")
const ComboName = preload("res://scripts/core/combo_name.gd")
const SoundToggles = preload("res://scenes/common/sound_toggles.gd")

## 出来事ごとの間（秒）
const DELAYS := {
	"turn_start": 0.25,
	"action": 0.3,
	"damage": 0.45,
	"down": 0.35,
	"awaken": 1.85,
	"resonance": 1.0,
	"combo_up": 1.1,
	"battle_end": 0.4,
	"ki_regen": 0.0,
	"growth": 1.8,
	"heal": 0.5,
	"item_gain": 0.0,
	"defend": 0.4,
	"miss": 0.4,
	"parry": 0.4,
	"smoke_end": 0.0,
	"cover": 0.35,
	"pin_resist": 0.8,
	"blocked": 0.35,
	"telegraph": 1.4,
	"enrage": 1.2,
	"telegraph_fail": 0.6,
	"fog_warn": 0.9,
	"fog_end": 0.3,
	"hazard_warn": 0.9,
	"hazard": 0.7,
	"hazard_end": 0.3,
	"burrow_warn": 0.9,
	"burrow_end": 0.9,
	"shield_break": 1.1,
	"part_break": 1.1,
	"parts_gone": 1.1,
	"rebuild": 1.4,
	"status_add": 0.5,
	"status_end": 0.2,
	"buff": 0.9,
}
const AWAKEN_COLOR := Color(1.0, 0.84, 0.3)
const RESONANCE_COLOR := Color(0.4, 0.95, 1.0)
## 初めて共鳴したときの、帯を出してから2人目が飛びこむまでの時間
const RESONANCE_FIRST_HOLD := 0.8
## ボタンの最小の大きさ（画面の基準は幅400）
const BUTTON_MIN_SIZE := Vector2(110, 56)
const CHAIN_SHORT := {"starter": "始動", "relay": "中継", "finisher": "締め", "none": ""}
const INFO_COLOR := Color(0.55, 0.85, 1.0)
const GROWTH_COLOR := Color(0.55, 1.0, 0.55)
const HEAL_COLOR := Color(0.5, 1.0, 0.65)
const GUARD_COLOR := Color(0.7, 0.8, 1.0)
const WARN_COLOR := Color(1.0, 0.6, 0.35)
## 技のボタンの大きさ（2列に並べる）と、味方を選ぶボタンの大きさ（3列）
const SKILL_BUTTON_SIZE := Vector2(180, 54)
const ALLY_BUTTON_SIZE := Vector2(117, 54)
## 「前回と同じ」「戻る」の段（技より少し低い）
const TOOL_BUTTON_SIZE := Vector2(180, 42)
## 大ダメージの色。相手の最大HPの BIG_HIT_RATIO 以上を削ったら大ダメージとして強調する
const BIG_HIT_COLOR := Color(1.0, 0.62, 0.2)
const BIG_HIT_RATIO := 0.3
## 当たった瞬間に動きを止める長さ（秒）。強い攻撃ほど長い
const HITSTOP_MIN := 0.04
const HITSTOP_MAX := 0.13
## 当たり方の型ごとの違い。sound は当たった音、stop・shake・knock は止まり・揺れ・のけぞりの倍率、
## color は技が色を決めていないときの色。技ごとの違いは data/skills.json の hit で上書きする
const HIT_STYLES := {
	"slash": {"sound": "slash", "stop": 0.8, "shake": 0.8, "knock": 0.7, "color": "#bfe6ff"},
	"strike": {"sound": "punch", "stop": 1.3, "shake": 1.1, "knock": 1.6, "color": "#ffc060"},
	"thrust": {"sound": "slash", "stop": 0.9, "shake": 0.85, "knock": 1.1, "color": "#dfe8ff"},
	"shot": {"sound": "hit", "stop": 0.55, "shake": 0.7, "knock": 0.6, "color": "#ffe866"},
	"bite": {"sound": "bite", "stop": 0.9, "shake": 0.9, "knock": 0.8, "color": "#ff6060"},
	"blunt": {"sound": "thud", "stop": 1.25, "shake": 1.4, "knock": 1.2, "color": "#d8b080"},
}
## 共鳴の決めの一撃: 当たる前に静まる長さ（秒）、そのあいだに寄る倍率、周りの暗さ
const FINISH_HOLD := 0.26
const FINISH_ZOOM := 1.1
const FINISH_DARK := 0.66
## 共鳴の何人目かで変わる、当たりの音の高さ（ド・ミ・ソ）
const LINK_PITCH := [1.0, 1.0, 1.26, 1.5]
## 火の嵐の色と、竜巻が左から右へ通り抜ける時間（秒）
const STORM_COLOR := Color(1.0, 0.6, 0.25)
const STORM_SWEEP := 0.8
const ELEMENT_COLORS := {
	"fire": Color(1.0, 0.55, 0.22), "water": Color(0.45, 0.8, 1.0), "earth": Color(0.86, 0.68, 0.42), "wind": Color(0.7, 1.0, 0.82),
}
## 浮かぶ文字（ダメージの数字など）の上の限り。これより上には「何戦目か」の表示がある
const FLOAT_TOP := 48.0
## 見た目の段階ごとの効果の土台の大きさ（0: 通常攻撃 〜 3: 強い技）
const FX_TIER_BASE := [0.08, 0.3, 0.5, 0.72]
## 武器の系統 → 当たり方の型（技が型を決めていないとき、たとえば「攻撃」）
const FAMILY_STYLE := {
	"sword": "slash", "martial": "strike", "gun": "shot", "beast": "bite", "blunt": "blunt",
	"spear": "thrust", "dagger": "slash",
}
## 敵の狙い方の説明（戦闘の始めに記録へ出す）
const TARGET_RULE_TEXT := {
	"weakest": "HPの少ない味方を狙う",
	"revenge": "最後に殴ってきた相手を狙い返す",
	"random": "狙う相手は気まぐれ",
}

var battle: BattleState
## ダンジョンの中での位置（start で受け取る）
var _context: Dictionary = {}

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
var _command_scroll: ScrollContainer
var _log: RichTextLabel
var _log_scroll: ScrollContainer
var _log_follow := true
## 守りを構えている味方の uid -> 頭の上の印
var _guard_marks: Dictionary = {}
## 大技を予告した敵の uid -> 頭の上の印
var _warn_marks: Dictionary = {}
var _banner: Label
var _lines: TargetLines
## 画面全体を揺らすときに動かす入れ物、画面全体を光らせる板、共鳴の連続ヒットの表示
var _margin: MarginContainer
var _flash_rect: ColorRect
var _combo_label: Label
var _combo_hits := 0
var _combo_total := 0
## いま行動している技の当たり方（action のときに決め、続く damage で使う）
var _hit: Dictionary = {}
## 直前に当たったダメージ（共鳴の合計の1つ目に使う）
var _last_hit_amount := 0
## いま表示している行動のすぐあとに共鳴が来るか（_run_turn が決める）
var _link_next := false
## 共鳴に加わっている味方（つながった順）と、頭の上の順番の印
var _chain_uids: Array = []
var _chain_badges: Dictionary = {}
## いまの共鳴の技名（帯と、最後の合計に出す）
var _combo_name := ""
## いまの共鳴の色（属性を帯びたらその色）
var _chain_color := RESONANCE_COLOR
## いまの共鳴に加わっている人
var _chain_members: Array = []
var _actor_view = null
## 共鳴の当たりの動き（次の当たりが来たら止めて、動きが重ならないようにする）
var _react_tween: Tween
## 共鳴の途中の数字。いつも1つだけ
var _link_number: Label
## 連撃の合計（1回目で始めから数える）
var _multi_total := 0
## この戦闘のあとで伸びた能力（結果の画面で見せる）
var _growth_items: Array = []
## この戦闘で得意になった連携（結果の画面で見せる）
var _best_combos: Array[String] = []
## この戦闘で閃いた技: [味方の名前, 技の名前]
var _learned: Array = []


## context はダンジョンの中での位置（dungeon_name, floor, floors, boss, attempt, clears）。
## 空なら、ダンジョンの外の1戦として満タンのHPで始める
func start(encounter_id: String, lap: int = 0, context: Dictionary = {}) -> void:
	_context = context
	if context.has("trial"):
		_start_trial(str(context["trial"]))
		return
	battle = BattleState.new(GameData.data, RunState.rng, RunState.progress)
	battle.dungeon_id = str(context.get("dungeon_id", ""))
	battle.setup(encounter_id, lap, not context.is_empty(), float(context.get("rest_heal", -1.0)))
	_build_ui()
	if not context.is_empty():
		var floor_no: int = int(context["floor"]) + 1
		if context.get("boss", false):
			_log_line("[color=#%s]最深部。%s が待ち構えていた[/color]" % [BIG_HIT_COLOR.to_html(false), battle.encounter_name])
			_log_line("　ボスの前でひと息ついた（HPが半分ほど戻った）")
		else:
			_log_line("%s %d戦目: %s が現れた" % [context["dungeon_name"], floor_no, battle.encounter_name])
		if floor_no == 1 and int(context.get("clears", 0)) > 0:
			_log_line("（%d回踏破したので、敵が強くなっている）" % context["clears"])
		elif floor_no > 1:
			_log_line("　HPは前の戦闘から持ち越し")
	elif lap > 0:
		_log_line("%s が現れた（%d巡目。敵が強くなっている）" % [battle.encounter_name, lap + 1])
	else:
		_log_line("%s が現れた" % battle.encounter_name)
	_log_foes()
	match str(battle.hazard.get("kind", "")):
		"rockfall":
			_log_line("[color=#%s]▲ 天井が崩れやすい。天井が揺れたら、次のターンに落盤が全員に来る[/color]" % WARN_COLOR.to_html(false))
		"blizzard":
			_log_line("[color=#%s]▲ ときどき吹雪く。吹雪のターンは気力がたまらない[/color]" % WARN_COLOR.to_html(false))
	_begin_command_input()


## 出てきた敵の狙い方と仕掛けを、記録に書く
func _log_foes() -> void:
	var seen: Dictionary = {}
	for e in battle.enemies:
		if seen.has(e.def_id):
			continue
		seen[e.def_id] = true
		var def = GameData.data.enemies[e.def_id]
		if e.is_prop():
			continue
		var el_note := _element_note(e)
		_log_line("　%s: %s%s" % [def.name, TARGET_RULE_TEXT.get(e.target_rule, "狙う相手は気まぐれ"), ("（%s）" % el_note) if el_note != "" else ""])
		if e.gimmick.has("cover"):
			_log_line("[color=#%s]　%s は木箱の陰に隠れている。先に木箱を壊さないと当たらない[/color]" % [WARN_COLOR.to_html(false), def.name])
		if e.gimmick.get("telegraph", {}).get("charge", false):
			_log_line("[color=#%s]　%s は大技を構えることがある。次のターンの最後に来るので、先に倒せば防げる[/color]" % [WARN_COLOR.to_html(false), def.name])
		if e.gimmick.has("burrow"):
			_log_line("[color=#%s]　%s は地中に潜ることがある。潜ったターンは攻撃が当たらず、出てきた直後は無防備[/color]" % [WARN_COLOR.to_html(false), def.name])
		if e.gimmick.has("shield"):
			_log_line("[color=#%s]　%s は光る結晶に守られている。結晶を全部壊すと守りが崩れる[/color]" % [WARN_COLOR.to_html(false), def.name])
		if e.gimmick.has("arms"):
			_log_line("[color=#%s]　%s の腕は、壊すとその腕の技が止まる。体を倒せば勝ち[/color]" % [WARN_COLOR.to_html(false), def.name])


## お試し戦。乱数も成長も使い捨てで、RunState（進み具合とセーブ）には触らない
func _start_trial(kind: String) -> void:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	battle = BattleState.new(GameData.data, rng, Trial.make_progress(kind))
	Trial.prepare(battle, GameData.data, kind)
	_build_ui()
	_log_line("%s が現れた" % battle.encounter_name)
	if kind == "boss":
		_log_foes()
	_begin_command_input()


# --- 画面づくり ---------------------------------------------------------

func _build_ui() -> void:
	# ダンジョンごとの背景の色
	if _context.has("bg"):
		var bg := ColorRect.new()
		bg.color = _context["bg"]
		bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(bg)
	var margin := MarginContainer.new()
	_margin = margin
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 12)
	add_child(margin)

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 10)
	margin.add_child(root)

	# スマホの縦画面に合わせ、敵を上、味方を下に並べる
	# 敵と味方の並びは高さを決めておき、技の欄を隠しても図形の位置が動かないようにする
	var field := VBoxContainer.new()
	field.size_flags_vertical = Control.SIZE_FILL
	root.add_child(field)

	# ダメージの数字が画面の上にはみ出さないよう、敵の上を少し空ける
	var top_space := Control.new()
	top_space.custom_minimum_size = Vector2(0, 44)
	field.add_child(top_space)
	_enemy_row = _make_row()
	field.add_child(_enemy_row)
	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 36)
	field.add_child(spacer)
	_party_row = _make_row()
	field.add_child(_party_row)

	_prompt = Label.new()
	_prompt.add_theme_font_size_override("font_size", 18)
	# 空のときも高さを残す（文字が消えても下の欄が上下に動かない）
	_prompt.custom_minimum_size = Vector2(0, 26)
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
	info_panel.custom_minimum_size = Vector2(0, 74)
	root.add_child(info_panel)
	_info = RichTextLabel.new()
	_info.bbcode_enabled = true
	_info.fit_content = true
	_info.scroll_active = false
	_info.add_theme_font_size_override("normal_font_size", 15)
	_info.add_theme_font_size_override("bold_font_size", 16)
	info_panel.add_child(_info)

	_command_box = HFlowContainer.new()
	# 左から詰めて並べる（1つだけ余った技も左の列にそろう）
	_command_box.alignment = FlowContainer.ALIGNMENT_BEGIN
	_command_box.add_theme_constant_override("h_separation", 8)
	_command_box.add_theme_constant_override("v_separation", 8)
	_command_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# 技のボタンの欄。入りきらないときは指でなぞって（ホイールでも）上下に動かす。
	# 高さは画面の高さで決まり、ターンごとには変わらない（背の高いiPhoneで4段ほど、
	# Safariのバーが出ている低い画面でも2段半は見える）
	_command_scroll = ScrollContainer.new()
	_command_scroll.custom_minimum_size = Vector2(0, SKILL_BUTTON_SIZE.y * 2.5 + 8 * 2)
	_command_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_command_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	# 細いバーの幅をいつも空けておき、ボタンの並びが変わらないようにする（ボタンは2つで幅いっぱい）
	_command_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_RESERVE
	# 上や下に続きがあるときは、その端に影を出す
	_command_scroll.scroll_hint_mode = ScrollContainer.SCROLL_HINT_MODE_TOP_AND_BOTTOM
	# 押したボタンへ自動で動かさない（半分見えているボタンを押した瞬間に欄が動くと、押したことにならない）
	_command_scroll.follow_focus = false
	root.add_child(_command_scroll)
	_command_scroll.add_child(_command_box)

	# 戦闘の記録。RichTextLabel は指のなぞりでは動かないので、ScrollContainer に入れる。
	# いちばん下を見ているときだけ新しい行に付いていき、さかのぼって読んでいる間は動かさない
	_log_scroll = ScrollContainer.new()
	_log_scroll.custom_minimum_size = Vector2(0, 84)
	# 背の高い画面では、余った高さの一部を記録に回して、さかのぼらずに読める行を増やす
	_log_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_log_scroll.size_flags_stretch_ratio = 0.6
	_log_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(_log_scroll)
	_log = RichTextLabel.new()
	_log.fit_content = true
	_log.scroll_active = false
	_log.bbcode_enabled = true
	_log.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_log.mouse_filter = Control.MOUSE_FILTER_PASS
	_log.add_theme_font_size_override("normal_font_size", 14)
	_log_scroll.add_child(_log)
	var log_bar := _log_scroll.get_v_scroll_bar()
	log_bar.changed.connect(func():
		if _log_follow:
			_log_scroll.scroll_vertical = int(log_bar.max_value))
	log_bar.value_changed.connect(func(value: float):
		_log_follow = value >= log_bar.max_value - log_bar.page - 4)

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

	# 共鳴の連続ヒット数と合計ダメージ
	_combo_label = Label.new()
	_combo_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_combo_label.add_theme_font_size_override("font_size", 26)
	_combo_label.add_theme_color_override("font_color", RESONANCE_COLOR)
	_combo_label.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	_combo_label.add_theme_constant_override("outline_size", 9)
	_combo_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_combo_label.visible = false
	add_child(_combo_label)

	# 大ダメージ・閃き・共鳴のときに画面全体を光らせる板（ふだんは透明）
	_flash_rect = ColorRect.new()
	_flash_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_flash_rect.color = Color(1, 1, 1, 0)
	_flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_flash_rect)

	# 左上の、効果音とBGMの切り替え
	var toggles := SoundToggles.new()
	toggles.position = Vector2(4, 0)
	add_child(toggles)

	# 上の真ん中に、ダンジョンの何戦目かを出す（●済み ◎いま ○まだ ★ボス）
	if not _context.is_empty():
		var progress_label := Label.new()
		progress_label.text = "%s　%s" % [Trial.NAME, Trial.TITLES.get(_context["trial"], "")] if battle.practice else "%s　%s" % [_context["dungeon_name"], _floor_text()]
		progress_label.add_theme_font_size_override("font_size", 13)
		progress_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
		progress_label.offset_left = -130
		progress_label.offset_right = 130
		# 左上の音の切り替えと重ならないよう、1段下げる
		progress_label.offset_top = 26
		progress_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		progress_label.modulate = Color(1, 1, 1, 0.85)
		progress_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(progress_label)

	_views.clear()
	for unit in battle.enemies:
		_add_view(unit, _enemy_row)
	for unit in battle.party:
		_add_view(unit, _party_row)
	# 腕のあるボスは、体と腕を鉄の関節でつないで見せる（並びの下に描く）
	for unit in battle.enemies:
		if unit.gimmick.has("arms"):
			var links := ArmLinks.new()
			links.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			links.setup(_views[unit.uid], battle.arms_of(unit).map(func(a): return _views[a.uid]))
			add_child(links)
			move_child(links, _margin.get_index())


func _make_row() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 4)
	return row


func _add_view(unit, row: HBoxContainer) -> void:
	var view := UnitView.new()
	var row_units: Array = battle.enemies if row == _enemy_row else battle.party
	view.setup(unit, row_units.size() >= 4)
	if row == _enemy_row:
		view.set_tappable(true)
		view.tapped.connect(_on_enemy_tapped)
	row.add_child(view)
	_views[unit.uid] = view


func _add_button(text: String, on_pressed: Callable, font_size: int = 18, enabled: bool = true) -> void:
	_command_scroll.visible = true
	var button := Button.new()
	button.text = text
	# 1つだけのボタン（次へ など）は、技の欄の幅いっぱいにする
	button.custom_minimum_size = Vector2(SKILL_BUTTON_SIZE.x * 2.0 + 8.0, BUTTON_MIN_SIZE.y)
	# 押せるまま、なぞりは技の欄のスクロールまで届かせる（なぞり始めると押したことにはならない）
	button.mouse_filter = Control.MOUSE_FILTER_PASS
	button.add_theme_font_size_override("font_size", font_size)
	button.disabled = not enabled
	button.pressed.connect(on_pressed)
	_command_box.add_child(button)


## 説明欄に書く。空なら見えなくするが、場所は残して画面が上下に動かないようにする
func _set_info(bbcode: String) -> void:
	_info.text = bbcode
	_info.get_parent().modulate.a = 0.0 if bbcode.is_empty() else 1.0


func _clear_buttons() -> void:
	# すぐ外す（消える前の古いボタンが、新しいボタンと一緒に並んで見えないように）
	for child in _command_box.get_children():
		_command_box.remove_child(child)
		child.queue_free()
	# 次の味方の技は、いちばん上から見せる
	if _command_scroll != null:
		_command_scroll.scroll_vertical = 0


func _log_line(text: String) -> void:
	_log.append_text(text + "\n")


func _show_banner(text: String, color: Color, upper: bool = false) -> void:
	# 敵の列と味方の列のあいだに出す（味方の名前やHPを隠さない）。空きが狭い画面では字を小さくする。
	# upper は敵の列に重ねて出す（成長のときは、味方の頭の上に伸びた能力を出すので、そこを空ける）
	var gap_top: float = _enemy_row.get_global_rect().end.y - global_position.y
	var gap_bottom: float = _party_row.get_global_rect().position.y - global_position.y
	if upper:
		# 勝ったあとの敵の列（もう倒れている）の上に出す
		gap_top = _enemy_row.get_global_rect().position.y - global_position.y
		gap_bottom = gap_top + 44.0
	_banner.add_theme_font_size_override("font_size", clampi(int(gap_bottom - gap_top) - 2, 20, 34))
	_banner.offset_top = gap_top
	_banner.offset_bottom = gap_bottom - size.y
	_banner.text = text
	_banner.add_theme_color_override("font_color", color)
	_banner.visible = true
	_banner.scale = Vector2.ONE
	_banner.pivot_offset = Vector2(size.x / 2.0, (gap_bottom - gap_top) / 2.0)
	var tween := create_tween()
	tween.tween_property(_banner, "scale", Vector2(1.15, 1.15), 0.12)
	tween.tween_property(_banner, "scale", Vector2.ONE, 0.18)


## 当たった演出: 白く光って一瞬止まり（ヒットストップ）、それから揺れ・のけぞり・火花・数字・音
func _play_hit(view, amount: int, intensity: float, linked: bool, big: bool, carried: String = "", hit_no: int = 0, hit_total: int = 0) -> void:
	var hit: Dictionary = _hit if not _hit.is_empty() else _hit_profile(null, null)
	var stop := _hitstop(intensity) * float(hit["stop"])
	# 見た目の段階（0: 通常攻撃 〜 3: 強い技）で土台の大きさが決まり、当たった強さで少し上下する
	var tier: int = int(hit.get("tier", 2))
	var fx_strength := clampf(FX_TIER_BASE[tier] + 0.3 * intensity + (0.15 if big else 0.0), 0.0, 1.0)
	var fx_color: Color = hit["color"]
	if linked:
		fx_color = fx_color.lerp(_chain_color, 0.55)
	elif big:
		fx_color = fx_color.lerp(BIG_HIT_COLOR, 0.5)
	view.flash = 1.0
	view.shake_scale = (0.8 + 1.6 * intensity) * float(hit["shake"])
	var pitch: float = float(hit["pitch"]) * randf_range(0.94, 1.06)
	Sfx.play(hit["sound"], pitch, 0.0 if hit["style"] != "shot" else -5.0)
	if big or linked:
		# 大ダメージと共鳴は、低い響きを重ねて重くする
		Sfx.play("heavy", (1.1 if linked else 0.95) * randf_range(0.97, 1.03), -5.0)
	var here: Vector2 = _spot(view)
	var ground: float = view.ground_offset()
	# 連撃は当たるたびに少しずらして、何回当たったかが見えるようにする
	var multi := hit_total > 1
	if multi:
		here += Vector2(-12.0 if hit_no % 2 == 1 else 12.0, -6.0 + 6.0 * ((hit_no - 1) % 3))
	var source := Vector2(0, 1)
	if hit.get("from") != null and hit["from"] != view:
		source = (_spot(hit["from"]) - here).normalized()
	if hit.get("beam", false) and hit.get("from") != null:
		var from: Vector2 = _spot(hit["from"])
		var beam := _spawn_fx(from, "beam", fx_color, fx_strength, 1, 0.3)
		beam.to = here - from
	elif hit["style"] == "shot" and tier >= 1 and hit.get("from") != null and hit["from"] != view:
		# 銃の技: 撃った側から当たった所まで、弾の光跡が走る（通常攻撃には出さない）
		var from: Vector2 = _spot(hit["from"])
		var tracer := _spawn_fx(from, "tracer", fx_color, fx_strength, int(hit["count"]), 0.22, tier)
		tracer.to = here - from
	# 術の属性（または共鳴が帯びた属性）の効果を重ねる。術そのものは強く、帯びた属性は少し控えめに
	var element: String = str(hit.get("element", ""))
	var element_strength := fx_strength
	var element_tier := tier
	if element == "" and carried != "":
		element = carried
		element_strength = fx_strength * 0.65
		element_tier = 1
	var tween := create_tween()
	tween.tween_interval(stop)
	tween.tween_callback(func():
		# 術は属性の効果が主役なので、形の効果は1段下げる
		var spell: bool = hit.get("element", "") != ""
		var main := _spawn_fx(here, hit["style"], fx_color, fx_strength * (0.7 if spell else 1.0), int(hit["count"]), 0.26 + 0.06 * tier + 0.12 * intensity, maxi(tier - 1, 0) if spell else tier)
		main.ground = ground
		main.from_dir = source
		main.mirror = multi and hit_no % 2 == 0
		# 技ごとの見た目の種類（蹴りの軌跡・波・光など）を重ねる
		var motif: String = str(hit.get("motif", ""))
		if motif != "":
			var m := MotifFx.new()
			m.setup(here, motif, fx_color, fx_strength, tier, str(hit.get("dir", "")))
			m.source = source
			m.ground = ground
			add_child(m)
			var mt := create_tween()
			mt.tween_property(m, "progress", 1.0, 0.4 + 0.08 * tier + 0.12 * intensity).from(0.0)
			mt.tween_callback(m.queue_free)
		if element != "":
			var el := _spawn_fx(here, element, fx_color, element_strength, 1, 0.42 + 0.08 * element_tier + 0.15 * intensity, element_tier)
			el.ground = ground
		if tier >= 3:
			# 強い技は、画面が技の色にふっと光る
			_flash(fx_color, 0.16, 0.14)
		_pop_damage(view, amount, intensity, linked, big, hit_no, hit_total)
		_screen_shake((3.0 + 11.0 * intensity + (5.0 if big else 0.0)) * float(hit["shake"]), 0.18 + 0.2 * intensity)
		if big:
			_flash(Color(1, 1, 1), 0.3, 0.18))
	tween.tween_property(view, "flash", 0.0, 0.22)
	tween.parallel().tween_property(view, "shake", 0.0, 0.3 + 0.2 * intensity).from(1.0)
	tween.parallel().tween_property(view, "knock", 0.0, 0.28).from((6.0 + 14.0 * intensity) * float(hit["knock"]))


## 当たり方を決める。技の hit を先に見て、無ければ使った人の武器の系統で決める
func _hit_profile(skill, actor_view) -> Dictionary:
	var custom: Dictionary = skill.hit if skill != null else {}
	var family: String = actor_view.unit.weapon_family if actor_view != null else ""
	var style: String = str(custom.get("style", FAMILY_STYLE.get(family, "strike")))
	var base: Dictionary = HIT_STYLES.get(style, HIT_STYLES["strike"])
	return {
		"style": style,
		"sound": base["sound"],
		"stop": base["stop"], "shake": base["shake"], "knock": base["knock"],
		"color": Color.from_string(str(custom.get("color", base["color"])), Color.WHITE),
		"pitch": float(custom.get("pitch", 1.0)),
		"count": int(custom.get("count", 1)),
		"scale": float(custom.get("scale", 1.0)),
		"beam": bool(custom.get("beam", false)),
		"motif": str(custom.get("motif", "")),
		"dir": str(custom.get("dir", "")),
		"element": skill.element if skill != null else "",
		"tier": _fx_tier(skill),
		"from": actor_view,
	}


## 技の見た目の段階。データ（技のIDと威力）だけで決まるので、技を足しても自動で並ぶ。
##   0: 通常攻撃（attack）と、技のない当たり
##   1〜3: 技の威力が battle_rules.json の fx_tier_power の境目（既定 [26, 38]）を超えるごとに1段上がる
func _fx_tier(skill) -> int:
	if skill == null or skill.id == "attack":
		return 0
	var bounds: Array = GameData.data.rules.get("fx_tier_power", [26, 38])
	var tier := 1
	for b in bounds:
		if skill.power >= float(b):
			tier += 1
	return mini(tier, 3)


## 効果を1つ出して、duration 秒で消す（hold があれば、出だしの形のまま先に止める）
func _spawn_fx(at: Vector2, style: String, color: Color, strength: float, count: int, duration: float, tier: int = 2, hold: float = 0.0) -> ImpactFx:
	var fx := ImpactFx.new()
	fx.setup(at, style, color, strength, count, tier)
	add_child(fx)
	var t := create_tween()
	if hold > 0.0:
		t.tween_interval(hold)
	t.tween_property(fx, "progress", 1.0, duration).from(0.0)
	t.tween_callback(fx.queue_free)
	return fx


## ダメージの数字。強い攻撃ほど大きく、ぽんと弾んで出る
func _pop_damage(view, amount: int, intensity: float, linked: bool, big: bool, hit_no: int = 0, hit_total: int = 0) -> void:
	# 上の列（敵）は、上に「何戦目か」の表示、下に名前とHPがあるので、数字は体の上に重ねて小さく跳ねさせる。
	# 下の列（味方）は、敵の列とのあいだの空きへ浮かび上がらせる
	var top_row: bool = battle.enemies.has(view.unit)
	var label := Label.new()
	label.text = str(amount) + ("!" if big else "")
	var font_size := roundi(22.0 + 22.0 * intensity + (8.0 if big else 0.0))
	if top_row:
		font_size = mini(font_size, 34)
	label.add_theme_font_size_override("font_size", font_size)
	var color: Color = RESONANCE_COLOR if linked else (BIG_HIT_COLOR if big else Color.WHITE)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	label.add_theme_constant_override("outline_size", 8 + roundi(4 * intensity))
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(label)
	label.reset_size()
	label.pivot_offset = label.size / 2.0
	var rise := 14.0 if top_row else 44.0
	var offset := Vector2(randf_range(-10, 10), -6.0 if top_row else -24.0)
	if hit_total > 1:
		# 連撃: 数字を横に並べ、その下に「1回目」「2回目」。最後の当たりで、列のあいだの右に回数と合計を出す
		offset = Vector2((hit_no - (hit_total + 1) / 2.0) * 40.0, offset.y)
		if hit_no == 1:
			_multi_total = 0
		_multi_total += amount
		_pop_tag(view, "%d回目" % hit_no, offset + Vector2(0, label.size.y / 2.0 + 2.0), Color(1, 0.95, 0.75), 14)
		if hit_no == hit_total:
			_show_multi_total(hit_total, _multi_total)
	var start_pos: Vector2 = _spot(view) - label.size / 2.0 + offset
	start_pos.y = _float_start_y(start_pos.y, rise)
	label.position = start_pos
	label.scale = Vector2.ONE * (1.9 if big else 1.5)
	var tween := create_tween()
	tween.tween_property(label, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(label, "position:y", start_pos.y - rise, 0.85).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(label, "modulate:a", 0.0, 0.3).set_delay(0.6)
	tween.tween_callback(label.queue_free)


## 連撃の「1回目」や合計の小さな札。offset は当たった所から
func _pop_tag(view, text: String, offset: Vector2, color: Color, font_size: int = 16, hold: float = 0.45) -> void:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	label.add_theme_constant_override("outline_size", 6)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(label)
	label.reset_size()
	label.pivot_offset = label.size / 2.0
	var start_pos: Vector2 = _spot(view) - label.size / 2.0 + offset
	start_pos.y = _float_start_y(start_pos.y, 20.0)
	label.position = start_pos
	label.scale = Vector2.ONE * 1.3
	var tween := create_tween()
	tween.tween_property(label, "scale", Vector2.ONE, 0.12)
	tween.parallel().tween_property(label, "position:y", start_pos.y - 20.0, 0.4 + hold)
	tween.parallel().tween_property(label, "modulate:a", 0.0, 0.25).set_delay(0.25 + hold)
	tween.tween_callback(label.queue_free)


## 浮かぶ文字の出だしの高さを決める。上の「何戦目か」の表示（FLOAT_TOP より上）に
## 浮かび切っても重ならないよう、はみ出す分だけ下げる
func _float_start_y(start_y: float, rise: float) -> float:
	return maxf(start_y, FLOAT_TOP + rise)


## 体の中心（この画面の中の座標）。画面が寄っている間もずれない
func _spot(view) -> Vector2:
	return get_global_transform().affine_inverse() * (view.get_global_transform() * view.body_center())


## 敵の列のすぐ下の高さ（この画面の中の座標）
func _between_rows_y() -> float:
	return (get_global_transform().affine_inverse() * (_enemy_row.get_global_transform() * Vector2(0, _enemy_row.size.y))).y + 2.0


## 味方の列で、体が始まる高さ（この画面の中の座標）
func _party_row_y() -> float:
	return (get_global_transform().affine_inverse() * (_party_row.get_global_transform() * Vector2(0, 8))).y


## 画面全体を揺らす
func _screen_shake(strength: float, duration: float) -> void:
	var tween := create_tween()
	tween.tween_method(func(k: float):
		_margin.position = Vector2(randf_range(-1, 1), randf_range(-1, 1)) * strength * k,
		1.0, 0.0, duration)
	tween.tween_callback(func(): _margin.position = Vector2.ZERO)


## 画面全体を一瞬光らせる
func _flash(color: Color, alpha: float, duration: float) -> void:
	_flash_rect.color = Color(color.r, color.g, color.b, alpha)
	create_tween().tween_property(_flash_rect, "color:a", 0.0, duration)


## 閃き・共鳴の名前を、帯ごと横から滑り込ませる（カットイン）
func _cut_in(title: String, sub: String, color: Color, hold: float) -> void:
	var width := size.x
	var band := Control.new()
	band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	band.size = Vector2(width, 96)
	band.position = Vector2(-width, (size.y - 240.0) / 2.0 - 48.0)
	add_child(band)
	var bg := ColorRect.new()
	bg.color = Color(0, 0, 0, 0.72)
	bg.size = band.size
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	band.add_child(bg)
	for y in [0.0, band.size.y - 4.0]:
		var line := ColorRect.new()
		line.color = color
		line.position = Vector2(0, y)
		line.size = Vector2(width, 4)
		line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		band.add_child(line)
	var label := Label.new()
	label.text = title + "\n" + sub
	label.size = band.size
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 28)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	label.add_theme_constant_override("outline_size", 8)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	band.add_child(label)
	var tween := create_tween()
	tween.tween_property(band, "position:x", 0.0, 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_interval(hold)
	tween.tween_property(band, "position:x", width, 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_callback(band.queue_free)


## 連撃の回数と合計。敵の列と味方の列のあいだ、右寄せに出す（共鳴の合計と同じ場所）
func _show_multi_total(hits: int, total: int) -> void:
	var label := Label.new()
	label.text = "%d回攻撃！ 合計 %d" % [hits, total]
	label.add_theme_font_size_override("font_size", 22)
	label.add_theme_color_override("font_color", BIG_HIT_COLOR)
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	label.add_theme_constant_override("outline_size", 8)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(label)
	label.reset_size()
	var y: float = _between_rows_y()
	if _combo_label.visible and _combo_label.modulate.a > 0.0:
		y += _combo_label.size.y + 4.0
	label.position = Vector2(size.x - label.size.x - 14.0, y)
	label.pivot_offset = Vector2(label.size.x, 0)
	var tween := create_tween()
	tween.tween_property(label, "scale", Vector2.ONE, 0.18).from(Vector2.ONE * 1.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_interval(0.7)
	tween.tween_property(label, "modulate:a", 0.0, 0.3)
	tween.tween_callback(label.queue_free)


## 共鳴の途中の一撃: 短い斬り跡1本と、相手ののけぞりと音だけ。次の人が来る前に消える。
## つながるほど（link）音が高く、斬り跡とのけぞりが大きくなる
func _play_link_hit(view, ev: Dictionary) -> void:
	var link := clampi(int(ev["chain_link"]), 1, 3)
	var pitch: float = float(_hit["pitch"]) * LINK_PITCH[link]
	Sfx.play(_hit["sound"], pitch, -2.0 if _hit["style"] != "shot" else -6.0)
	Sfx.play("link", LINK_PITCH[link], -7.0 + 2.0 * link)
	var spell: bool = str(_hit["element"]) != ""
	var color: Color = ELEMENT_COLORS.get(str(_hit["element"]), _chain_color)
	var stroke := _spawn_fx(_spot(view), "stroke", color, 0.12 + 0.1 * link, 1, 0.16, 0, 0.05)
	# 1回ごとに向きを変えて、別の一撃だと分かるようにする
	stroke.to = Vector2.from_angle(deg_to_rad(-38.0 if (link + int(ev.get("hit_no", 0))) % 2 == 1 else 38.0))
	if _hit["style"] == "shot" and not spell and _hit["from"] != null:
		stroke.to = (_spot(view) - _spot(_hit["from"])).normalized()
	_react(view, 8.0 + 4.0 * link, 0.06, 0.16)
	_screen_shake(2.0 + 1.5 * link, 0.12)
	_show_link_number(view, int(ev["amount"]), ev.get("weak", false))


## 当たった相手: 白く光って hold 秒止まり、back 秒で戻る
func _react(view, knock: float, hold: float, back: float) -> void:
	if _react_tween != null and _react_tween.is_valid():
		_react_tween.kill()
	view.flash = 1.0
	view.knock = knock * 0.4
	view.shake = 0.0
	_react_tween = create_tween()
	_react_tween.tween_interval(hold)
	_react_tween.tween_property(view, "knock", 0.0, back).from(knock).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_react_tween.parallel().tween_property(view, "flash", 0.0, back * 0.6)


## 共鳴の途中の数字。体に重ねず横に置き、次の当たりで入れ替える
func _show_link_number(view, amount: int, weak: bool) -> void:
	_drop_link_number()
	var label := Label.new()
	label.text = str(amount)
	label.add_theme_font_size_override("font_size", 24)
	label.add_theme_color_override("font_color", AWAKEN_COLOR if weak else Color.WHITE)
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	label.add_theme_constant_override("outline_size", 8)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(label)
	label.reset_size()
	var side: float = view.BODY_RADIUS * view.unit.size + 6.0
	var at: Vector2 = _spot(view)
	label.position = Vector2(at.x + side, at.y - label.size.y / 2.0)
	if label.position.x + label.size.x > size.x - 4.0:
		label.position.x = at.x - side - label.size.x
	label.pivot_offset = label.size / 2.0
	_link_number = label
	var tween := label.create_tween()
	tween.tween_property(label, "scale", Vector2.ONE, 0.08).from(Vector2.ONE * 1.4)
	tween.tween_property(label, "modulate:a", 0.0, 0.1).set_delay(0.3)
	tween.tween_callback(label.queue_free)


func _drop_link_number() -> void:
	if is_instance_valid(_link_number):
		_link_number.queue_free()
	_link_number = null


## 決めの一撃の前: 音も光も止めて、周りを暗くする。明るいのは最後の人と相手だけ。画面がゆっくり寄る
func _wind_up(target_view) -> void:
	_drop_link_number()
	pivot_offset = _spot(target_view)
	# 幕を、体や頭の上の印より手前に。相手と最後の人だけ、さらに手前に出す
	_flash_rect.z_index = 1
	target_view.z_index = 2
	_flash_rect.color = Color(0, 0, 0, 0)
	var tween := create_tween().set_parallel()
	tween.tween_property(_flash_rect, "color:a", FINISH_DARK, 0.1)
	tween.tween_property(self, "scale", Vector2.ONE * FINISH_ZOOM, FINISH_HOLD).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	if _actor_view != null:
		_actor_view.z_index = 2
		_actor_view.glow_color = _chain_color
		tween.tween_property(_actor_view, "lunge", -14.0, FINISH_HOLD * 0.8).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tween.tween_property(_actor_view, "glow", 0.7, FINISH_HOLD)
	await get_tree().create_timer(FINISH_HOLD).timeout


## 決めの一撃で止まる長さ（秒）。技の段階と人数が大きいほど長い
func _finish_stop(link: int) -> float:
	return 0.1 + 0.015 * int(_hit.get("tier", 0)) + (0.03 if link >= 3 else 0.0)


## 決めの一撃: 太い一筋が相手を貫いて止まり、いっぺんに晴れて、合計が出る。
## 技の段階とつながった人数（link）が大きいほど、筋が太く、揺れが大きい
func _play_finish(view, link: int) -> void:
	var grade: int = int(_hit["tier"]) + (2 if link >= 3 else 0)
	var stop := _finish_stop(link)
	var actor = _actor_view
	Sfx.play(_hit["sound"], float(_hit["pitch"]) * 0.9, 0.0)
	Sfx.play("finish", 1.0 - 0.03 * grade, -1.0 + 0.4 * grade)
	var stroke := _spawn_fx(_spot(view), "stroke", _chain_color, 0.5 + 0.1 * grade, 1, 0.24, 1, stop)
	stroke.z_index = 3
	stroke.to = Vector2.from_angle(deg_to_rad(-28.0))
	if actor != null:
		if _hit["style"] == "shot":
			# 銃は撃った向きに貫く
			stroke.to = (_spot(view) - _spot(actor)).normalized()
		actor.lunge = -20.0 if _hit["style"] == "shot" else 52.0
	_react(view, 24.0 + 3.0 * grade, stop, 0.3)
	scale = Vector2.ONE * (FINISH_ZOOM + 0.05)
	var tween := create_tween()
	tween.tween_interval(stop)
	tween.tween_callback(func():
		_screen_shake(10.0 + 2.0 * grade, 0.2))
	tween.tween_property(_flash_rect, "color:a", 0.0, 0.1)
	tween.parallel().tween_property(self, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	if actor != null:
		tween.parallel().tween_property(actor, "lunge", 0.0, 0.1)
		tween.parallel().tween_property(actor, "glow", 0.0, 0.1)
	# 合計は、筋が抜けて明るさが戻ってから出す
	tween.parallel().tween_callback(_show_total).set_delay(0.1)
	tween.tween_callback(func():
		_flash_rect.z_index = 0
		view.z_index = 0
		if actor != null:
			actor.z_index = 0)


## 火の嵐: 静まって暗くなり、炎の竜巻が左から右へ通り抜けて敵を巻き上げ、いっせいに落として合計を出す。
## 見せる主役は竜巻1つ。数字は、最後に合計だけ
func _play_storm(ev: Dictionary, hits: Array) -> void:
	_drop_link_number()
	_hide_chain_marks()
	_clear_targets()
	if _views.has(ev["actor"]):
		_views[ev["actor"]].set_ki(ev["ki"])
	_log_line("%s の %s" % [ev["actor_name"], ev["skill_name"]])
	var damages: Array = hits.filter(func(h): return h["type"] == "damage")
	var size_k := 0.0
	if not damages.is_empty():
		size_k = clampf((float(damages[0]["power"]) - 25.0) / 35.0, 0.0, 1.0)

	# 静まる: 加わった人と、巻き込まれる敵だけを明るく残す
	var casters: Array = _chain_members.filter(func(uid): return _views.has(uid)).map(func(uid): return _views[uid])
	var foes: Array = damages.map(func(h): return _views[h["target"]])
	var lit: Array = casters + foes
	_flash_rect.color = Color(0, 0, 0, 0)
	_flash_rect.z_index = 1
	for view in lit:
		view.z_index = 2
	pivot_offset = Vector2(size.x / 2.0, _between_rows_y())
	var hush := create_tween().set_parallel()
	hush.tween_property(_flash_rect, "color:a", FINISH_DARK, 0.1)
	hush.tween_property(self, "scale", Vector2.ONE * 1.06, FINISH_HOLD + STORM_SWEEP).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	for view in casters:
		view.glow_color = STORM_COLOR
		hush.tween_property(view, "glow", 0.7, FINISH_HOLD)
	await get_tree().create_timer(FINISH_HOLD).timeout

	# 竜巻が通り抜ける。まんなかで少しゆっくりになり、通った敵は巻き上がったまま回る
	var storm := StormFx.new()
	storm.strength = size_k
	storm.z_index = 3
	add_child(storm)
	Sfx.play("storm", 1.06 - 0.14 * size_k, 1.0)
	var ground := _between_rows_y() + 6.0
	var lifted: Dictionary = {}
	var sweep := create_tween()
	sweep.tween_method(func(p: float):
		storm.progress = p
		var x := lerpf(p, 0.5 + 4.0 * pow(p - 0.5, 3.0), 0.55)
		storm.position = Vector2(lerpf(-30.0, size.x + 30.0, x), ground)
		_margin.position = Vector2(randf_range(-1, 1), randf_range(-1, 1)) * (1.5 + 2.5 * size_k)
		for view in foes:
			if not lifted.has(view) and storm.position.x > _spot(view).x - 34.0:
				lifted[view] = true
				view.flash = 0.7
				view.shake_scale = 1.6
				var up := create_tween().set_parallel()
				up.tween_property(view, "knock", 30.0 + 10.0 * size_k, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
				up.tween_property(view, "shake", 0.55, STORM_SWEEP).from(1.0)
				up.tween_property(view, "flash", 0.0, 0.3),
		0.0, 1.0, STORM_SWEEP)
	await sweep.finished
	storm.queue_free()

	# いっせいに落ちる: ここで初めてHPが減り、明るさが戻る
	var fall := create_tween().set_parallel()
	for view in foes:
		view.shake = 0.0
		fall.tween_property(view, "knock", 0.0, 0.07).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await fall.finished
	Sfx.play("finish", 0.94 - 0.08 * size_k, 1.0)
	Sfx.play("thud", 0.8, -2.0)
	_screen_shake(14.0 + 8.0 * size_k, 0.26)
	var lost := 0
	var fallen: Array[String] = []
	for h in hits:
		match h["type"]:
			"damage":
				lost += int(h["amount"])
				_views[h["target"]].set_hp(h["hp"])
				_views[h["target"]].flash = 1.0
				_last_hit_amount = int(h["amount"])
			"down":
				fallen.append(str(h["target_name"]))
	_combo_total += lost
	_log_line("[color=#%s]　火の嵐が敵全体に 合計%d のダメージ[/color]" % [STORM_COLOR.to_html(false), lost])
	if not fallen.is_empty():
		_log_line("　%s は倒れた" % "、".join(PackedStringArray(fallen)))
	var clear := create_tween().set_parallel()
	clear.tween_property(_flash_rect, "color:a", 0.0, 0.1)
	clear.tween_property(self, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	for view in foes:
		clear.tween_property(view, "flash", 0.0, 0.2)
	for view in casters:
		clear.tween_property(view, "glow", 0.0, 0.15)
	clear.tween_callback(_show_total).set_delay(0.1)
	await get_tree().create_timer(0.8).timeout
	_flash_rect.z_index = 0
	for view in lit:
		view.z_index = 0
	_clear_combo()
	# 当たりと倒れた以外の出来事（外れた、目つきが変わったなど）は、いつもの見せ方で続ける
	for h in hits:
		if h["type"] not in ["damage", "down"]:
			_show_event(h)
			await get_tree().create_timer(_delay_for(h)).timeout


## 共鳴の合計。敵の列と味方の列のあいだのまん中に、1つだけ大きく出す
func _show_total() -> void:
	var gap := _party_row_y() - _between_rows_y()
	_combo_label.text = "合計 %d" % _combo_total
	_combo_label.add_theme_color_override("font_color", _chain_color)
	_combo_label.add_theme_font_size_override("font_size", clampi(roundi(gap * 0.64), 22, 40))
	_combo_label.reset_size()
	_combo_label.position = Vector2((size.x - _combo_label.size.x) / 2.0, _between_rows_y() + (gap - _combo_label.size.y) / 2.0 - 3.0)
	_combo_label.pivot_offset = _combo_label.size / 2.0
	_combo_label.visible = true
	_combo_label.modulate.a = 1.0
	var tween := create_tween()
	tween.tween_property(_combo_label, "scale", Vector2.ONE, 0.14).from(Vector2.ONE * 1.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_interval(0.34)
	tween.tween_property(_combo_label, "modulate:a", 0.0, 0.12)


## 共鳴の数を初めに戻し、順番の印を消す
func _clear_combo() -> void:
	_combo_hits = 0
	_combo_total = 0
	_end_chain()
	_last_hit_amount = 0


## 決めの一撃なしで共鳴が終わったとき（最後の人の攻撃が外れたなど）は、合計だけ出す
func _hide_combo() -> void:
	if _combo_hits >= 2:
		_show_total()
		Sfx.play("chime", 1.4)
	_clear_combo()


## 回復した量を緑の数字で浮かべる
## 共鳴に加わった人の頭の上に、攻撃した順番（1、2、3…）を出す
func _mark_chain(uid, order: int) -> void:
	if not _views.has(uid):
		return
	var view = _views[uid]
	if not _chain_uids.has(uid):
		_chain_uids.append(uid)
	view.glow_color = RESONANCE_COLOR
	view.glow = 0.8
	var badge := Label.new()
	badge.text = str(order)
	badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	badge.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	badge.add_theme_font_size_override("font_size", 20)
	badge.add_theme_color_override("font_color", Color(0.05, 0.1, 0.12))
	var style := StyleBoxFlat.new()
	style.bg_color = RESONANCE_COLOR
	style.set_corner_radius_all(15)
	style.set_border_width_all(2)
	style.border_color = Color(1, 1, 1)
	badge.add_theme_stylebox_override("normal", style)
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.size = Vector2(30, 30)
	badge.pivot_offset = badge.size / 2.0
	badge.position = _spot(view) + Vector2(-15, -66)
	add_child(badge)
	_chain_badges[uid] = badge
	create_tween().tween_property(badge, "scale", Vector2.ONE, 0.22).from(Vector2.ONE * 2.2) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## 共鳴に加わっていない同じ側の仲間を暗くして、誰と誰がつながっているかを見やすくする
func _dim_outside_chain(uids: Array) -> void:
	var side: Array = battle.party if battle.party.any(func(u): return u.uid == uids[0]) else battle.enemies
	for u in side:
		if _views.has(u.uid):
			var target_alpha := 1.0 if uids.has(u.uid) else 0.35
			create_tween().tween_property(_views[u.uid], "modulate:a", target_alpha, 0.2)


## 順番の印と光を消す（帯が抜けて、1人目が飛びこむとき）
func _hide_chain_marks() -> void:
	for uid in _chain_badges:
		var badge: Control = _chain_badges[uid]
		var tween := badge.create_tween()
		tween.tween_property(badge, "modulate:a", 0.0, 0.1)
		tween.tween_callback(badge.queue_free)
	_chain_badges.clear()
	for uid in _chain_uids:
		if _views.has(uid):
			create_tween().tween_property(_views[uid], "glow", 0.0, 0.1)
	_chain_uids.clear()


## 共鳴が終わったら、印を消して明るさを戻す
func _end_chain() -> void:
	_hide_chain_marks()
	for uid in _views:
		if _views[uid].modulate.a < 1.0:
			create_tween().tween_property(_views[uid], "modulate:a", 1.0, 0.15)


func _pop_heal(view, amount: int) -> void:
	var label := Label.new()
	label.text = "+%d" % amount
	label.add_theme_font_size_override("font_size", 28)
	label.add_theme_color_override("font_color", HEAL_COLOR)
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	label.add_theme_constant_override("outline_size", 8)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(label)
	label.reset_size()
	var start_pos: Vector2 = _spot(view) - label.size / 2.0 + Vector2(0, -20)
	label.position = start_pos
	var tween := create_tween()
	tween.tween_property(label, "position:y", start_pos.y - 40.0, 0.9).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(label, "modulate:a", 0.0, 0.3).set_delay(0.6)
	tween.tween_callback(label.queue_free)


## 浮かんで消える短い文字（かわした・受け流し！など）
func _pop_text(view, text: String, color: Color) -> void:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 22)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	label.add_theme_constant_override("outline_size", 8)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(label)
	label.reset_size()
	var start_pos: Vector2 = _spot(view) - label.size / 2.0 + Vector2(0, -24)
	start_pos.y = _float_start_y(start_pos.y, 34.0)
	label.position = start_pos
	var tween := create_tween()
	tween.tween_property(label, "position:y", start_pos.y - 34.0, 0.8).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(label, "modulate:a", 0.0, 0.3).set_delay(0.55)
	tween.tween_callback(label.queue_free)


## かばう人が仲間の前へ滑りこみ、少しして元の場所へ戻る（並びの中の位置は変えず、見た目だけずらす）
func _slide_to(view, ally) -> void:
	view.z_index = 1
	var tween := create_tween()
	tween.tween_property(view, "slide", (ally.global_position - view.global_position) + Vector2(0, -16.0), 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_interval(0.75)
	tween.tween_property(view, "slide", Vector2.ZERO, 0.2).set_trans(Tween.TRANS_QUAD)
	tween.tween_callback(func(): view.z_index = 0)


## 影縫いで大技が止まった: 影が足もとをとらえ、敵が固まる
func _play_pinned(view) -> void:
	var m := MotifFx.new()
	m.setup(_spot(view), "shadow", Color(0.69, 0.53, 1.0), 0.6, 2)
	m.ground = view.ground_offset()
	add_child(m)
	var mt := create_tween()
	mt.tween_property(m, "progress", 1.0, 0.8).from(0.0)
	mt.tween_callback(m.queue_free)
	view.glow_color = Color(0.55, 0.4, 1.0)
	create_tween().tween_property(view, "glow", 0.0, 0.9).from(1.2)
	_show_banner("大技を止めた！", Color(0.8, 0.68, 1.0))
	Sfx.play("chime", 0.7, -2.0)


## 守りを構えている味方の頭の上の印（ターンの終わりまで）
func _mark_guard(uid: String, text: String) -> void:
	if not _views.has(uid):
		return
	var view = _views[uid]
	# 受け流しと煙幕のように2つ重なったら、並べて出す
	var shown := "◆" + text
	if _guard_marks.has(uid) and is_instance_valid(_guard_marks[uid]):
		shown = _guard_marks[uid].text + " " + shown
		_guard_marks[uid].queue_free()
	var label := Label.new()
	label.text = shown
	label.add_theme_font_size_override("font_size", 12)
	label.add_theme_color_override("font_color", GUARD_COLOR)
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	label.add_theme_constant_override("outline_size", 6)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(label)
	label.reset_size()
	label.position = _spot(view) - Vector2(label.size.x / 2.0, 46)
	_guard_marks[uid] = label


## 大技を予告した敵の頭の上の印（その技を使うまで）
func _mark_warn(uid: String, text: String) -> void:
	_clear_warn(uid)
	var view = _views[uid]
	var label := Label.new()
	label.text = "▲" + text
	label.add_theme_font_size_override("font_size", 13)
	label.add_theme_color_override("font_color", WARN_COLOR)
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	label.add_theme_constant_override("outline_size", 6)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(label)
	label.reset_size()
	label.position = _spot(view) - Vector2(label.size.x / 2.0, 62)
	# 上の「何戦目か」に重ねない
	label.position.y = maxf(label.position.y, FLOAT_TOP)
	_warn_marks[uid] = label


func _clear_warn(uid: String) -> void:
	if _warn_marks.has(uid):
		if is_instance_valid(_warn_marks[uid]):
			_warn_marks[uid].queue_free()
		_warn_marks.erase(uid)
		# 構えの光も消す（ほかの演出で光っているときはそのまま）
		if _views.has(uid) and _views[uid].glow_color == WARN_COLOR:
			_views[uid].glow = 0.0


func _clear_guard_marks() -> void:
	for uid in _guard_marks:
		if is_instance_valid(_guard_marks[uid]):
			_guard_marks[uid].queue_free()
	_guard_marks.clear()


## 能力が伸びたことを示す文字を、少し遅らせて浮かべる
func _pop_growth(view, text: String, delay: float) -> void:
	# 1人ぶんの伸びを1枚にまとめ（2行まで）、体のすぐ上に出す。HPの数字や隣の仲間に重ならない
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size = Vector2(view.size.x, 0)
	label.add_theme_font_size_override("font_size", 14)
	label.add_theme_color_override("font_color", GROWTH_COLOR)
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	label.add_theme_constant_override("outline_size", 6)
	label.add_theme_constant_override("line_spacing", -2)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.modulate.a = 0.0
	add_child(label)
	label.size = Vector2(view.size.x, 0)
	label.reset_size()
	var body_top: float = _spot(view).y - UnitView.BODY_RADIUS * view.unit.size
	var start_pos := Vector2(view.global_position.x - global_position.x, body_top - label.size.y - 2.0)
	start_pos.y = _float_start_y(start_pos.y, 6.0)
	label.position = start_pos + Vector2(0, 6)
	var tween := create_tween()
	tween.tween_interval(delay)
	tween.tween_property(label, "modulate:a", 1.0, 0.12)
	tween.parallel().tween_property(label, "position:y", start_pos.y, 0.3)
	tween.tween_interval(1.3)
	tween.tween_property(label, "modulate:a", 0.0, 0.3)
	tween.tween_callback(label.queue_free)


## 結果の画面に出す、この戦闘で伸びた能力と今の値
func _growth_summary() -> String:
	# 手に入れた道具は記録に出るので、ここでは得意になった連携と、伸びた能力だけ
	var parts: Array[String] = [_growth_text()]
	if not _best_combos.is_empty():
		parts.push_front("[color=#%s]得意な連携:[/color] %s" % [RESONANCE_COLOR.to_html(false), "、".join(PackedStringArray(_best_combos))])
	return "\n".join(PackedStringArray(parts.filter(func(t): return t != "")))


func _growth_text() -> String:
	if _growth_items.is_empty():
		return ""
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
	# 気力の点を、技のボタンの判定と同じいまの値にそろえる
	for m in battle.party:
		_views[m.uid].set_ki(m.ki)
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

	_show_member_menu()


## いまの味方の技のボタンを出す。
## 並び順: よく使う技（熟練の多い順）→ 攻撃 → 回復の技 → 道具。
## 前のターンに選んだ技は縁取りで目立たせる。気力が足りない技は押せない
func _show_member_menu() -> void:
	var member = battle.party[_member_index]
	var data = GameData.data
	_accepting_input = true
	_set_active(member.uid)
	_show_targets()
	_prompt.text = "%sの技を選ぶ" % member.name
	_refresh_info()
	_clear_buttons()

	var last_choice := ""
	for c in _last_commands:
		if c["actor"] == member:
			last_choice = str(c.get("item", c.get("skill", "")))
	var progress = battle.progress
	# 全員で位置をそろえる:
	#   1段目 [前回と同じ] [戻る]（使えないときは押せないだけで、場所は空けておく）
	#   2段目 [攻撃] [傷薬]
	#   3段目から その味方の技を、覚えた順に（新しく閃いた技は後ろに足すので、前の技の位置は動かない）
	var can_repeat: bool = _commands.is_empty() and not _last_commands.is_empty()
	# 押せないときは、なぜ押せないかを下の段に出す
	var repeat_sub := ""
	if _last_commands.is_empty():
		repeat_sub = "2ターン目から使える"
	elif not _commands.is_empty():
		repeat_sub = "1人目を選ぶときだけ"
	_add_menu_button("前回と同じ", repeat_sub, _repeat_last, can_repeat, TOOL_BUTTON_SIZE, INFO_COLOR if can_repeat else null)
	if battle.practice and _commands.is_empty():
		_add_menu_button("やめる", "", func(): battle_finished.emit(false, "quit"), true, TOOL_BUTTON_SIZE)
	else:
		_add_menu_button("戻る", "", _back, not _commands.is_empty(), TOOL_BUTTON_SIZE)

	var item_ids: Array = data.items.keys()
	# お試し戦では、試したい火と風の術をいちばん上に出す（低い画面でもなぞらずに押せる）
	var first: Array = member.skills.filter(func(id): return battle.storm_on and BattleState.STORM_PAIR.has(data.skills[id].element))
	for skill_id in first:
		_add_skill_button(member, skill_id, last_choice)
	_add_skill_button(member, "attack", last_choice)
	if not item_ids.is_empty():
		_add_item_button(item_ids[0], last_choice)
	#   3段目 [防御] [その味方の守りの技]（全員同じ位置）
	var defenses: Array = member.skills.filter(func(id): return id != "attack" and not data.skills[id].defend.is_empty())
	defenses.sort_custom(func(a, b): return a == "guard" and b != "guard")
	for skill_id in defenses:
		_add_skill_button(member, skill_id, last_choice)
	for skill_id in member.skills:
		if skill_id != "attack" and not defenses.has(skill_id) and not first.has(skill_id):
			_add_skill_button(member, skill_id, last_choice)
	for k in range(1, item_ids.size()):
		_add_item_button(item_ids[k], last_choice)


func _add_skill_button(member, skill_id: String, last_choice: String) -> void:
	var skill = GameData.data.skills[skill_id]
	var usable: bool = battle.can_use(member, skill_id)
	var sub: String
	if not skill.defend.is_empty():
		# 守りの技: 効き目を短く。防御は気力を使わず、ためる
		sub = skill.short if skill.cost == 0 else "%s　気力%d" % [skill.short, skill.cost]
	elif skill.target == "ally":
		# 自分に使ったときの目安を出す（相手の最大HPで少し変わる）
		sub = "回復 約%d　気力%d" % [battle.heal_amount(member, skill, member), skill.cost]
	elif skill.target == "party":
		# 味方全員への術
		if skill.heal > 0 or skill.heal_ratio > 0.0:
			sub = "全員回復%s　気力%d" % ["・清め" if skill.cleanse else "", skill.cost]
		elif skill.buff.get("sight", false):
			sub = "全員の狙い%dターン　気力%d" % [int(skill.buff.get("turns", 3)), skill.cost]
		else:
			sub = "全員の素早さ+%d　気力%d" % [int(skill.buff.get("agility", 0)), skill.cost]
	elif skill.target == "all":
		sub = "%s威力%d　気力%d　全体" % [_element_prefix(skill), skill.power, skill.cost]
	elif skill_id == "attack":
		# 攻撃は気力を使わず、ためる
		sub = "威力%d　気力+%d" % [skill.power, int(GameData.data.rules.get("ki_gain_on_attack", 1))]
	else:
		sub = "%s威力%s　気力%d　%s" % [_element_prefix(skill), str(skill.power) + ("×%d" % skill.hits if skill.hits > 1 else ""), skill.cost, CHAIN_SHORT.get(skill.chain, "")]
		if skill.pin:
			# 影縫い: 威力より、大技を止めることが大事なので、それを出す
			sub = "大技を止める　気力%d　%s" % [skill.cost, CHAIN_SHORT.get(skill.chain, "")]
	var storm := _completes_storm(skill)
	if storm:
		sub = "火の嵐になる　気力%d" % skill.cost
	elif battle.storm_on and BattleState.STORM_PAIR.has(skill.element):
		# 火の嵐は技の型に関係なくつながるので、型は出さない
		sub = "%s威力%d　気力%d" % [_element_prefix(skill), skill.power * skill.hits, skill.cost]
	if not usable:
		sub = "気力が足りない（%d）" % skill.cost
	var title: String = battle.skill_name(member, skill) + (" ★" if _can_awaken_from(member, skill_id) else "")
	var accent: Variant = AWAKEN_COLOR if skill_id == last_choice else null
	if storm and usable:
		accent = STORM_COLOR
	_add_menu_button(title, sub, _on_skill_chosen.bind(skill_id), usable, SKILL_BUTTON_SIZE, accent)


## この技を選ぶと火の嵐になるか（先に選んだ味方が、火と風のもう片方を使う）
func _completes_storm(skill) -> bool:
	if not battle.storm_on or skill.target != "single" or not BattleState.STORM_PAIR.has(skill.element):
		return false
	return _commands.any(func(c):
		return c.has("skill") and GameData.data.skills[c["skill"]].element == BattleState.STORM_PAIR[skill.element])


## 術の属性を「火 」のように前に付ける（属性なしは空）
func _element_prefix(skill) -> String:
	if skill == null or skill.element == "":
		return ""
	return str(GameData.data.rules.get("element_names", {}).get(skill.element, "")) + " "


## 敵の弱点・耐性の短い文（例: 弱点 火・耐性 水）
func _element_note(unit) -> String:
	if battle.practice:
		return ""
	# 弱点・耐性は、その属性で一度突くまで「？」で隠す（見つけたら、その敵の種類ではずっと出す）
	var names: Dictionary = GameData.data.rules.get("element_names", {})
	var parts: Array[String] = []
	for pair in [["弱点", unit.weak], ["耐性", unit.resist]]:
		var list: Array = pair[1]
		if list.is_empty():
			continue
		var shown: Array[String] = []
		var hidden := false
		for e in list:
			if RunState.knows_element(unit.def_id, str(e)):
				shown.append(str(names.get(e, e)))
			else:
				hidden = true
		if hidden:
			shown.append("？")
		parts.append(str(pair[0]) + " " + "・".join(PackedStringArray(shown)))
	return "、".join(PackedStringArray(parts))


## 味方の頭の上の状態と補助（毒・凍え・追風・鷹目）を出し直す
func _refresh_status_marks() -> void:
	for m in battle.party:
		if _views.has(m.uid):
			_views[m.uid].status_text = battle.status_text(m)


func _add_item_button(item_id: String, last_choice: String) -> void:
	var item = GameData.data.items[item_id]
	var count: int = battle.progress.item_count(item_id)
	var accent: Variant = AWAKEN_COLOR if item_id == last_choice else null
	var member = battle.party[_member_index]
	_add_menu_button("%s ×%d" % [item.name, count], "回復 約%d" % (item.heal + roundi(item.heal_ratio * member.max_hp)),
		_on_item_chosen.bind(item_id), count > 0, SKILL_BUTTON_SIZE, accent)


## この技を使い続けると、まだ覚えていない技を閃くことがあるか
func _can_awaken_from(member, skill_id: String) -> bool:
	if battle.practice:
		return false
	for v in GameData.data.derivations:
		if v.from == skill_id and (v.family == "" or v.family == member.weapon_family) and not member.skills.has(v.to) \
				and Awakening.available_here(v, battle.dungeon_id):
			return true
	return false


## 2行のボタン（上に名前、下に小さく説明）。accent を渡すと縁取りする
func _add_menu_button(title: String, sub: String, on_pressed: Callable, enabled: bool, min_size: Vector2, accent: Variant = null) -> void:
	var button := Button.new()
	button.custom_minimum_size = min_size
	button.mouse_filter = Control.MOUSE_FILTER_PASS
	button.focus_mode = Control.FOCUS_NONE
	_command_scroll.visible = true
	button.disabled = not enabled
	button.pressed.connect(on_pressed)
	if accent != null:
		var style := StyleBoxFlat.new()
		style.bg_color = Color(0.22, 0.22, 0.26)
		style.set_corner_radius_all(4)
		style.set_border_width_all(2)
		style.border_color = accent
		button.add_theme_stylebox_override("normal", style)
	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 0)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(box)
	var top := Label.new()
	top.text = title
	top.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	top.add_theme_font_size_override("font_size", 16)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(top)
	var bottom := Label.new()
	bottom.text = sub
	bottom.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bottom.add_theme_font_size_override("font_size", 11)
	bottom.modulate = Color(1, 1, 1, 0.7)
	bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if sub != "":
		box.add_child(bottom)
	if not enabled:
		box.modulate = Color(1, 1, 1, 0.45)
	_command_box.add_child(button)


func _on_skill_chosen(skill_id: String) -> void:
	var member = battle.party[_member_index]
	# 押せない（気力が足りない）技は選ばない。表示と判定は battle.can_use でそろえている
	if not battle.can_use(member, skill_id):
		return
	if GameData.data.skills[skill_id].target == "ally":
		_choose_ally({"actor": member, "skill": skill_id})
		return
	_commands.append({"actor": member, "skill": skill_id, "target": _target_of(member)})
	_next_member()


func _on_item_chosen(item_id: String) -> void:
	var member = battle.party[_member_index]
	_choose_ally({"actor": member, "item": item_id})


## 回復する味方を選ぶ。HPの割合が低い味方ほど先に並べ、HPを色で見せる
func _choose_ally(command: Dictionary) -> void:
	var data = GameData.data
	var what: String = data.items[command["item"]].name if command.has("item") else data.skills[command["skill"]].name
	_prompt.text = "%s を誰に使いますか" % what
	_hide_targets()
	_clear_targets()
	var desc: String = data.items[command["item"]].desc if command.has("item") else data.skills[command["skill"]].desc
	_set_info(desc)
	_clear_buttons()
	var allies: Array = battle.alive(battle.party)
	allies.sort_custom(func(a, b): return float(a.hp) / a.max_hp < float(b.hp) / b.max_hp)
	for ally in allies:
		var chosen: Dictionary = command.duplicate()
		chosen["target"] = ally
		var ratio: float = float(ally.hp) / ally.max_hp
		var accent: Variant = Color(0.95, 0.35, 0.3) if ratio < 0.25 else (Color(0.95, 0.8, 0.3) if ratio < 0.5 else null)
		_add_menu_button(ally.name, "HP %d / %d" % [ally.hp, ally.max_hp], _on_ally_chosen.bind(chosen), true, ALLY_BUTTON_SIZE, accent)
	_add_menu_button("戻る", "技を選び直す", _show_member_menu, true, ALLY_BUTTON_SIZE)


func _on_ally_chosen(command: Dictionary) -> void:
	_commands.append(command)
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
	var items_left: Dictionary = battle.progress.items.duplicate()
	for member in battle.alive(battle.party):
		var command := {"actor": member, "skill": "attack", "target": _target_of(member)}
		for c in _last_commands:
			if c["actor"] != member:
				continue
			if c.has("item"):
				# 道具は残っていれば同じ味方に（倒れていたら一番弱った味方に）
				if int(items_left.get(c["item"], 0)) > 0:
					items_left[c["item"]] = int(items_left[c["item"]]) - 1
					command = {"actor": member, "item": c["item"], "target": c["target"]}
			elif battle.can_use(member, c["skill"]):
				var ally_skill: bool = GameData.data.skills[c["skill"]].target == "ally"
				command = {"actor": member, "skill": c["skill"], "target": c["target"] if ally_skill else _target_of(member)}
			elif battle.storm_on:
				# お試し戦: 気力が足りなければ、同じ属性の使える術のうち、いちばん強いものにする（火の嵐が途切れない）
				var best := ""
				for id in member.skills:
					var sk = GameData.data.skills[id]
					if sk.element != "" and sk.element == GameData.data.skills[c["skill"]].element and battle.can_use(member, id) \
							and (best == "" or sk.power * sk.hits > GameData.data.skills[best].power * GameData.data.skills[best].hits):
						best = id
				if best != "":
					command["skill"] = best
		_commands.append(command)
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
	if battle.storm_on:
		lines.append("[color=#%s]同じターンに火の術と風の術で「火の嵐」[/color]" % STORM_COLOR.to_html(false))
	# 大技の予告や霧が出ているときは、いちばん上に
	for note in battle.telegraph_notes():
		var sk = note["skill"]
		lines.append("[color=#%s]▲ 次は%sの%sが来る。%s[/color]" % [
			WARN_COLOR.to_html(false), note["actor"].name, sk.name if sk != null else "大技", note["hint"]])
	for e in battle.fogged_next():
		lines.append("[color=#%s]▲ 霧で%sが見えにくい。このターン、攻撃は半分ほど外れる[/color]" % [
			WARN_COLOR.to_html(false), e.name])
	var hz: Dictionary = battle.hazard_next()
	if not hz.is_empty():
		var what: String = "落盤が来る" if hz.get("kind", "") == "rockfall" else "吹雪"
		lines.append("[color=#%s]▲ このターンは%s。%s[/color]" % [WARN_COLOR.to_html(false), what, str(hz.get("hint", ""))])
	for e in battle.burrowed_next():
		lines.append("[color=#%s]▲ %sは地中。このターン、攻撃は当たらない（守って気力をためる好機）[/color]" % [WARN_COLOR.to_html(false), e.name])
	for e in battle.exposed_next():
		lines.append("[color=#%s]▲ %sが飛び出してくる。このターンは無防備（受けるダメージ%.1f倍）[/color]" % [
			WARN_COLOR.to_html(false), e.name, float(e.gimmick["burrow"].get("exposed", 1.5))])
	var target_name: String = target.name if target != null else "-"
	if target != null and battle.is_covered(target):
		target_name += "（木箱の陰。先に木箱に当たる）"
	elif target != null and battle.is_shielded(target):
		target_name += "（結晶の守りでダメージが大きく減る）"
	if target != null and _element_note(target) != "":
		target_name += "　[color=#%s]%s[/color]" % [AWAKEN_COLOR.to_html(false), _element_note(target)]
	# 狙いの変え方は、最初のターンだけ添える
	var hint := "（敵を押すと変わる）" if battle.alive(battle.enemies).size() > 1 and battle.turn == 0 else ""
	lines.append("狙い: [b]%s[/b]%s" % [target_name, hint])
	# ボスの腕を狙っているときは、壊すと止まる技を添える（行は増やさない）
	var arm_note := "　　壊すと「%s」が止まる" % battle.arm_skill_name(target) if target != null and battle.arm_skill_name(target) != "" else ""
	lines.append("気力 [color=#%s]%d / %d[/color]%s" % [INFO_COLOR.to_html(false), member.ki, member.max_ki, arm_note])
	_set_info("\n".join(PackedStringArray(lines)))


# --- ターンの実行と表示 -------------------------------------------------

func _run_turn() -> void:
	_clear_buttons()
	# ターンの進行中は技の欄が空なので隠し、その高さを戦闘の記録に回す（読める行が増える）
	_command_scroll.visible = false
	_prompt.text = ""
	_last_commands = _commands.duplicate()
	var events: Array = _arrange_chains(battle.resolve_turn(_commands))
	var i := -1
	while i + 1 < events.size():
		i += 1
		var ev: Dictionary = events[i]
		if ev["type"] == "action" and ev.get("storm", false):
			# 火の嵐: 敵全員への当たりをまとめて、1つの出来事として見せる
			var hits: Array = []
			while i + 1 < events.size() and events[i + 1].get("storm", false):
				i += 1
				hits.append(events[i])
			await _play_storm(ev, hits)
			continue
		# 連携に加わる一撃か（加わるなら、構えの間を置かずに飛びこむ）
		_link_next = ev.get("chain_action", false)
		# 連携の途中の当たりか（途中なら間を詰めて、次の人へつなぐ）
		var link_soon: bool = ev.get("chain_hit", false) and not ev.get("chain_end", false)
		if ev.get("chain_finish", false):
			await _wind_up(_views[ev["target"]])
		_show_event(ev)
		await get_tree().create_timer(_delay_for(ev, link_soon)).timeout
		_banner.visible = false
		# 連携の最後の一撃のあと: 合計を見せてから次へ
		if ev.get("chain_end", false):
			var shown := _combo_hits >= 2
			# 決めの一撃では、合計はもう出ている
			var landed: bool = ev.get("chain_finish", false)
			if not landed:
				_hide_combo()
			if shown and not landed:
				await get_tree().create_timer(0.55).timeout
			if landed:
				_clear_combo()
	_clear_targets()
	_hide_combo()
	scale = Vector2.ONE

	if battle.outcome == BattleState.Outcome.ONGOING:
		_begin_command_input()
	else:
		_show_result()


## 計算では「1人目の行動 → ダメージ → 2人目の行動 → 共鳴 → ダメージ …」の順に並ぶ。
## 見せるときは、連携が決まった時点で1人目の前に「連携！」（chain_start）を出し、参加する全員が順に攻撃するように並べ直す。
## 2人目からの共鳴は、その人の行動（と、その前の閃き）の前に移して「受け渡し」として見せる。
## 連携に加わる行動には chain_action、そのダメージには chain_hit を付ける（ほかの印は下を見る）
func _arrange_chains(events: Array) -> Array:
	# 2人目からの共鳴を、その人の行動の前へ
	var result: Array = []
	for ev in events:
		if ev["type"] == "resonance" and not result.is_empty() and result[-1]["type"] == "action":
			var at: int = result.size() - 1
			var actor = result[at]["actor"]
			if at > 0 and result[at - 1]["type"] == "awaken" and result[at - 1]["actor"] == actor:
				at -= 1
			result.insert(at, ev)
		else:
			result.append(ev)
	# 連携ごとに、1人目の行動の前に「連携！」を入れる。最後までつながった人数で出す
	var k := 0
	while k < result.size():
		var ev: Dictionary = result[k]
		if ev["type"] == "resonance" and int(ev["count"]) == 2:
			var last: Dictionary = ev
			for j in range(k + 1, result.size()):
				var other: Dictionary = result[j]
				if other["type"] != "resonance":
					continue
				if int(other["count"]) == 2:
					break
				if other["actor_uids"][0] == ev["actor_uids"][0]:
					last = other
			var first_uid = ev["actor_uids"][0]
			var a := k - 1
			while a >= 0 and not (result[a]["type"] == "action" and result[a]["actor"] == first_uid):
				a -= 1
			if a >= 0:
				if a > 0 and result[a - 1]["type"] == "awaken" and result[a - 1]["actor"] == first_uid:
					a -= 1
				result.insert(a, {
					"type": "chain_start", "count": last["count"],
					"actor_uids": last["actor_uids"], "actor_names": last["actor_names"],
					"skill_names": last["skill_names"], "target": last["target"],
					"elements": last.get("elements", []), "storm": last.get("storm", false),
				})
				k += 1
		k += 1
	# 連携に加わる行動とダメージに印を付ける。
	#   chain_link   : 何人目の一撃か（1、2、3）
	#   chain_end    : 連携の最後の出来事（当たりか、外れ）。ここで印と合計を片づける
	#   chain_finish : 決めの一撃。最後の人の最後の当たり（連撃なら最後の1回、途中で倒れたらその1回）。
	#                  最後の人の攻撃が外れたら、決めは付かない
	#   chain_finisher: 決めの一撃を出す行動。すぐには飛びこまず、静まってから当てる
	var pending := false
	var action: Dictionary = {}
	var links := 0
	var last_event := -1
	var last_hit := -1
	var last_hit_link := 0
	for idx in result.size() + 1:
		var ev: Dictionary = result[idx] if idx < result.size() else {"type": "chain_start"}
		match ev["type"]:
			"chain_start", "resonance":
				if ev["type"] == "chain_start":
					# 前の連携を締める
					if last_event >= 0:
						result[last_event]["chain_end"] = true
						if last_hit == last_event and last_hit_link == links and links >= 2:
							result[last_hit]["chain_finish"] = true
							if int(result[last_hit].get("hit_no", 0)) <= 1:
								action["chain_finisher"] = true
					links = 0
					last_event = -1
					last_hit = -1
				pending = true
			"action":
				action = ev if pending else {}
				if pending:
					links += 1
					ev["chain_action"] = true
				pending = false
				if ev.get("storm", false):
					# 火の嵐がこの共鳴の締め。片づけも _play_storm がする
					last_event = -1
			"damage", "miss":
				# 毒や落盤など、連携の相手でない当たりは数えない
				if not action.is_empty() and ev["target"] == action["target"] and not ev.get("poison", false):
					last_event = idx
					if ev["type"] == "damage":
						ev["chain_hit"] = true
						ev["chain_link"] = links
						last_hit = idx
						last_hit_link = links
	# 影縫いの知らせは、共鳴の途中に割りこませず、共鳴が片づいてから出す（その共鳴で倒れたら出さない）
	for idx in range(result.size() - 1, -1, -1):
		var ev: Dictionary = result[idx]
		if not (ev.get("pinned", false) or ev["type"] == "pin_resist"):
			continue
		var down := false
		for j in range(idx + 1, result.size()):
			if result[j]["type"] == "chain_start":
				break
			down = down or (result[j]["type"] == "down" and result[j]["target"] == ev["actor"])
			if result[j].get("chain_end", false):
				down = down or (j + 1 < result.size() and result[j + 1]["type"] == "down" and result[j + 1]["target"] == ev["actor"])
				if down:
					ev = ev.duplicate()
					ev["pinned"] = false
				result.insert(j + 1, ev)
				result.remove_at(idx)
				break
	return result


## 出来事のあとの間。ダメージは当たった瞬間の止まり（ヒットストップ）のぶん長くする
## 共鳴の最中（link_soon: すぐあとに共鳴でつながる行動が来る、_link_next: この行動が共鳴でつながる）は間を詰める
func _delay_for(ev: Dictionary, link_soon: bool = false) -> float:
	var base: float = DELAYS.get(ev["type"], 0.3)
	match ev["type"]:
		"growth":
			# 歩くダンジョンでは、戻った先でも伸びた能力を出すので短く
			if _context.get("walk", false) and not _context.get("boss", false):
				base = 1.2
		"action":
			# 共鳴でつながる一撃と銃は、構えの間を置かずにすぐ当てる
			if ev.get("chain_finisher", false):
				return 0.0
			if _link_next or (not ev.get("support", false) and _hit.get("style", "") == "shot"):
				base = 0.05
		"chain_start":
			# 「連携！」の帯を読ませてから、1人目が飛びこむ
			base = RESONANCE_FIRST_HOLD
		"resonance":
			# 次の人の番。間を置かずに畳みかける
			base = 0.06
		"damage":
			if ev.get("chain_finish", false):
				# 決めの一撃: 止まってから晴れ、合計を読ませる
				return _finish_stop(int(ev["chain_link"])) + 0.7
			if link_soon:
				base = 0.08
			elif int(ev.get("hit_no", 0)) < int(ev.get("hit_total", 0)):
				# 連撃の途中: 間を短くして、たたみかけるように続けて当てる
				base = 0.22
	if ev["type"] == "damage":
		# 共鳴の途中は当たりの止まりも半分にして、続けざまに当てる
		base += _hitstop(_intensity(ev)) * float(_hit.get("stop", 1.0)) * (0.5 if link_soon else 1.0)
	return base


## ダメージの強さ（0〜1）。相手の最大HPのどれだけを削ったかと、技の威力で決める
func _intensity(ev: Dictionary) -> float:
	var ratio: float = float(ev["amount"]) / maxf(float(ev.get("max_hp", 100)), 1.0)
	var by_power: float = (float(ev.get("power", 10)) - 8.0) / 24.0
	return clampf(ratio * 2.2 + by_power * 0.5, 0.05, 1.0)


func _hitstop(intensity: float) -> float:
	return lerpf(HITSTOP_MIN, HITSTOP_MAX, intensity)


func _show_event(ev: Dictionary) -> void:
	match ev["type"]:
		"turn_start":
			_log_line("-- ターン %d --" % ev["turn"])
		"awaken":
			_learned.append([ev["actor_name"], ev["skill_name"]])
			var view = _views[ev["actor"]]
			view.glow_color = AWAKEN_COLOR
			# 溜め: 画面を暗くして光を集め、弾けたところで技の名前を出す
			Sfx.play("charge")
			var tween := create_tween()
			tween.tween_property(_flash_rect, "color", Color(0, 0, 0, 0.5), 0.3).from(Color(0, 0, 0, 0))
			tween.parallel().tween_property(view, "glow", 1.4, 0.3).from(0.0)
			tween.tween_callback(func():
				Sfx.play("awaken")
				_flash(Color(1.0, 0.95, 0.75), 0.75, 0.35)
				_cut_in("閃き！", ev["skill_name"], AWAKEN_COLOR, 1.15))
			tween.tween_property(view, "glow", 0.0, 1.0)
			_log_line("[color=#%s]★ %s は %s から %s を閃いた！[/color]" % [
				AWAKEN_COLOR.to_html(false), ev["actor_name"], ev["from_name"], ev["skill_name"]])
		"action":
			if _warn_marks.has(ev["actor"]):
				_clear_warn(ev["actor"])
				if typeof(ev["target"]) == TYPE_STRING:
					_clear_warn(ev["target"])
			if ev.has("ki") and _views.has(ev["actor"]):
				_views[ev["actor"]].set_ki(ev["ki"])
			_clear_targets()
			var view = _views[ev["actor"]]
			if ev.get("support", false):
				# 回復: 踏み込まず、緑に光る
				_hit = {}
				view.glow_color = HEAL_COLOR
				create_tween().tween_property(view, "glow", 0.0, 0.6).from(0.9)
				Sfx.play("heal_cast")
				_log_line("%s の %s → %s" % [ev["actor_name"], ev["skill_name"], ev["target_name"]])
				return
			if ev["target"] == "all":
				# 全体攻撃: 相手側の生きている全員に印を付ける
				var foes: Array = battle.enemies if battle.party.has(view.unit) else battle.party
				for u in foes:
					if u.is_alive():
						_views[u.uid].targeted = true
				_show_banner(ev["skill_name"], Color(1.0, 0.55, 0.45))
			elif not _link_next:
				_views[ev["target"]].targeted = true
			var skill = GameData.data.skills.get(ev["skill"])
			var power: int = skill.power if skill != null else 10
			_hit = _hit_profile(skill, view)
			var tween := create_tween()
			_actor_view = view
			if _link_next:
				_hide_chain_marks()
			if ev.get("chain_finisher", false):
				# 決めの一撃: _wind_up で静まってから当てる
				tween.tween_interval(0.01)
			elif _link_next:
				# 共鳴でつながる一撃: 前の攻撃に間髪入れず飛びこむ（光の筋は出さず、体の動きで見せる）
				tween.tween_property(view, "lunge", 52.0 if _hit["style"] != "shot" else -10.0, 0.05).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
				tween.tween_interval(0.05)
				tween.tween_property(view, "lunge", 0.0, 0.14)
				Sfx.play("swing", 1.3 * _hit["pitch"], -2.0)
			elif _hit["style"] == "shot":
				# 銃は踏み込まず、撃った反動で少し下がる（撃つ側には光を出さない）
				tween.tween_property(view, "lunge", -8.0, 0.05)
				tween.tween_property(view, "lunge", 0.0, 0.2)
				Sfx.play("shot", _hit["pitch"] * randf_range(0.95, 1.05), -2.0)
			else:
				# 技が強いほど大きく振りかぶって踏み込む
				var reach := 14.0 + clampf((power - 10) * 0.8, 0.0, 14.0)
				tween.tween_property(view, "lunge", -6.0 - reach * 0.25, 0.07)
				tween.tween_property(view, "lunge", reach, 0.07).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
				tween.tween_property(view, "lunge", 0.0, 0.16)
				Sfx.play("swing", randf_range(0.9, 1.15) * (1.0 if power < 16 else 0.85) * _hit["pitch"], -4.0)
			_log_line("%s の %s → %s" % [ev["actor_name"], ev["skill_name"], ev["target_name"]])
		"defend":
			# 守りを構えた: 青白く光り、ターンの終わりまで頭の上に印を出す
			if _views.has(ev["actor"]):
				var dview = _views[ev["actor"]]
				dview.set_ki(ev["ki"])
				dview.glow_color = GUARD_COLOR
				create_tween().tween_property(dview, "glow", 0.0, 0.6).from(1.0)
			Sfx.play("heal_cast", 0.8, -4.0)
			if ev["kind"] == "smoke":
				# 煙幕: 自分だけ煙に隠れる（数ターン続く）
				_flash(Color(0.75, 0.75, 0.8), 0.25, 0.4)
				_mark_guard(ev["actor"], "%s 残り%d" % [ev["skill_name"], ev["turns"]])
				_log_line("[color=#%s]%s は %s に隠れた（%dターン狙われにくい）[/color]" % [GUARD_COLOR.to_html(false), ev["actor_name"], ev["skill_name"], ev["turns"]])
			elif ev["kind"] == "ward":
				# 岩の守り: 味方全員に印
				for m in battle.party:
					if m.is_alive():
						_mark_guard(m.uid, ev["skill_name"])
				_screen_shake(3.0, 0.3)
				_log_line("[color=#%s]%s の %s。味方全員が守られた[/color]" % [GUARD_COLOR.to_html(false), ev["actor_name"], ev["skill_name"]])
			else:
				_mark_guard(ev["actor"], ev["skill_name"])
				_log_line("[color=#%s]%s は %s[/color]" % [GUARD_COLOR.to_html(false), ev["actor_name"], ev["skill_name"]])
		"miss":
			var mview = _views[ev["target"]]
			_drop_link_number()
			if ev.get("burrow", false):
				# 地中に潜った敵への攻撃は当たらない
				_pop_text(mview, "地中にいる", Color(0.85, 0.75, 0.6))
				Sfx.play("swing", 1.4, -6.0)
				_log_line("　%s は地中にいて、攻撃が当たらない" % ev["target_name"])
				return
			if ev.get("fog", false):
				# 霧に隠れた敵への攻撃が外れた
				_pop_text(mview, "霧で外れた", Color(0.8, 0.85, 0.9))
				Sfx.play("swing", 1.4, -6.0)
				_log_line("　霧で見失い、%s への攻撃は外れた" % ev["target_name"])
				return
			# 煙幕に隠れた味方への攻撃が外れた
			_pop_text(mview, "かわした", GUARD_COLOR)
			create_tween().tween_property(mview, "knock", 0.0, 0.3).from(-10.0)
			Sfx.play("swing", 1.4, -6.0)
			_log_line("　煙で狙いがそれて、%s への攻撃は外れた" % ev["target_name"])
		"parry":
			var pview = _views[ev["target"]]
			if ev.get("kind", "parry") == "veil":
				# 影潜み: 影に沈んでよける
				_pop_text(pview, "影に沈んだ", Color(0.75, 0.6, 1.0))
				create_tween().tween_property(pview, "self_modulate:a", 1.0, 0.35).from(0.15)
				Sfx.play("swing", 1.5, -6.0)
				_log_line("[color=#%s]　%s は影に沈んで攻撃をよけた[/color]" % [GUARD_COLOR.to_html(false), ev["target_name"]])
			elif ev.get("kind", "parry") == "stance":
				# 構え: よけて打ち返す
				_pop_text(pview, "見切った！", Color(1.0, 0.8, 0.5))
				create_tween().tween_property(pview, "knock", 0.0, 0.3).from(-14.0)
				Sfx.play("swing", 1.3, -5.0)
				_log_line("[color=#%s]　%s は攻撃をよけた[/color]" % [GUARD_COLOR.to_html(false), ev["target_name"]])
			else:
				_pop_text(pview, "受け流し！", Color(0.75, 0.9, 1.0))
				_flash(Color(0.8, 0.9, 1.0), 0.3, 0.15)
				_spawn_fx(_spot(pview), "slash", Color(0.85, 0.95, 1.0), 0.6, 2, 0.3)
				Sfx.play("chime", 1.3, -4.0)
				_log_line("[color=#%s]　%s は攻撃を受け流した（無傷）[/color]" % [GUARD_COLOR.to_html(false), ev["target_name"]])
		"cover":
			# かばう: 狙われた仲間の前へ飛び出す（このあとのダメージは、かばった人に来る）
			var cview = _views[ev["actor"]]
			var saved = _views[ev["target"]]
			saved.targeted = false
			cview.targeted = true
			_slide_to(cview, saved)
			_pop_text(cview, "かばった！", GUARD_COLOR)
			# 「かばう」の印と重ならないよう、文字が消えるまで印を隠す
			var mark = _guard_marks.get(ev["actor"])
			if is_instance_valid(mark):
				mark.visible = false
				mark.create_tween().tween_callback(func(): mark.visible = true).set_delay(0.85)
			Sfx.play("swing", 0.8, -2.0)
			_log_line("[color=#%s]　%s が %s をかばった[/color]" % [GUARD_COLOR.to_html(false), ev["actor_name"], ev["target_name"]])
		"pin_resist":
			_pop_text(_views[ev["actor"]], "警戒している", WARN_COLOR)
			_log_line("　%s" % ev["text"])
		"blocked":
			# 木箱に阻まれた: 隠れた敵の上に印を出し、攻撃は木箱へ
			var bview = _views[ev["target"]]
			_pop_text(bview, "木箱の陰", Color(0.85, 0.7, 0.5))
			_log_line("　%s は木箱の陰にいる → %s に当たる" % [ev["target_name"], ev["cover_name"]])
		"telegraph":
			# 次のターンの大技の予告
			var tview = _views[ev["actor"]]
			tview.glow_color = WARN_COLOR
			create_tween().tween_property(tview, "glow", 0.3, 0.8).from(1.2)
			# 帯には技の名前と狙いだけを出す（文の全体は記録に出る。スマホの幅では1行に入りきらない）
			var aim_name: String = _views[ev["target"]].unit.name if _views.has(ev.get("target", "")) else "全員"
			_cut_in("予告！ " + ev["skill_name"], "狙いは" + aim_name, WARN_COLOR, 1.1)
			Sfx.play("charge", 0.8, -2.0)
			_mark_warn(ev["actor"], ev["skill_name"])
			if str(ev.get("target", "")) != "" and _views.has(ev["target"]):
				# 照らされた味方にも印を出す
				_mark_warn(ev["target"], "狙われている")
				var aimed_view = _views[ev["target"]]
				aimed_view.glow_color = WARN_COLOR
				create_tween().tween_property(aimed_view, "glow", 0.0, 1.2).from(1.0)
			_log_line("[color=#%s]▲ %s[/color]" % [WARN_COLOR.to_html(false), ev["text"]])
		"fog_warn":
			# 次のターンは霧: 敵の姿を薄くする
			if _views.has(ev["actor"]):
				create_tween().tween_property(_views[ev["actor"]], "self_modulate:a", 0.25, 0.6)
			_flash(Color(0.8, 0.85, 0.9), 0.25, 0.6)
			_log_line("[color=#%s]▲ %s[/color]" % [WARN_COLOR.to_html(false), ev["text"]])
		"hazard_warn":
			# 次のターンの落盤・吹雪の予告
			if ev["kind"] == "rockfall":
				_screen_shake(4.0, 0.5)
				Sfx.play("heavy", 1.4, -10.0)
			else:
				_flash(Color(0.9, 0.95, 1.0), 0.2, 0.5)
			_log_line("[color=#%s]▲ %s[/color]" % [WARN_COLOR.to_html(false), ev["text"]])
		"hazard":
			if ev["kind"] == "rockfall":
				# 落盤: 味方全員に印を付けて、岩が落ちる
				var rskill = GameData.data.skills.get(ev["skill"])
				_hit = _hit_profile(rskill, null)
				for m in battle.party:
					if m.is_alive():
						_views[m.uid].targeted = true
				_show_banner(ev["skill_name"], Color(1.0, 0.55, 0.45))
				_screen_shake(12.0, 0.5)
				Sfx.play("heavy", 0.7, -2.0)
			else:
				# 吹雪: 白く吹きつける
				_show_banner("吹雪", Color(0.85, 0.95, 1.0))
				_flash(Color(0.92, 0.97, 1.0), 0.55, 0.8)
				Sfx.play("swing", 0.5, -6.0)
			_log_line("[color=#%s]▲ %s[/color]" % [WARN_COLOR.to_html(false), ev["text"]])
		"hazard_end":
			_log_line("　%s" % ev["text"])
		"burrow_warn":
			# 次のターンは地中: 姿を薄くする
			if _views.has(ev["actor"]):
				create_tween().tween_property(_views[ev["actor"]], "self_modulate:a", 0.2, 0.6)
			_screen_shake(3.0, 0.4)
			_log_line("[color=#%s]▲ %s[/color]" % [WARN_COLOR.to_html(false), ev["text"]])
		"burrow_end":
			# 次のターンに飛び出してくる（無防備）
			if _views.has(ev["actor"]):
				var bview2 = _views[ev["actor"]]
				create_tween().tween_property(bview2, "self_modulate:a", 1.0, 0.5)
				bview2.glow_color = BIG_HIT_COLOR
				create_tween().tween_property(bview2, "glow", 0.0, 1.0).from(1.0)
			_screen_shake(6.0, 0.5)
			_log_line("[color=#%s]▲ %s[/color]" % [WARN_COLOR.to_html(false), ev["text"]])
		"status_add":
			var stv = _views[ev["target"]]
			_pop_text(stv, ev["name"], Color(0.8, 0.55, 1.0) if ev["kind"] == "poison" else Color(0.6, 0.85, 1.0))
			_refresh_status_marks()
			var what := "ターンの終わりにHPが減る" if ev["kind"] == "poison" else "気力がたまらない"
			_log_line("[color=#%s]▲ %s は%sになった（%dターン、%s）[/color]" % [WARN_COLOR.to_html(false), ev["target_name"], ev["name"], ev["turns"], what])
		"status_end":
			_refresh_status_marks()
			_log_line("　%s の%sが消えた" % [ev["target_name"], ev["name"]])
		"buff":
			for m in battle.party:
				if m.is_alive() and _views.has(m.uid):
					_views[m.uid].glow_color = Color(0.55, 1.0, 0.75)
					create_tween().tween_property(_views[m.uid], "glow", 0.0, 0.8).from(0.9)
			_refresh_status_marks()
			_show_banner(ev["skill_name"], Color(0.55, 1.0, 0.75))
			Sfx.play("chime", 1.2, -4.0)
			_log_line("[color=#%s]◆ %s[/color]" % [GUARD_COLOR.to_html(false), ev["text"]])
		"shield_break":
			var sview = _views[ev["actor"]]
			sview.glow_color = Color(0.6, 0.95, 1.0)
			create_tween().tween_property(sview, "glow", 0.0, 1.0).from(1.4)
			_show_banner("守りが崩れた！", Color(0.6, 0.95, 1.0))
			_flash(Color(0.7, 0.95, 1.0), 0.4, 0.3)
			Sfx.play("chime", 0.8)
			_log_line("[color=#%s]◆ %s[/color]" % [GUARD_COLOR.to_html(false), ev["text"]])
		"part_break":
			# ボスの腕が壊れた: 止まった技の名前を大きく出す
			var pview = _views[ev["actor"]]
			_clear_warn(ev["actor"])
			_flash(Color(1.0, 0.75, 0.45), 0.3, 0.25)
			_screen_shake(9.0, 0.35)
			_spawn_fx(_spot(pview), "blunt", Color(1.0, 0.7, 0.35), 0.9, 1, 0.5)
			_show_banner("「%s」が止まった！" % ev["skill_name"], Color(1.0, 0.84, 0.5))
			Sfx.play("down", 0.7)
			_log_line("[color=#%s]◆ %s[/color]" % [GUARD_COLOR.to_html(false), ev["text"]])
			if ev.has("boss"):
				# 腕がもげた勢いで、体も傷つく
				var torn = _views[ev["boss"]]
				torn.set_hp(ev["hp"])
				create_tween().tween_property(torn, "flash", 0.0, 0.3).from(0.8)
				create_tween().tween_property(torn, "shake", 0.0, 0.5).from(1.0)
				_pop_text(torn, str(int(ev["amount"])), Color(1.0, 0.84, 0.5))
				_log_line("　%s に %d のダメージ" % [ev["boss_name"], ev["amount"]])
		"parts_gone":
			var bview = _views[ev["actor"]]
			bview.glow_color = Color(1.0, 0.45, 0.25)
			create_tween().tween_property(bview, "glow", 0.0, 1.0).from(1.3)
			_show_banner("体ごとぶつかってくる！", Color(1.0, 0.45, 0.4))
			_log_line("[color=#%s]▲ %s[/color]" % [WARN_COLOR.to_html(false), ev["text"]])
		"rebuild":
			# 壊れた腕を組み直した: 腕の姿を戻し、技が戻ったことを知らせる
			for arm in ev["arms"]:
				var aview = _views[arm["uid"]]
				aview.set_hp(arm["hp"])
				aview.glow_color = Color(1.0, 0.45, 0.25)
				create_tween().tween_property(aview, "glow", 0.0, 1.0).from(1.3)
				_spawn_fx(_spot(aview), "blunt", Color(1.0, 0.7, 0.35), 0.6, 1, 0.5)
			_screen_shake(7.0, 0.3)
			_show_banner("腕を組み直した！", Color(1.0, 0.45, 0.4))
			Sfx.play("charge", 0.7)
			_log_line("[color=#%s]▲ %s[/color]" % [WARN_COLOR.to_html(false), ev["text"]])
		"fog_end":
			if _views.has(ev["actor"]):
				create_tween().tween_property(_views[ev["actor"]], "self_modulate:a", 1.0, 0.4)
			_log_line("　%s" % ev["text"])
		"telegraph_fail":
			_clear_warn(ev["actor"])
			_clear_warn(str(ev.get("target", "")))
			if ev.get("pinned", false):
				_play_pinned(_views[ev["actor"]])
			_log_line("[color=#%s]　%s[/color]" % [GUARD_COLOR.to_html(false), ev["text"]])
		"enrage":
			var eview = _views[ev["actor"]]
			eview.glow_color = Color(1.0, 0.35, 0.3)
			create_tween().tween_property(eview, "glow", 0.0, 1.0).from(1.3)
			_show_banner("狙いが変わった！", Color(1.0, 0.45, 0.4))
			_log_line("[color=#%s]▲ %s[/color]" % [WARN_COLOR.to_html(false), ev["text"]])
		"smoke_end":
			if _views.has(ev["target"]):
				_log_line("　%s の煙幕が晴れた" % _views[ev["target"]].unit.name)
		"chain_start":
			# 連携が決まった: 加わる全員の頭の上に攻撃する順番を出し、ほかを暗くして、帯を出す
			var uids: Array = ev["actor_uids"]
			_end_chain()
			_combo_hits = 0
			_combo_total = 0
			for n in uids.size():
				_mark_chain(uids[n], n + 1)
			_dim_outside_chain(uids)
			_chain_members = uids
			# 加わる技の名前を組み合わせた共鳴の技名（例: 拳打ち＋踏み込み斬り → 拳斬り）
			_combo_name = ComboName.make(ev["skill_names"], GameData.data.rules.get("combo_parts", {}))
			var elements: Array = ev.get("elements", [])
			_chain_color = ELEMENT_COLORS.get(elements[-1], RESONANCE_COLOR) if not elements.is_empty() else RESONANCE_COLOR
			# 属性の術が加わった共鳴は「火の共鳴」のように属性を付けて出す
			var kind := _resonance_kind(ev.get("elements", []))
			var title := kind + "！ " + _combo_name
			var band_color := RESONANCE_COLOR
			if ev.get("storm", false):
				# 組み合わせの技名の代わりに、決まった名前を出す
				kind = "火と風の共鳴"
				_combo_name = "火の嵐"
				title = "火の嵐！"
				band_color = STORM_COLOR
				_chain_color = STORM_COLOR
			_cut_in(title, "→".join(PackedStringArray(ev["actor_names"])), band_color, 0.42)
			_flash(band_color, 0.35, 0.25)
			Sfx.play("chime")
			_log_line("[color=#%s]◆ %s「%s」: %s[/color]" % [
				RESONANCE_COLOR.to_html(false), kind, _combo_name, " → ".join(PackedStringArray(ev["skill_names"]))])
		"resonance":
			# 次の人へつながった合図。見せるのは、このあとの飛びこみと、一段高くなる音
			pass
		"damage":
			var view = _views[ev["target"]]
			view.set_hp(ev["hp"])
			if ev.get("poison", false):
				_hit = _hit_profile(GameData.data.skills.get("poison_bite"), null)
			var linked: bool = ev.get("linked", false)
			var power_i := _intensity(ev)
			var big: bool = float(ev["amount"]) >= float(ev.get("max_hp", 100)) * BIG_HIT_RATIO
			var in_chain: bool = ev.get("chain_hit", false)
			if in_chain:
				_combo_hits += 1
				_combo_total += int(ev["amount"])
			if ev.get("chain_finish", false):
				_play_finish(view, int(ev["chain_link"]))
			elif in_chain:
				_play_link_hit(view, ev)
			else:
				_play_hit(view, ev["amount"], power_i, linked, big, str(ev.get("chain_element", "")), int(ev.get("hit_no", 0)), int(ev.get("hit_total", 0)))
			_last_hit_amount = int(ev["amount"])
			var note := "（共鳴）" if linked else ""
			if ev.has("chain_element"):
				note = "（%s）" % _resonance_kind([ev["chain_element"]])
			if ev.has("guarded"):
				note = "（防御で半分）"
			elif ev.get("exposed", false):
				note = "（無防備）"
			var found_line := ""
			if not battle.practice and ev.has("target_def") and RunState.learn_element(str(ev["target_def"]), str(ev.get("element", ""))):
				# 初めて突いた弱点・耐性は覚えておき、以後は狙いの欄にも出す（セーブは戦闘の区切りで書く）
				var en: String = str(GameData.data.rules.get("element_names", {}).get(ev["element"], ev["element"]))
				found_line = "[color=#%s]★ %s の%sは %s だと分かった[/color]" % [AWAKEN_COLOR.to_html(false),
					str(ev["target_name"]).rstrip("ABCDEFGH"), "弱点" if ev.get("weak", false) else "耐性", en]
			if ev.get("weak", false):
				note += "（弱点！）"
				# 共鳴の途中は数字の色で分かるので、文字は重ねない
				if not in_chain:
					_pop_text(view, "弱点！", AWAKEN_COLOR)
			elif ev.get("resist", false):
				note += "（耐性）"
			if int(ev.get("hit_total", 0)) > 1:
				note = "（%d回目）" % int(ev["hit_no"]) + note
			if ev.get("poison", false):
				note = "（毒）"
			elif ev.get("shielded", false):
				note = "（結晶の守りで減った）"
			_log_line("　%s に %d のダメージ%s" % [ev["target_name"], ev["amount"], note])
			if found_line != "":
				_log_line(found_line)
		"down":
			var down_view = _views[ev["target"]]
			down_view.set_hp(0)
			Sfx.play("down")
			create_tween().tween_property(down_view, "knock", 0.0, 0.4).from(18.0)
			# ボスの腕は、次の part_break で「壊れた」と書く
			if battle.arm_skill_name(down_view.unit) == "":
				_log_line("　%s は倒れた" % ev["target_name"])
		"ki_regen":
			# このターンの守りの印を消す。煙幕は残りのターンを出し直す
			_clear_guard_marks()
			for uid in battle.smoke:
				_mark_guard(uid, "煙幕 残り%d" % int(battle.smoke[uid]["turns"]))
			for m in battle.party:
				_views[m.uid].set_ki(m.ki)
			_refresh_status_marks()
		"battle_end":
			_clear_guard_marks()
			for uid in _warn_marks.keys():
				_clear_warn(uid)
			_log_line("勝利！" if ev["outcome"] == "win" else "全滅した…")
		"heal":
			var heal_view = _views[ev["target"]]
			heal_view.set_hp(ev["hp"])
			heal_view.glow_color = HEAL_COLOR
			create_tween().tween_property(heal_view, "glow", 0.0, 0.7).from(1.0)
			_spawn_fx(_spot(heal_view), "heal", HEAL_COLOR, 0.6, 1, 0.7)
			_pop_heal(heal_view, ev["amount"])
			Sfx.play("heal")
			_log_line("[color=#%s]　%s の HP が %d 回復した[/color]" % [HEAL_COLOR.to_html(false), ev["target_name"], ev["amount"]])
		"combo_up":
			# 出やすくなった節目。共鳴の演出が片づいたターンの終わりに、まん中の文字だけで知らせる
			var combo := "→".join(PackedStringArray(ev["skill_names"]))
			var news := combo + (" が得意な連携になった" if ev["stage"] == "best" else " がなじんできた")
			if ev["stage"] == "best":
				_best_combos.append(combo)
			_prompt.text = news
			_log_line("[color=#%s]▲ %s[/color]" % [RESONANCE_COLOR.to_html(false), news])
		"item_gain":
			_log_line("%s を%dつ手に入れた（持っているのは%dつ）" % [ev["item_name"], ev["amount"], ev["total"]])
		"growth":
			_growth_items = ev["items"]
			_show_banner("成長！", GROWTH_COLOR, true)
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
				var parts: Array[String] = []
				for item in per_member[uid]:
					parts.append("%s+%d" % [item["stat_name"], item["amount"]])
				_pop_growth(view, " ".join(PackedStringArray(parts)), 0.1)
				_log_line("[color=#%s]▲ %s: %s[/color]" % [GROWTH_COLOR.to_html(false), per_member[uid][0]["name"],
					"、".join(PackedStringArray(per_member[uid].map(func(it): return "%s +%d" % [it["stat_name"], it["amount"]])))])


## 歩くダンジョンで勝ったあと、歩く画面に出す知らせ（閃いた技、得意な連携、伸びた能力）。1行ずつ [見出し, 中身]
func win_news() -> Array:
	var out: Array = []
	for l in _learned:
		out.append(["閃いた", "%s %s" % l])
	for c in _best_combos:
		out.append(["得意な連携", c])
	for m in battle.party:
		var parts: Array[String] = []
		for item in _growth_items:
			if item["member"] == m.uid:
				parts.append("%s+%d" % [item["stat_name"], item["amount"]])
		if not parts.is_empty():
			out.append([m.name, " ".join(PackedStringArray(parts))])
	return out


## 歩くダンジョンの雑魚に勝った: ボタンを待たず、暗くなってそのままダンジョンへ戻る
func _walk_back() -> void:
	var shade := ColorRect.new()
	shade.color = Color.BLACK
	shade.modulate.a = 0.0
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(shade)
	var t := create_tween()
	t.tween_interval(0.35)
	t.tween_property(shade, "modulate:a", 1.0, 0.25)
	t.tween_callback(func(): battle_finished.emit(true, "next"))


func _show_result() -> void:
	var won := battle.outcome == BattleState.Outcome.WIN
	battle_resolved.emit(won)
	_prompt.text = "勝利しました" if won else "全滅しました"
	_set_active("")
	_lines.visible = false
	_clear_buttons()
	if won and _context.get("walk", false) and not _context.get("boss", false):
		_walk_back()
		return
	if _context.is_empty():
		_set_info(_growth_summary())
		_add_button("次の戦闘へ", func(): battle_finished.emit(won, "next"))
		return
	if battle.practice:
		_set_info(_growth_summary())
		_add_menu_button("もう一度", "", func(): battle_finished.emit(won, "again"), true, SKILL_BUTTON_SIZE, STORM_COLOR if battle.storm_on else INFO_COLOR)
		_add_menu_button("島の地図へ", "", func(): battle_finished.emit(won, "quit"), true, SKILL_BUTTON_SIZE)
		return
	var floors: int = int(_context["floors"])
	var floor_no: int = int(_context["floor"]) + 1
	var head := ""
	if won and _context.get("boss", false):
		_prompt.text = "%s を踏破した！" % _context["dungeon_name"]
		_add_menu_button("行き先を選ぶ", "", func(): battle_finished.emit(won, "select"), true, SKILL_BUTTON_SIZE, AWAKEN_COLOR)
		_add_menu_button("もう一度挑む", "敵が強くなる", func(): battle_finished.emit(won, "again"), true, SKILL_BUTTON_SIZE)
	elif won:
		var label := "次へ（%d / %d 戦目）" % [floor_no + 1, floors]
		if floor_no + 1 == floors:
			label = "ボスに挑む"
		_add_button(label, func(): battle_finished.emit(won, "next"))
	else:
		_prompt.text = "%d戦目で力尽きた" % floor_no
		head = "覚えた技と伸びた能力は残る"
		_add_menu_button("もう一度挑む", "入口から" if _context.get("walk", false) else "1戦目から", func(): battle_finished.emit(won, "again"), true, SKILL_BUTTON_SIZE, INFO_COLOR)
		_add_menu_button("行き先を選ぶ", "", func(): battle_finished.emit(won, "select"), true, SKILL_BUTTON_SIZE)
	var summary := _growth_summary()
	_set_info("\n".join(PackedStringArray([head, summary].filter(func(t): return t != ""))))


## 上に出す、ダンジョンの何戦目か（最後はボス戦）
func _floor_text() -> String:
	var floors: int = int(_context["floors"])
	var floor_no: int = int(_context["floor"]) + 1
	if floor_no == floors:
		return "ボス戦"
	return "%d / %d 戦目" % [floor_no, floors]


## 共鳴の呼び名。属性の術が加わっていれば「火の共鳴」「水と火の共鳴」
func _resonance_kind(elements: Array) -> String:
	if elements.is_empty():
		return "共鳴"
	var names: Dictionary = GameData.data.rules.get("element_names", {})
	return "と".join(PackedStringArray(elements.map(func(e): return str(names.get(e, e))))) + "の共鳴"
