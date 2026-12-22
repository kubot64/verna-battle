extends Node
## 連戦の進み具合と乱数。乱数はゲーム全体でここの1つだけを使う。
## 同じ種（シード）で始めれば同じ戦闘が再現できる。

const PartyProgress = preload("res://scripts/core/party_progress.gd")
const DungeonRun = preload("res://scripts/core/dungeon_run.gd")

var rng := RandomNumberGenerator.new()
var battles_won: int = 0
## 連戦を通して残る味方の成長（開眼で覚えた技と熟練、能力の伸び）
var progress := PartyProgress.new()
## いま入っているダンジョン
var dungeon := DungeonRun.new()
## ダンジョンのID -> 踏破した回数（踏破するたびに、そのダンジョンの敵が強くなる）
var clears: Dictionary = {}
## ダンジョンのID -> 挑んだ回数（いまの挑戦を含む）
var attempts: Dictionary = {}
## ダンジョンのID -> いちばん奥まで進んだ戦闘（1から。踏破なら戦闘の数）
var best_floor: Dictionary = {}
## スタッフロールをもう見たか（全部踏破したとき、初めての1回だけ流す）
var credits_seen := false
## ダンジョンの途中か（セーブして閉じても、つづきから遊べる）
var in_dungeon := false
## 見た場面（ID -> true）。ドルムの採掘場を踏破したあとの、ガルドと親方の場面など
var story_seen: Dictionary = {}
## 島の地図でパーティの駒がいる場所（world.json の場所のID）
var map_place := "verna"

## 進み具合のセーブ。Web版ではブラウザの中（IndexedDB）に残る
const SAVE_PATH := "user://save.json"
## 効果音・BGMのあり/なし。戦闘の途中でも変えられるので、進み具合とは別に書く
const SETTINGS_PATH := "user://settings.json"
const SAVE_VERSION := 1


## seed_value が負なら毎回違う種で始める
func start_run(seed_value: int = -1) -> void:
	if seed_value < 0:
		# 表示した値をそのまま渡せば再現できるよう、正の数の種にする
		seed_value = randi()
	rng.seed = seed_value
	battles_won = 0
	clears.clear()
	attempts.clear()
	best_floor.clear()
	credits_seen = false
	in_dungeon = false
	map_place = "verna"
	story_seen = {}
	progress = PartyProgress.new()
	dungeon = DungeonRun.new()
	print("乱数の種: %d（同じ戦闘を再現するときは start_run にこの値を渡す）" % rng.seed)


## ダンジョンに（入り直しを含めて）入る
func enter_dungeon(dungeon_id: String) -> void:
	var def = find_dungeon(dungeon_id)
	attempts[def.id] = int(attempts.get(def.id, 0)) + 1
	dungeon = DungeonRun.new()
	dungeon.start(GameData.data, def, rng, progress, int(clears.get(def.id, 0)))


func find_dungeon(dungeon_id: String):
	for g in GameData.data.dungeons:
		if g.id == dungeon_id:
			return g
	return GameData.data.dungeons[0]


## いまの戦闘まで進んだことを記録する
func note_floor_reached() -> void:
	var id: String = dungeon.dungeon.id
	best_floor[id] = maxi(int(best_floor.get(id, 0)), dungeon.floor_index + 1)


## その町のダンジョンをどれも1回以上踏破したか（スタッフロールは港町ヴェルナの3つで流す）
func all_cleared(town: String = "verna") -> bool:
	for g in GameData.data.dungeons:
		if g.town == town and int(clears.get(g.id, 0)) <= 0:
			return false
	return true



# --- セーブ -------------------------------------------------------------
# 戦闘の始めと、勝ち負けが決まったところで書く。戦闘の途中で閉じたら、その戦闘の始めからになる。

func save_game() -> void:
	var data := {
		"version": SAVE_VERSION,
		"battles_won": battles_won,
		"clears": clears.duplicate(),
		"attempts": attempts.duplicate(),
		"best_floor": best_floor.duplicate(),
		"credits_seen": credits_seen,
		"progress": progress.to_dict(),
		"in_dungeon": in_dungeon,
		"map_place": map_place,
		"story_seen": story_seen.duplicate(),
		"dungeon": dungeon.to_dict() if in_dungeon else {},
	}
	_write_json(SAVE_PATH, data)


func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH)


## セーブがあれば読み込む。読めたら true
func load_game() -> bool:
	var d = _read_json(SAVE_PATH)
	if not d is Dictionary:
		return false
	battles_won = int(d.get("battles_won", 0))
	clears = PartyProgress._int_flat(d.get("clears", {}))
	attempts = PartyProgress._int_flat(d.get("attempts", {}))
	best_floor = PartyProgress._int_flat(d.get("best_floor", {}))
	credits_seen = bool(d.get("credits_seen", false))
	map_place = str(d.get("map_place", "verna"))
	story_seen = d.get("story_seen", {}) if d.get("story_seen", {}) is Dictionary else {}
	progress = PartyProgress.new()
	progress.load_dict(d.get("progress", {}), GameData.data.skills)
	in_dungeon = false
	dungeon = DungeonRun.new()
	var saved_run = d.get("dungeon", {})
	if bool(d.get("in_dungeon", false)) and saved_run is Dictionary:
		var def = _dungeon_by_id(str(saved_run.get("id", "")))
		in_dungeon = dungeon.load_dict(GameData.data, def, saved_run)
		if not in_dungeon:
			dungeon = DungeonRun.new()
	return true


## 記録を消して、初めからにする（効果音・BGMの設定は残す）
func delete_save() -> void:
	if has_save():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))
	start_run()


func save_settings() -> void:
	_write_json(SETTINGS_PATH, {"sfx": Sfx.enabled, "bgm": Bgm.enabled})


func load_settings() -> void:
	var d = _read_json(SETTINGS_PATH)
	if d is Dictionary:
		Sfx.enabled = bool(d.get("sfx", true))
		Bgm.set_enabled(bool(d.get("bgm", true)))


func _dungeon_by_id(dungeon_id: String):
	for g in GameData.data.dungeons:
		if g.id == dungeon_id:
			return g
	return null


func _write_json(path: String, data: Dictionary) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		push_warning("セーブを書けませんでした: %s (%d)" % [path, FileAccess.get_open_error()])
		return
	f.store_string(JSON.stringify(data))
	f.close()


func _read_json(path: String) -> Variant:
	if not FileAccess.file_exists(path):
		return null
	return JSON.parse_string(FileAccess.get_file_as_string(path))
