extends SceneTree
## ダンジョンの自動対戦。ゲームと同じく、負けたら1戦目から入り直し（覚えた技・成長は残る）、
## 踏破したら敵が強くなる。
##
## 使い方（プロジェクトのフォルダで）:
##   godot --headless --path . --script res://tools/simulate_dungeon.gd -- 人数 挑戦回数 乱数の種 [ダンジョンID|campaign]
## 例:
##   godot --headless --path . --script res://tools/simulate_dungeon.gd -- 400 5 7 fog_lighthouse
##     まっさらな味方で、そのダンジョンに何度も挑む。挑戦ごとの踏破率と、1回目にどこで力尽きたかを出す。
##   godot --headless --path . --script res://tools/simulate_dungeon.gd -- 400 5 7 campaign
##     dungeons.json の順に、踏破するまで（最大「挑戦回数」回）挑んでから次のダンジョンへ進む。
##     成長は引き継ぐので、ふつうに遊んだときの手応えに近い。

const DataLoader = preload("res://scripts/data/data_loader.gd")
const BattleState = preload("res://scripts/core/battle_state.gd")
const PartyProgress = preload("res://scripts/core/party_progress.gd")
const DungeonRun = preload("res://scripts/core/dungeon_run.gd")

var data
var rng := RandomNumberGenerator.new()
var max_turns := 100
## ダンジョンのID -> [ターンの数, 共鳴の数（つながりの数）, 3人までつながった数]
var links: Dictionary = {}
var lineup_verna: Array = ["courier", "brawler", "gunner"]
var lineup_dorum: Array = ["courier", "brawler", "gunner"]
var swap_from := 0


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var players: int = int(args[0]) if args.size() > 0 else 200
	var tries: int = int(args[1]) if args.size() > 1 else 5
	var seed_value: int = int(args[2]) if args.size() > 2 else 1
	var mode: String = args[3] if args.size() > 3 else "campaign"
	# 出撃する3人（カンマ区切りの味方のID）。5つ目はヴェルナ、6つ目はドルムで使う（6つ目が無ければヴェルナと同じ）
	if args.size() > 4:
		lineup_verna = Array(args[4].split(","))
		lineup_dorum = lineup_verna
	if args.size() > 5:
		lineup_dorum = Array(args[5].split(","))
	# 7つ目: 6つ目の3人に替えるのを、並び順の何番目のダンジョンからにするか（1から。無ければドルムから）
	if args.size() > 6:
		swap_from = int(args[6])

	data = DataLoader.new()
	data.load_all()
	max_turns = int(data.rules.get("max_turns", 100))
	rng.seed = seed_value
	if mode == "campaign":
		_campaign(players, tries)
	else:
		_single(players, tries, mode)
	quit()


## 1回挑む。踏破したら -1、力尽きたらその階（0から）を返す
func _attempt(dungeon, progress, clears: int) -> int:
	var run := DungeonRun.new()
	run.start(data, dungeon, rng, progress, clears)
	while true:
		var battle := BattleState.new(data, rng, progress)
		battle.dungeon_id = dungeon.id
		battle.setup(run.current_encounter(), run.level, true, run.rest_heal(data.rules))
		while battle.outcome == BattleState.Outcome.ONGOING and battle.turn < max_turns:
			_count_links(dungeon.id, battle.resolve_turn(battle.auto_party_commands()))
		if battle.outcome != BattleState.Outcome.WIN:
			return run.floor_index
		if run.advance():
			return -1
	return 0


func _count_links(dungeon_id: String, events: Array) -> void:
	if not links.has(dungeon_id):
		links[dungeon_id] = [0, 0, 0]
	links[dungeon_id][0] += 1
	for ev in events:
		if ev["type"] == "resonance":
			links[dungeon_id][1 if int(ev["count"]) == 2 else 2] += 1


func _link_text(dungeon_id: String) -> String:
	var n: Array = links.get(dungeon_id, [0, 0, 0])
	return "　共鳴: 10ターンに %.1f 回（うち3人 %.1f 回）" % [10.0 * n[1] / maxi(n[0], 1), 10.0 * n[2] / maxi(n[0], 1)]


