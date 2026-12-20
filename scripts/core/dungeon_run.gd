extends RefCounted
## ダンジョン1回ぶんの進み具合。階ごとの編成を入る時に決め、勝つたびに1階ずつ進む。
## 最後の階がボス。HP・道具は階をまたいで持ち越し（PartyProgress.carry_hp と items）、
## 入り直すと満タン・初めの数に戻る。覚えた技・熟練・成長は入り直しても残る。

var dungeon
## いま戦う階（0から）
var floor_index := 0
## 踏破した回数。敵の強さ（巡目）に使う
var level := 0
## 階ごとに選んだ編成のID
var picks: Array[String] = []


func start(data, dungeon_def, rng: RandomNumberGenerator, progress, clears: int) -> void:
	dungeon = dungeon_def
	level = clears
	floor_index = 0
	picks.clear()
	for choices in dungeon.floors:
		picks.append(choices[rng.randi_range(0, choices.size() - 1)])
	progress.enter_dungeon(data.rules.get("item_start", {}))


func floor_count() -> int:
	return picks.size()


func current_encounter() -> String:
	return picks[floor_index]


func is_boss() -> bool:
	return floor_index == picks.size() - 1


## 勝ったあとに次の階へ。ボスを倒したら true（踏破）
func advance() -> bool:
	if is_boss():
		return true
	floor_index += 1
	return false


## この階の前に休んで回復する割合。ボスの前は dungeon_boss_rest_heal（一息つける）
func rest_heal(rules: Dictionary) -> float:
	if is_boss():
		return float(rules.get("dungeon_boss_rest_heal", 0.5))
	return float(rules.get("dungeon_rest_heal", 0.3))


## セーブ用。ダンジョンのIDと、いまの戦闘、踏破の回数、階ごとの編成
func to_dict() -> Dictionary:
	return {"id": dungeon.id if dungeon != null else "", "floor": floor_index, "level": level, "picks": picks.duplicate()}


## セーブから戻す。ダンジョンの形が変わっていて合わなければ false（つづきからは出さない）
func load_dict(data, dungeon_def, d: Dictionary) -> bool:
	if dungeon_def == null or dungeon_def.id != str(d.get("id", "")):
		return false
	var saved: Array = d.get("picks", [])
	if saved.size() != dungeon_def.floors.size():
		return false
	picks.clear()
	for i in saved.size():
		var enc_id := str(saved[i])
		if not dungeon_def.floors[i].has(enc_id) or data.find_encounter(enc_id) == null:
			return false
		picks.append(enc_id)
	dungeon = dungeon_def
	floor_index = clampi(int(d.get("floor", 0)), 0, picks.size() - 1)
	level = maxi(int(d.get("level", 0)), 0)
	return true
