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
## 倒した編成（picks の番号）。歩くダンジョンでは、触れた順に倒していく。floor_index はいつもこの数と同じ
var beaten: Array[int] = []
## いま戦う編成（picks の番号）。歩かないダンジョンでは floor_index と同じ
var target := 0
## 歩くダンジョンでの、いまの居場所。まだ決まっていなければ入口から
var walk_pos = null
## 敵に触れた場所と向き。勝ったらそこから歩き出す（負けるか途中で閉じたら walk_pos から）
var met_pos = null
var met_dir := Vector2(0, -1)


func start(data, dungeon_def, rng: RandomNumberGenerator, progress, clears: int) -> void:
	dungeon = dungeon_def
	level = clears
	floor_index = 0
	target = 0
	beaten.clear()
	walk_pos = null
	met_pos = null
	picks.clear()
	for choices in dungeon.floors:
		picks.append(choices[rng.randi_range(0, choices.size() - 1)])
	progress.enter_dungeon(data.rules.get("item_start", {}))


func floor_count() -> int:
	return picks.size()


func current_encounter() -> String:
	return picks[target]


## 戦う相手を決める（歩くダンジョンで敵に触れたとき）
func face(index: int) -> void:
	target = clampi(index, 0, picks.size() - 1)


## ボスのほかに残っている群れの数。0になると奥の門が開く
func guards_left() -> int:
	return picks.size() - 1 - beaten.size()


func is_boss() -> bool:
	return target == picks.size() - 1


## 勝ったあとに次の階へ。ボスを倒したら true（踏破）
func advance() -> bool:
	if is_boss():
		return true
	if not beaten.has(target):
		beaten.append(target)
	if met_pos != null:
		walk_pos = met_pos
		met_pos = null
	floor_index = beaten.size()
	while beaten.has(target) or target >= picks.size():
		target = (target + 1) % picks.size()
	return false


## この階の前に休んで回復する割合。ボスの前は dungeon_boss_rest_heal（一息つける）
func rest_heal(rules: Dictionary) -> float:
	if is_boss():
		return float(rules.get("dungeon_boss_rest_heal", 0.5))
	return float(rules.get("dungeon_rest_heal", 0.3))


## セーブ用。ダンジョンのIDと、いまの戦闘、踏破の回数、階ごとの編成
func to_dict() -> Dictionary:
	var d := {"id": dungeon.id if dungeon != null else "", "floor": floor_index, "level": level, "picks": picks.duplicate(), "beaten": beaten.duplicate()}
	if walk_pos != null:
		d["pos"] = [walk_pos.x, walk_pos.y]
	return d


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
	# 倒した編成を書いていない前の版のセーブは、初めから順に倒したものとして読む
	beaten.clear()
	for i in d.get("beaten", range(floor_index)):
		if int(i) >= 0 and int(i) < picks.size() - 1 and not beaten.has(int(i)):
			beaten.append(int(i))
	floor_index = beaten.size()
	target = 0
	while beaten.has(target):
		target += 1
	met_pos = null
	var pos = d.get("pos")
	walk_pos = Vector2(float(pos[0]), float(pos[1])) if pos is Array and pos.size() == 2 else null
	return true
