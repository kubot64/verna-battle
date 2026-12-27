extends Control
## 全体の進行。島の地図 → 港町ヴェルナの行き先（ダンジョン）を選ぶ画面 → 戦闘を5つ → 結果。
## 勝てば次の戦闘、ボスを倒せば踏破。負けたら、もう一度挑むか行き先を選び直す。
## 覚えた技・熟練・伸びた能力は、どのダンジョンにも持ち越す。
## 進み具合は戦闘の始めと、勝ち負けが決まったところで自動でセーブする（RunState.save_game）。

const BattleScene = preload("res://scenes/battle/battle_scene.tscn")
const DungeonSelect = preload("res://scenes/select/dungeon_select.gd")
const Credits = preload("res://scenes/credits/credits.gd")
const StatusScreen = preload("res://scenes/status/status_screen.gd")
const WorldMap = preload("res://scenes/map/world_map.gd")
const StoryScene = preload("res://scenes/story/story_scene.gd")
const WalkScene = preload("res://scenes/walk/walk_scene.gd")
const Tavern = preload("res://scenes/tavern/tavern.gd")
## 踏破したあとに一度だけ見せる場面（ダンジョンのID -> 場面のID）
const STORY_AFTER := {"sealed_quarry": "garud_home"}


## 直前の戦闘でダンジョンを踏破したか（_on_battle_resolved で決め、_on_battle_finished で使う）
var _just_cleared := false
## いま行き先を選んでいる町（港町ヴェルナ / 鉱山村ドルム）
var _town := "verna"
## 直前の戦闘の知らせ（伸びた能力など）。歩く画面に戻ったときに出す
var _news: Array = []


func _ready() -> void:
	RunState.start_run()
	RunState.load_settings()
	RunState.load_game()
	if GameData.data.dungeons.is_empty():
		push_error("ダンジョンがありません。data/dungeons.json を確認してください")
		return
	# 確かめ用: Web版のアドレスに ?credits を付けると、すぐスタッフロールを流す
	if _url_has("credits"):
		_show_credits()
		return
	# お試し戦をすぐ始める: Web版のアドレスに ?trial（火の嵐）か ?trial=boss（黒帆の頭目）を付ける
	if _url_has("trial"):
		_start_trial("boss" if _url_has("trial=boss") else "storm")
		return
	_show_map()


func _url_has(key: String) -> bool:
	if not OS.has_feature("web"):
		return false
	var search = JavaScriptBridge.eval("window.location.search", true)
	return search is String and search.contains(key)


func _show_credits() -> void:
	_clear()
	RunState.credits_seen = true
	if RunState.all_cleared():
		RunState.credits_all_seen = true
	RunState.save_game()
	var credits := Credits.new()
	credits.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(credits)
	credits.finished.connect(_show_select)
	Bgm.play("credits")


## 酒場。閉じたら行き先を選ぶ画面に戻る
func _show_tavern() -> void:
	_clear()
	WalkReady.begin(_town)
	var tavern := Tavern.new()
	tavern.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(tavern)
	tavern.closed.connect(_show_select)


func _show_story(story_id: String) -> void:
	_clear()
	RunState.story_seen[story_id] = true
	RunState.save_game()
	var scene := StoryScene.new()
	scene.story_id = story_id
	scene.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(scene)
	scene.finished.connect(func():
		if RunState.all_cleared() and not RunState.credits_all_seen:
			_show_credits()
		else:
			_show_select())
	Bgm.play("select")


func _clear() -> void:
	# 歩くダンジョンの下ごしらえは、地図や行き先を選ぶ画面にいるあいだだけ
	WalkReady.idle = false
	for child in get_children():
		child.queue_free()


## 島の地図。港町ヴェルナを選んで入ると、行き先を選ぶ画面
func _show_map() -> void:
	_clear()
	WalkReady.begin(RunState.map_place)
	var world := WorldMap.new()
	world.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(world)
	world.enter_town.connect(func(id):
		_town = id
		_show_select())
	world.show_status.connect(_show_status.bind(_show_map))
	world.start_trial.connect(_start_trial)
	Bgm.play("select")


## お試し戦（kind は trial.gd の "boss" か "storm"）。進み具合にも記録にもセーブにも触らない。終わったらすぐもう一度遊べる
func _start_trial(kind: String) -> void:
	_clear()
	var scene = BattleScene.instantiate()
	add_child(scene)
	scene.battle_finished.connect(func(_won, choice):
		if choice == "again":
			_start_trial(kind)
		else:
			_show_map())
	Bgm.play("boss" if kind == "boss" else "battle")
	scene.start("", 0, {"trial": kind, "bg": Color("#2e2a26") if kind == "boss" else Color("#26262e")})


