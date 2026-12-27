extends RefCounted
## 歩き回る敵の群れ1つ。1戦ぶんの敵がひとかたまりで動く。
## 見つけると「！」を出してから追ってきて、離れると持ち場へ戻る。ボスは動かない。

enum { ROAM, ALERT, CHASE, RETURN }

const SEE := 4.6
const LOSE := 7.5
const ALERT_TIME := 0.5

## 編成の番号（DungeonRun.picks の番号）
var index := 0
var home := Vector2.ZERO
var roam := 1.5
var boss := false
var pos := Vector2.ZERO
var state := ROAM
## 先頭（いちばん格の高い敵）から順に: {"node", "off"（群れの中心からのずれ）, "p"（いまの場所）, "speed"}
var members: Array = []
var run_speed := 3.4
var _goal := Vector2.ZERO
var _wait := 0.0
var _path: PackedVector2Array = []
var _think := 0.0


## 1コマ進める。hero は先頭の仲間の場所。awake が false なら追わない。見つけた瞬間だけ true を返す
func step(dt: float, hero: Vector2, awake: bool, walk) -> bool:
	var found := false
	var d := pos.distance_to(hero)
	var speed := 0.0
	_think -= dt
	match state:
		ROAM, RETURN:
			if awake and not boss and d < SEE and walk.clear_line(pos, hero):
				state = ALERT
				_wait = ALERT_TIME
				found = true
			elif state == RETURN:
				speed = 2.4
				if _think <= 0.0:
					_think = 0.5
					_path = walk.find_path(pos, home)
				if pos.distance_to(home) < 0.6:
					state = ROAM
					_wait = 1.0
					_goal = pos
			elif roam > 0.0:
				if pos.distance_to(_goal) < 0.15 or _path.is_empty():
					_wait -= dt
					if _wait <= 0.0:
						_wait = randf_range(0.8, 2.4)
						for t in 8:
							var g := home + Vector2.from_angle(randf() * TAU) * randf_range(0.5, 1.0) * roam
							if walk.free_at(g) and walk.clear_line(pos, g):
								_goal = g
								_path = PackedVector2Array([g])
								break
				else:
					speed = 1.1
		ALERT:
			_wait -= dt
			if _wait <= 0.0:
				state = CHASE
				_think = 0.0
		CHASE:
			speed = run_speed
			if _think <= 0.0:
				_think = 0.2
				_path = PackedVector2Array([hero]) if walk.clear_line(pos, hero) else walk.find_path(pos, hero)
			if not awake or d > LOSE or pos.distance_to(home) > 9.0:
				state = RETURN
				_think = 0.0
	if speed > 0.0 and not _path.is_empty():
		var left := speed * dt
		while left > 0.0 and not _path.is_empty():
			var to := _path[0] - pos
			if to.length() <= left:
				pos = _path[0]
				left -= to.length()
				_path.remove_at(0)
			else:
				pos += to.normalized() * left
				left = 0.0
	for m in members:
		var want: Vector2 = pos + m["off"]
		if not walk.free_at(want):
			want = pos + m["off"] * 0.35
		var from: Vector2 = m["p"]
		var next := from.lerp(want, minf(dt * 5.0, 1.0)) if not boss else want
		var v := (next - from) / maxf(dt, 0.001)
		m["p"] = next
		var node = m["node"]
		node.position = walk._up(next)
		var face := v
		if boss or state == ALERT or (state == CHASE and d < 1.6):
			face = hero - next if d < 9.0 else Vector2(0, 1)
		if node.rooted:
			# 水にひそむボスは、近づくと上がってきて、頭だけこちらへ向ける
			if d < 10.5:
				if node.up < 1.0:
					walk.splash(next)
				node.up = 1.0
			node.aim(hero - next, minf(dt * 4.0, 1.0))
		elif face.length() > 0.25 and not node.still:
			node.rotation.y = lerp_angle(node.rotation.y, atan2(face.x, face.y), minf(dt * 9.0, 1.0))
		node.animate(dt, v.length())
	return found


## hero に触れているか
func touches(hero: Vector2) -> bool:
	for m in members:
		if hero.distance_to(m["p"]) < 0.42 + m["node"].radius:
			return true
	return false


## hero にいちばん近い敵の場所と、そこまでの距離
func nearest(hero: Vector2) -> Vector2:
	var best: Vector2 = members[0]["p"]
	for m in members:
		if hero.distance_to(m["p"]) < hero.distance_to(best):
			best = m["p"]
	return best


func reach(hero: Vector2) -> float:
	return hero.distance_to(nearest(hero))
