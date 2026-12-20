extends Control
## 連戦の進行。戦闘画面を出し、終わったら次の編成で次の戦闘を始める。

const BattleScene = preload("res://scenes/battle/battle_scene.tscn")

var _battle_count := 0


func _ready() -> void:
	RunState.start_run()
	_start_next()


func _start_next() -> void:
	for child in get_children():
		child.queue_free()

	var encounters: Array = GameData.data.encounters
	if encounters.is_empty():
		push_error("敵の編成がありません。data/encounters.json を確認してください")
		return

	var scene = BattleScene.instantiate()
	add_child(scene)
	scene.battle_finished.connect(_on_battle_finished)
	# 編成を一巡するごとに敵が強くなる（lap は 0 が1巡目）
	var lap: int = _battle_count / encounters.size()
	scene.start(encounters[_battle_count % encounters.size()].id, lap)


func _on_battle_finished(won: bool) -> void:
	if won:
		RunState.battles_won += 1
	_battle_count += 1
	_start_next()
