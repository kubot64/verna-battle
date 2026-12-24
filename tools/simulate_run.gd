extends SceneTree
## 連戦の自動対戦。ゲームと同じ順番（encounters.json を先頭から繰り返す）で戦い、
## 閃き・熟練・得意な連携・戦闘後の成長を引き継いだまま、何戦目で勝率がどう変わるかを見る。
## 負けても次の戦闘に進む（ゲームと同じ）。
##
## 使い方（プロジェクトのフォルダで）:
##   godot --headless --path . --script res://tools/simulate_run.gd -- 連戦の回数 1回の戦闘数 乱数の種
## 例:
##   godot --headless --path . --script res://tools/simulate_run.gd -- 300 15 7

const DataLoader = preload("res://scripts/data/data_loader.gd")
const BattleState = preload("res://scripts/core/battle_state.gd")
const PartyProgress = preload("res://scripts/core/party_progress.gd")


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var runs: int = int(args[0]) if args.size() > 0 else 200
	var length: int = int(args[1]) if args.size() > 1 else 15
	var seed_value: int = int(args[2]) if args.size() > 2 else 1

	var data := DataLoader.new()
	data.load_all()
	var max_turns: int = int(data.rules.get("max_turns", 100))
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value

	var wins: Array[int] = []
	wins.resize(length)
	wins.fill(0)
	var growth_total: Array[int] = []
	growth_total.resize(length)
	growth_total.fill(0)
	for _r in runs:
		var progress := PartyProgress.new()
		for i in length:
			var enc_id: String = data.encounters[i % data.encounters.size()].id
			var battle := BattleState.new(data, rng, progress)
			battle.setup(enc_id, i / data.encounters.size())
			while battle.outcome == BattleState.Outcome.ONGOING and battle.turn < max_turns:
				for ev in battle.resolve_turn(battle.auto_party_commands()):
					if ev["type"] == "growth":
						for item in ev["items"]:
							growth_total[i] += int(item["amount"])
			if battle.outcome == BattleState.Outcome.WIN:
				wins[i] += 1

	print("連戦: %d回 / 1回 %d戦 / 乱数の種: %d" % [runs, length, seed_value])
	for i in length:
		var enc = data.encounters[i % data.encounters.size()]
		print("%2d戦目（%d巡目）%s: 勝率 %.1f%%  伸びた量（3人合計の平均）%.1f" % [
			i + 1, i / data.encounters.size() + 1, enc.name, 100.0 * wins[i] / maxi(runs, 1), float(growth_total[i]) / maxi(runs, 1)])
	quit()
