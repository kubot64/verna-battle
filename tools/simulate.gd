extends SceneTree
## 画面を出さずに何戦も自動で回し、勝率や平均ターン数を確かめる。
## 数値を調整したら、まずこれで目安を付ける。
##
## 使い方（プロジェクトのフォルダで）:
##   godot --headless --path . --script res://tools/simulate.gd -- 戦闘数 乱数の種 編成ID
## 例:
##   godot --headless --path . --script res://tools/simulate.gd -- 500 42 alley_thugs
## 戦闘数の既定は100、種の既定は1、編成IDの既定は encounters.json の先頭。
## 味方は手持ちの技と狙う敵をランダムに選ぶ。

const DataLoader = preload("res://scripts/data/data_loader.gd")
const BattleState = preload("res://scripts/core/battle_state.gd")


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var count: int = int(args[0]) if args.size() > 0 else 100
	var seed_value: int = int(args[1]) if args.size() > 1 else 1

	var data := DataLoader.new()
	data.load_all()
	if data.encounters.is_empty():
		push_error("敵の編成がありません")
		quit(1)
		return
	var encounter_id: String = args[2] if args.size() > 2 else data.encounters[0].id
	var max_turns: int = int(data.rules.get("max_turns", 100))

	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value

	var wins := 0
	var total_turns := 0
	var timeouts := 0
	var awakenings := 0
	var battles_with_awaken := 0
	var resonances := 0
	var battles_with_resonance := 0
	for _i in count:
		# 毎回まっさらな味方で始める（1戦目で閃く割合を見るため）
		var battle := BattleState.new(data, rng)
		battle.setup(encounter_id)
		var awakened_here := 0
		var resonated_here := 0
		while battle.outcome == BattleState.Outcome.ONGOING and battle.turn < max_turns:
			for ev in battle.resolve_turn(battle.auto_party_commands()):
				if ev["type"] == "awaken":
					awakened_here += 1
				elif ev["type"] == "resonance":
					resonated_here += 1
		resonances += resonated_here
		if resonated_here > 0:
			battles_with_resonance += 1
		awakenings += awakened_here
		if awakened_here > 0:
			battles_with_awaken += 1
		if battle.outcome == BattleState.Outcome.WIN:
			wins += 1
		elif battle.outcome == BattleState.Outcome.ONGOING:
			timeouts += 1
		total_turns += battle.turn

	print("編成: %s / 戦闘数: %d / 乱数の種: %d" % [encounter_id, count, seed_value])
	print("勝率: %.1f%%（%d勝）" % [100.0 * wins / maxi(count, 1), wins])
	print("平均ターン数: %.2f" % (float(total_turns) / maxi(count, 1)))
	print("開眼: 1戦あたり %.2f 回、開眼が起きた戦闘 %.1f%%" % [
		float(awakenings) / maxi(count, 1), 100.0 * battles_with_awaken / maxi(count, 1)])
	print("共鳴: 1戦あたり %.2f 回、共鳴が起きた戦闘 %.1f%%（味方は狙う敵をランダムに選ぶ）" % [
		float(resonances) / maxi(count, 1), 100.0 * battles_with_resonance / maxi(count, 1)])
	if timeouts > 0:
		print("%dターンで決着しなかった戦闘: %d" % [max_turns, timeouts])
	quit()
