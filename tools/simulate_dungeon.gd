extends SceneTree
## ダンジョンの自動対戦。ゲームと同じく、負けたら1戦目から入り直し（覚えた技・成長は残る）、
## 踏破したら敵が強くなる。何人ぶんも遊ばせて、挑戦ごとの踏破率と、どこで力尽きたかを出す。
##
## 使い方（プロジェクトのフォルダで）:
##   godot --headless --path . --script res://tools/simulate_dungeon.gd -- 人数 1人の挑戦回数 乱数の種
## 例:
##   godot --headless --path . --script res://tools/simulate_dungeon.gd -- 300 5 7

const DataLoader = preload("res://scripts/data/data_loader.gd")
const BattleState = preload("res://scripts/core/battle_state.gd")
const PartyProgress = preload("res://scripts/core/party_progress.gd")
const DungeonRun = preload("res://scripts/core/dungeon_run.gd")


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var players: int = int(args[0]) if args.size() > 0 else 200
	var tries: int = int(args[1]) if args.size() > 1 else 5
	var seed_value: int = int(args[2]) if args.size() > 2 else 1

	var data := DataLoader.new()
	data.load_all()
	var max_turns: int = int(data.rules.get("max_turns", 100))
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var floors: int = data.dungeons[0].floors.size()

	var cleared_at: Array[int] = []   # 挑戦ごとの踏破数
	cleared_at.resize(tries)
	cleared_at.fill(0)
	var fell_at: Array[int] = []      # 何戦目で力尽きたか（1回目の挑戦）
	fell_at.resize(floors)
	fell_at.fill(0)
	var first_clear_try: Array[int] = []
	first_clear_try.resize(tries + 1)
	first_clear_try.fill(0)
	var total_turns := 0
	var total_battles := 0

	for _p in players:
		var progress := PartyProgress.new()
		var clears := 0
		var first := 0
		for t in tries:
			var run := DungeonRun.new()
			run.start(data, data.dungeons[0], rng, progress, clears)
			var cleared := false
			while true:
				var battle := BattleState.new(data, rng, progress)
				battle.setup(run.current_encounter(), run.level, true, run.rest_heal(data.rules))
				while battle.outcome == BattleState.Outcome.ONGOING and battle.turn < max_turns:
					battle.resolve_turn(battle.auto_party_commands())
				total_turns += battle.turn
				total_battles += 1
				if battle.outcome != BattleState.Outcome.WIN:
					if t == 0:
						fell_at[run.floor_index] += 1
					break
				if run.advance():
					cleared = true
					break
			if cleared:
				cleared_at[t] += 1
				clears += 1
				if first == 0:
					first = t + 1
		first_clear_try[first] += 1

	print("ダンジョン: %s（%d戦） / 人数 %d / 乱数の種 %d" % [data.dungeons[0].name, floors, players, seed_value])
	for t in tries:
		print("%d回目の挑戦: 踏破 %.1f%%" % [t + 1, 100.0 * cleared_at[t] / players])
	var fell_text: Array[String] = []
	for i in floors:
		fell_text.append("%d戦目 %.1f%%" % [i + 1, 100.0 * fell_at[i] / players])
	print("1回目に力尽きた所: " + "、".join(PackedStringArray(fell_text)))
	var acc := 0
	var first_text: Array[String] = []
	for t in range(1, tries + 1):
		acc += first_clear_try[t]
		first_text.append("%d回目までに %.1f%%" % [t, 100.0 * acc / players])
	print("初めて踏破するまで: " + "、".join(PackedStringArray(first_text)))
	print("1戦あたりの平均ターン数: %.1f" % (float(total_turns) / maxi(total_battles, 1)))
	quit()
