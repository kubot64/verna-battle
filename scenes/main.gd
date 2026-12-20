extends Control
## ダンジョンの進行。戦闘画面を出し、勝てば次の階、ボスを倒せば踏破、
## 負ければ1階から入り直す（覚えた技と成長は残る）。

const BattleScene = preload("res://scenes/battle/battle_scene.tscn")


func _ready() -> void:
	RunState.start_run()
	if GameData.data.dungeons.is_empty():
		push_error("ダンジョンがありません。data/dungeons.json を確認してください")
		return
	RunState.enter_dungeon()
	_start_next()


func _start_next() -> void:
	for child in get_children():
		child.queue_free()
	var run = RunState.dungeon
	var scene = BattleScene.instantiate()
	add_child(scene)
	scene.battle_finished.connect(_on_battle_finished)
	scene.start(run.current_encounter(), run.level, {
		"dungeon_name": run.dungeon.name,
		"floor": run.floor_index,
		"floors": run.floor_count(),
		"boss": run.is_boss(),
		"attempt": RunState.attempts,
		"clears": RunState.clears,
		"rest_heal": run.rest_heal(GameData.data.rules),
	})


func _on_battle_finished(won: bool) -> void:
	if won:
		RunState.battles_won += 1
		if RunState.dungeon.advance():
			# 踏破。次は敵が強くなったダンジョンに入る
			RunState.clears += 1
			RunState.enter_dungeon()
	else:
		RunState.enter_dungeon()
	_start_next()
