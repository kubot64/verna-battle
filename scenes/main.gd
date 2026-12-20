extends Control
## 全体の進行。行き先（ダンジョン）を選ぶ画面 → 戦闘を5つ → 結果。
## 勝てば次の戦闘、ボスを倒せば踏破。負けたら、もう一度挑むか行き先を選び直す。
## 覚えた技・熟練・伸びた能力は、どのダンジョンにも持ち越す。

const BattleScene = preload("res://scenes/battle/battle_scene.tscn")
const DungeonSelect = preload("res://scenes/select/dungeon_select.gd")
const Credits = preload("res://scenes/credits/credits.gd")


func _ready() -> void:
	RunState.start_run()
	if GameData.data.dungeons.is_empty():
		push_error("ダンジョンがありません。data/dungeons.json を確認してください")
		return
	# 確かめ用: Web版のアドレスに ?credits を付けると、すぐスタッフロールを流す
	if _url_has("credits"):
		_show_credits()
		return
	_show_select()


func _url_has(key: String) -> bool:
	if not OS.has_feature("web"):
		return false
	var search = JavaScriptBridge.eval("window.location.search", true)
	return search is String and search.contains(key)


func _show_credits() -> void:
	_clear()
	RunState.credits_seen = true
	var credits := Credits.new()
	credits.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(credits)
	credits.finished.connect(_show_select)
	Bgm.play("credits")


func _clear() -> void:
	for child in get_children():
		child.queue_free()


func _show_select() -> void:
	_clear()
	var select := DungeonSelect.new()
	select.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(select)
	select.chosen.connect(_enter)
	Bgm.play("select")
	select.show_credits.connect(_show_credits)


func _enter(dungeon_id: String) -> void:
	RunState.enter_dungeon(dungeon_id)
	_start_battle()


func _start_battle() -> void:
	_clear()
	var run = RunState.dungeon
	RunState.note_floor_reached()
	var scene = BattleScene.instantiate()
	add_child(scene)
	scene.battle_finished.connect(_on_battle_finished)
	Bgm.play("boss" if run.is_boss() else "battle")
	scene.start(run.current_encounter(), run.level, {
		"dungeon_id": run.dungeon.id,
		"dungeon_name": run.dungeon.name,
		"bg": run.dungeon.bg,
		"floor": run.floor_index,
		"floors": run.floor_count(),
		"boss": run.is_boss(),
		"attempt": int(RunState.attempts.get(run.dungeon.id, 1)),
		"clears": int(RunState.clears.get(run.dungeon.id, 0)),
		"rest_heal": run.rest_heal(GameData.data.rules),
	})


## choice は結果の画面で押したボタン: "next"（次の戦闘へ）、"again"（もう一度挑む）、"select"（行き先を選ぶ）
func _on_battle_finished(won: bool, choice: String) -> void:
	var run = RunState.dungeon
	var id: String = run.dungeon.id
	if won:
		RunState.battles_won += 1
		if run.advance():
			RunState.clears[id] = int(RunState.clears.get(id, 0)) + 1
			# 3つのダンジョンを初めて全部踏破したら、スタッフロール
			if RunState.all_cleared() and not RunState.credits_seen:
				_show_credits()
				return
		elif choice == "next":
			_start_battle()
			return
	if choice == "select":
		_show_select()
	else:
		_enter(id)