func _find(dungeon_id: String):
	for g in data.dungeons:
		if g.id == dungeon_id:
			return g
	push_error("ダンジョンがありません: " + dungeon_id)
	return data.dungeons[0]


func _single(players: int, tries: int, dungeon_id: String) -> void:
	var dungeon = _find(dungeon_id)
	var floors: int = dungeon.floors.size()
	var cleared_at: Array[int] = []
	cleared_at.resize(tries)
	cleared_at.fill(0)
	var fell_at: Array[int] = []
	fell_at.resize(floors)
	fell_at.fill(0)
	for _p in players:
		var progress := PartyProgress.new()
		progress.lineup = lineup_verna.duplicate()
		var clears := 0
		for t in tries:
			var result := _attempt(dungeon, progress, clears)
			if result < 0:
				cleared_at[t] += 1
				clears += 1
			elif t == 0:
				fell_at[result] += 1
	print("ダンジョン: %s（%d戦、まっさらな味方から） / 人数 %d" % [dungeon.name, floors, players])
	for t in tries:
		print("%d回目の挑戦: 踏破 %.1f%%" % [t + 1, 100.0 * cleared_at[t] / players])
	var fell_text: Array[String] = []
	for i in floors:
		fell_text.append("%d戦目 %.1f%%" % [i + 1, 100.0 * fell_at[i] / players])
	print("1回目に力尽きた所: " + "、".join(PackedStringArray(fell_text)))
	print(_link_text(dungeon.id))


func _campaign(players: int, tries: int) -> void:
	# dungeons.json の並び順（ヴェルナの3つ → ドルムの3つ）に進む
	var order: Array = data.dungeons.duplicate()
	var first_try: Dictionary = {}
	var cleared: Dictionary = {}
	var attempts_sum: Dictionary = {}
	var learned_sum: Dictionary = {}
	## 1回目に力尽きた階ごとの数
	var fell: Dictionary = {}
	for g in order:
		fell[g.id] = []
		fell[g.id].resize(g.floors.size())
		fell[g.id].fill(0)
		learned_sum[g.id] = 0
		first_try[g.id] = 0
		cleared[g.id] = 0
		attempts_sum[g.id] = 0
	for _p in players:
		var progress := PartyProgress.new()
		for g in order:
			var want: Array = lineup_verna if (g.town == "verna" if swap_from <= 0 else order.find(g) + 1 < swap_from) else lineup_dorum
			# 新しく出す仲間は、いまの出撃メンバーの成長に合わせて加える（ゲームの酒場と同じ）
			for member_id in want:
				progress.recruit(str(member_id), float(data.rules.get("recruit_growth_ratio", 0.8)))
			progress.lineup = want.duplicate()
			var done := false
			for t in tries:
				attempts_sum[g.id] += 1
				var r := _attempt(g, progress, 0)
				if r >= 0 and t == 0:
					fell[g.id][r] += 1
				if r < 0:
					done = true
					if t == 0:
						first_try[g.id] += 1
					break
			var seen := {}
			for v in data.derivations:
				if v.dungeons.has(g.id) and not seen.has(v.to):
					seen[v.to] = true
					for m in data.party:
						if m.weapon_family == v.family and progress.learned.get(m.id, []).has(v.to):
							learned_sum[g.id] += 1
							break
			if not done:
				break
			cleared[g.id] += 1
	print("並び順に進む（1つのダンジョンに最大 %d 回挑む） / 人数 %d" % [tries, players])
	for g in order:
		var reached: int = int(cleared[g.id])
		var total := {}
		for v in data.derivations:
			if v.dungeons.has(g.id):
				total[v.to] = true
		print("%s（★%d）: 1回目で踏破 %.1f%%、%d回までに踏破 %.1f%%、出るまでに閃いた技 平均 %.1f / %d" % [
			g.name, g.stars, 100.0 * first_try[g.id] / players, tries, 100.0 * reached / players,
			float(learned_sum[g.id]) / players, total.size()])
		print("　1回目に力尽きた所: " + "、".join(PackedStringArray(range(g.floors.size()).map(func(i): return "%d戦目 %.0f%%" % [i + 1, 100.0 * fell[g.id][i] / players]))))
		print(_link_text(g.id))
