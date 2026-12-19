extends Node
## 連戦の進み具合と乱数。乱数はゲーム全体でここの1つだけを使う。
## 同じ種（シード）で始めれば同じ戦闘が再現できる。

const PartyProgress = preload("res://scripts/core/party_progress.gd")

var rng := RandomNumberGenerator.new()
var battles_won: int = 0
## 連戦を通して残る味方の成長（開眼で覚えた技と熟練）
var progress := PartyProgress.new()


## seed_value が負なら毎回違う種で始める
func start_run(seed_value: int = -1) -> void:
	if seed_value < 0:
		# 表示した値をそのまま渡せば再現できるよう、正の数の種にする
		seed_value = randi()
	rng.seed = seed_value
	battles_won = 0
	progress = PartyProgress.new()
	print("乱数の種: %d（同じ戦闘を再現するときは start_run にこの値を渡す）" % rng.seed)