func _show_select() -> void:
	_clear()
	WalkReady.begin(_town)
	var select := DungeonSelect.new()
	select.town = _town
	select.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(select)
	select.chosen.connect(_enter)
	select.continue_run.connect(_go_on)
	select.reset_save.connect(func():
		RunState.delete_save()
		_show_select())
	Bgm.play("select")
	select.show_credits.connect(_show_credits)
	select.show_status.connect(_show_status.bind(_show_select))
	select.back_to_map.connect(_show_map)
	select.show_tavern.connect(_show_tavern)


## ステータス画面。閉じたら開く前の画面（back）に戻る
func _show_status(back: Callable) -> void:
	_clear()
	var status := StatusScreen.new()
	status.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(status)
	status.closed.connect(back)


func _enter(dungeon_id: String) -> void:
	RunState.enter_dungeon(dungeon_id)
	_go_on()


## ダンジョンを進む。歩くダンジョンなら歩く画面へ、ほかはそのまま次の戦闘へ
func _go_on(just_won: int = -1) -> void:
	if not RunState.dungeon.dungeon.walk:
		_start_battle()
		return
	_clear()
	RunState.in_dungeon = true
	RunState.save_game()
	if just_won < 0:
		await _cover()
	var walk := WalkScene.new()
	walk.just_won = just_won
	walk.news = _news if just_won >= 0 else []
	walk.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(walk)
	walk.met.connect(func(index):
		RunState.dungeon.face(index)
		_start_battle())
	# 途中で出ても、つづきから同じ所へ戻れる
	walk.left.connect(func():
		_town = RunState.dungeon.dungeon.town
		RunState.save_game()
		_show_select())
	Bgm.play(walk.song())


## 行き先を押したら、すぐに暗い画面と名前へ切り替える。下ごしらえ（WalkReady）が残っていれば、ここで済ませる
func _cover() -> void:
	var id: String = RunState.dungeon.dungeon.id
	var cover := ColorRect.new()
	cover.color = Color.BLACK
	cover.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(cover)
	var title := WalkScene.top_label()
	title.text = RunState.dungeon.dungeon.name
	cover.add_child(title)
	# 長くかかるときだけ、名前の下に進みぐあいの細い線を出す
	WalkReady.skip_draw(id)
	var all := WalkReady.left(id)
	var line := ColorRect.new()
	line.color = Color(1.0, 0.93, 0.8, 0.55)
	line.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	line.offset_top = 136
	line.offset_bottom = 138
	line.visible = all > 2
	cover.add_child(line)
	await RenderingServer.frame_post_draw
	while not WalkReady.is_ready(id):
		WalkReady.step(id)
		line.offset_right = 60.0 * (1.0 - float(WalkReady.left(id)) / all)
		line.offset_left = -line.offset_right
		await RenderingServer.frame_post_draw
	cover.queue_free()


func _start_battle() -> void:
	_clear()
	var run = RunState.dungeon
	RunState.note_floor_reached()
	RunState.in_dungeon = true
	RunState.save_game()
	var scene = BattleScene.instantiate()
	add_child(scene)
	scene.battle_resolved.connect(_on_battle_resolved)
	scene.battle_finished.connect(func(won, choice):
		_news = scene.win_news()
		_on_battle_finished(won, choice))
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
		"walk": run.dungeon.walk,
	})


## 勝ち負けが決まったところ（結果の画面でボタンを押す前）。進み具合を決めてセーブする。
## ここで閉じても、勝っていれば次の戦闘から、負けていれば行き先を選ぶところから続けられる
func _on_battle_resolved(won: bool) -> void:
	var run = RunState.dungeon
	var id: String = run.dungeon.id
	_just_cleared = false
	if won:
		RunState.battles_won += 1
		if run.advance():
			_just_cleared = true
			RunState.clears[id] = int(RunState.clears.get(id, 0)) + 1
			RunState.in_dungeon = false
	else:
		RunState.in_dungeon = false
	RunState.save_game()


## choice は結果の画面で押したボタン: "next"（次の戦闘へ）、"again"（もう一度挑む）、"select"（行き先を選ぶ）
func _on_battle_finished(won: bool, choice: String) -> void:
	var id: String = RunState.dungeon.dungeon.id
	_town = RunState.dungeon.dungeon.town
	if won and _just_cleared:
		# 踏破のあとの場面（一度だけ）。スタッフロールと重なったら、場面を先に見せる
		var story: String = STORY_AFTER.get(id, "")
		if story != "" and not RunState.story_seen.has(story):
			_show_story(story)
			return
		# ヴェルナとドルムの6つのダンジョンを初めて全部踏破したら、スタッフロール
		if RunState.all_cleared() and not RunState.credits_all_seen:
			_show_credits()
			return
	elif won and choice == "next":
		_go_on(RunState.dungeon.beaten.back())
		return
	if choice == "select":
		RunState.in_dungeon = false
		RunState.save_game()
		_show_select()
	else:
		_enter(id)
