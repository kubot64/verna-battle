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
	progress = PartyProgress.new()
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


## どのダンジョンも1回以上踏破したか
func all_cleared() -> bool:
	for g in GameData.data.dungeons:
		if int(clears.get(g.id, 0)) <= 0:
			return false
	return true
