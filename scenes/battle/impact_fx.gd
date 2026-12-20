extends Control
## 攻撃が当たった所に出す衝撃の輪と火花。progress を 0 → 1 に動かして描く。
## strength（0〜1）が大きいほど輪が大きく、火花が多く長くなる。

var color := Color.WHITE
var strength := 0.5
var progress := 0.0:
	set(v):
		progress = v
		queue_redraw()
var _angles: Array[float] = []
var _lengths: Array[float] = []


func setup(at: Vector2, fx_color: Color, fx_strength: float) -> void:
	position = at
	color = fx_color
	strength = clampf(fx_strength, 0.0, 1.0)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var count := 6 + roundi(8 * strength)
	for i in count:
		_angles.append(TAU * i / count + randf_range(-0.25, 0.25))
		_lengths.append(randf_range(0.7, 1.3))


func _draw() -> void:
	var p := progress
	var e := 1.0 - pow(1.0 - p, 3.0)   # 始めに速く広がる
	var a := 1.0 - p
	# 当たった瞬間の白い芯
	if p < 0.35:
		var core := (18.0 + 22.0 * strength) * (1.0 - p / 0.35)
		draw_circle(Vector2.ZERO, core, Color(1, 1, 1, 0.85 * (1.0 - p / 0.35)))
	# 広がる輪
	var radius := lerpf(10.0, 42.0 + 58.0 * strength, e)
	draw_arc(Vector2.ZERO, radius, 0.0, TAU, 40, Color(color.r, color.g, color.b, a), 2.0 + 6.0 * a * (0.5 + strength))
	# 外へ飛ぶ火花
	for i in _angles.size():
		var dir := Vector2.from_angle(_angles[i])
		var start := (10.0 + (34.0 + 46.0 * strength) * e) * _lengths[i]
		var length := (14.0 + 22.0 * strength) * a * _lengths[i]
		draw_line(dir * start, dir * (start + length), Color(color.r, color.g, color.b, a), 2.0 + 2.0 * strength)
