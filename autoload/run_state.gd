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
## ヴェルナとドルムの6つを全部踏破して、スタッフロールを流したか。
## （前はヴェルナの3つで流していたので、そのときに見たセーブでも、6つそろったらもう一度流す）
var credits_all_seen := false
## ダンジョンの途中か（セーブして閉じても、つづきから遊べる）
var in_dungeon := false
## 見た場面（ID -> true）。ドルムの採掘場を踏破したあとの、ガルドと親方の場面など
var story_seen: Dictionary = {}
## 酒場で見た仲間のID（新しく来た仲間を知らせるのに使う）
var seen_members: Array = ["courier", "brawler", "gunner"]
## 島の地図でパーティの駒がいる場所（world.json の場所のID）
var map_place := "verna"
## 見つけた敵の弱点・耐性（敵の種類のID -> 属性の一覧）。その属性で一度突くまで「？」で隠す
var found_elements: Dictionary = {}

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
	credits_all_seen = false
	in_dungeon = false
	map_place = "verna"
	story_seen = {}
	seen_members = ["courier", "brawler", "gunner"]
	found_elements = {}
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


## スタッフロールを流すまでに踏破する町。あとから増えた町（工場町クランツ）は含めない
const CREDITS_TOWNS := ["verna", "mine_village"]


## ダンジョンをどれも1回以上踏破したか。town を渡すとその町だけ、空ならヴェルナとドルムの6つ（スタッフロールを流す区切り）
func all_cleared(town: String = "") -> bool:
	for g in GameData.data.dungeons:
		if (g.town == town if town != "" else CREDITS_TOWNS.has(g.town)) and int(clears.get(g.id, 0)) <= 0:
			return false
	return true



# --- 仲間（酒場） ---------------------------------------------------------

var _world_cache: Dictionary = {}


## 島の地図でその町に入れるか（world.json の open）
func town_open(town_id: String) -> bool:
	if _world_cache.is_empty():
		var parsed = JSON.parse_string(FileAccess.get_file_as_string("res://data/world.json"))
		_world_cache = parsed if parsed is Dictionary else {"places": []}
	for p in _world_cache.get("places", []):
		if p.get("id", "") == town_id:
			return bool(p.get("open", false))
	return false


## その町のダンジョンをいくつ踏破したか
func town_clears(town_id: String) -> int:
	var n := 0
	for g in GameData.data.dungeons:
		if g.town == town_id and int(clears.get(g.id, 0)) > 0:
			n += 1
	return n


## 仲間になっているか（party.json の join）。町に入れるようになったら来る。
## まだ入れない町の人は、仮の条件（temp: ある町のダンジョンをいくつ踏破したか）で来る
func has_joined(def) -> bool:
	var j: Dictionary = def.join
	if j.is_empty():
		return true
	if j.has("town") and town_open(str(j["town"])):
		return true
	var temp: Dictionary = j.get("temp", {})
	if not temp.is_empty() and town_clears(str(temp.get("town_clears", ""))) >= int(temp.get("count", 1)):
		return true
	return false


## 仲間になる条件の短い説明（酒場に出す）
func join_hint(def) -> String:
	var temp: Dictionary = def.join.get("temp", {})
	if temp.is_empty():
		return "その町に入れるようになると来る"
	var town := "港町ヴェルナ" if str(temp.get("town_clears", "")) == "verna" else "鉱山村ドルム"
	return "%sのダンジョンを%dつ踏破すると来る" % [town, int(temp.get("count", 1))]


## 仲間になっている全員（party.json の順）。初めて来た仲間は、いまの出撃メンバーの成長に合わせて加える
func roster() -> Array:
	var out: Array = []
	for d in GameData.data.party:
		if has_joined(d):
			progress.recruit(d.id, float(GameData.data.rules.get("recruit_growth_ratio", 0.8)))
			out.append(d)
	return out


## 酒場でまだ会っていない仲間の数
func new_member_count() -> int:
	return roster().filter(func(d): return not seen_members.has(d.id)).size()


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
		"credits_all_seen": credits_all_seen,
		"progress": progress.to_dict(),
		"in_dungeon": in_dungeon,
		"map_place": map_place,
		"story_seen": story_seen.duplicate(),
		"seen_members": seen_members.duplicate(),
		"found_elements": found_elements.duplicate(true),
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
	credits_all_seen = bool(d.get("credits_all_seen", false))
	map_place = str(d.get("map_place", "verna"))
	story_seen = d.get("story_seen", {}) if d.get("story_seen", {}) is Dictionary else {}
	seen_members = ["courier", "brawler", "gunner"]
	for member_id in d.get("seen_members", []):
		if not seen_members.has(str(member_id)):
			seen_members.append(str(member_id))
	found_elements = {}
	var found = d.get("found_elements", {})
	if found is Dictionary:
		for enemy_id in found:
			if found[enemy_id] is Array:
				found_elements[str(enemy_id)] = found[enemy_id].map(func(e): return str(e))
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


## その敵の種類の弱点・耐性のうち、その属性をもう見つけたか
func knows_element(enemy_id: String, element: String) -> bool:
	return found_elements.get(enemy_id, []).has(element)


## 弱点・耐性を見つけた。初めてなら true
func learn_element(enemy_id: String, element: String) -> bool:
	if element == "" or knows_element(enemy_id, element):
		return false
	if not found_elements.has(enemy_id):
		found_elements[enemy_id] = []
	found_elements[enemy_id].append(element)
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
