extends Control
## 攻撃が当たった所に出す効果。progress を 0 → 1 に動かして描く。
## style で形が変わる（武器や技ごとの違い）:
##   slash : 斜めの斬り跡（count 本）と細かい火花      … 刀
##   strike: 太い衝撃の輪と放射状の線                  … 拳・蹴り
##   shot  : 小さな十字の閃光（count 個）と細く長い火花 … 銃
##   bite  : 三本の牙の跡                              … 獣
##   blunt : 横に広がる土ぼこりの輪と破片              … 鈍器
##   muzzle: 撃った側の小さな発射の光
##   beam  : 撃った側から当たった所まで伸びる光の筋（to までの線）
##   heal  : 回復。やわらかい輪と、上へ昇る小さな十字
## strength（0〜1）が大きいほど大きく派手になる。

var style := "strike"
var color := Color.WHITE
var strength := 0.5
var count := 1
## beam のときの終点（この Control からの相対位置）
var to := Vector2.ZERO
var progress := 0.0:
	set(v):
		progress = v
		queue_redraw()
var _angles: Array[float] = []
var _lengths: Array[float] = []
var _offsets: Array[Vector2] = []


func setup(at: Vector2, fx_style: String, fx_color: Color, fx_strength: float, fx_count: int = 1) -> void:
	position = at
	style = fx_style
	color = fx_color
	strength = clampf(fx_strength, 0.0, 1.0)
	count = maxi(fx_count, 1)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sparks := 6 + roundi(8 * strength)
	if style == "shot":
		sparks = 4 + roundi(4 * strength)
	for i in sparks:
		_angles.append(TAU * i / sparks + randf_range(-0.25, 0.25))
		_lengths.append(randf_range(0.7, 1.3))
	for i in count:
		_offsets.append(Vector2(randf_range(-14, 14), randf_range(-12, 12)) if count > 1 else Vector2.ZERO)


func _draw() -> void:
	match style:
		"slash":
			_draw_slash()
		"shot":
			_draw_shot()
		"bite":
			_draw_bite()
		"blunt":
			_draw_blunt()
		"muzzle":
			_draw_muzzle()
		"beam":
			_draw_beam()
		"heal":
			_draw_heal()
		_:
			_draw_strike()


func _ease() -> float:
	return 1.0 - pow(1.0 - progress, 3.0)


func _c(a: float) -> Color:
	return Color(color.r, color.g, color.b, clampf(a, 0.0, 1.0))


func _core(size_px: float) -> void:
	if progress < 0.35:
		var k := 1.0 - progress / 0.35
		draw_circle(Vector2.ZERO, size_px * k, Color(1, 1, 1, 0.85 * k))


func _sparks(scale_len: float, width: float) -> void:
	var e := _ease()
	var a := 1.0 - progress
	for i in _angles.size():
		var dir := Vector2.from_angle(_angles[i])
		var start := (10.0 + (34.0 + 46.0 * strength) * e) * _lengths[i]
		var length := (14.0 + 22.0 * strength) * a * _lengths[i] * scale_len
		draw_line(dir * start, dir * (start + length), _c(a), width)


func _draw_strike() -> void:
	var e := _ease()
	var a := 1.0 - progress
	_core(18.0 + 22.0 * strength)
	for i in count:
		var o: Vector2 = _offsets[i]
		var radius := lerpf(10.0, 42.0 + 58.0 * strength, e)
		draw_arc(o, radius, 0.0, TAU, 40, _c(a), 3.0 + 8.0 * a * (0.5 + strength))
	_sparks(1.0, 2.0 + 2.0 * strength)


func _draw_slash() -> void:
	var a := 1.0 - progress
	# 斬り跡は一瞬で伸び切り、細くなりながら消える
	var grow := minf(progress / 0.18, 1.0)
	var half := (40.0 + 34.0 * strength) * grow
	for i in count:
		var angle := deg_to_rad(-35.0 + 70.0 * i / maxf(count, 1)) if count > 1 else deg_to_rad(-35.0)
		var dir := Vector2.from_angle(angle)
		var normal := Vector2(-dir.y, dir.x)
		var o: Vector2 = _offsets[i]
		var thick := (5.0 + 7.0 * strength) * a
		var poly := PackedVector2Array([
			o - dir * half, o + normal * thick, o + dir * half, o - normal * thick,
		])
		draw_colored_polygon(poly, _c(a))
		draw_line(o - dir * half * 0.8, o + dir * half * 0.8, Color(1, 1, 1, a), maxf(thick * 0.35, 1.0))
	_sparks(0.6, 1.5)


func _draw_shot() -> void:
	var a := 1.0 - progress
	var e := _ease()
	for i in count:
		var o: Vector2 = _offsets[i]
		var r := (10.0 + 16.0 * strength) * (1.0 - progress * 0.6)
		# 十字の閃光
		draw_line(o + Vector2(-r * 1.6, 0), o + Vector2(r * 1.6, 0), _c(a), 3.0)
		draw_line(o + Vector2(0, -r * 1.6), o + Vector2(0, r * 1.6), _c(a), 3.0)
		draw_circle(o, r * 0.55, Color(1, 1, 1, a))
		draw_arc(o, lerpf(4.0, 18.0 + 18.0 * strength, e), 0.0, TAU, 24, _c(a * 0.8), 2.0)
	_sparks(1.5, 1.2)


func _draw_bite() -> void:
	var a := 1.0 - progress
	var grow := minf(progress / 0.15, 1.0)
	var length := (26.0 + 16.0 * strength) * grow
	for i in 3:
		var x := (i - 1) * 13.0
		var from := Vector2(x - 6.0, -length * 0.5)
		var to_p := Vector2(x + 6.0, length * 0.5)
		draw_line(from, to_p, _c(a), 4.0 + 3.0 * strength * a)
	draw_arc(Vector2.ZERO, lerpf(8.0, 30.0 + 20.0 * strength, _ease()), 0.0, TAU, 32, _c(a * 0.6), 2.0)


func _draw_blunt() -> void:
	var a := 1.0 - progress
	var e := _ease()
	_core(16.0 + 20.0 * strength)
	# 横長の輪（地面に広がる土ぼこり）
	var rx := lerpf(14.0, 60.0 + 60.0 * strength, e)
	var pts := PackedVector2Array()
	for i in 41:
		var t := TAU * i / 40.0
		pts.append(Vector2(cos(t) * rx, sin(t) * rx * 0.45 + 18.0))
	draw_polyline(pts, _c(a), 4.0 + 8.0 * a * strength)
	# 破片
	for i in _angles.size():
		var dir := Vector2.from_angle(_angles[i])
		var p := dir * (12.0 + (40.0 + 40.0 * strength) * e) * _lengths[i] + Vector2(0, 30.0 * progress * progress)
		draw_rect(Rect2(p - Vector2(3, 3), Vector2(6, 6)), _c(a))


func _draw_muzzle() -> void:
	var a := 1.0 - progress
	var r := (10.0 + 10.0 * strength) * (1.0 - progress * 0.5)
	draw_circle(Vector2.ZERO, r, Color(1, 1, 0.85, a))
	draw_arc(Vector2.ZERO, r * 1.6, 0.0, TAU, 24, _c(a), 2.0)


func _draw_beam() -> void:
	var a := 1.0 - progress
	var width := (6.0 + 10.0 * strength) * a
	draw_line(Vector2.ZERO, to, _c(a * 0.6), width * 2.0)
	draw_line(Vector2.ZERO, to, Color(1, 1, 1, a), maxf(width * 0.5, 1.0))


func _draw_heal() -> void:
	var a := 1.0 - progress
	draw_arc(Vector2.ZERO, lerpf(14.0, 38.0, _ease()), 0.0, TAU, 32, _c(a * 0.7), 3.0)
	for i in 5:
		var x := (i - 2) * 11.0 + (_lengths[i % _lengths.size()] - 1.0) * 10.0
		var y := 18.0 - 60.0 * progress * _lengths[i % _lengths.size()] - (i % 2) * 8.0
		var r := 4.0
		draw_line(Vector2(x - r, y), Vector2(x + r, y), _c(a), 2.5)
		draw_line(Vector2(x, y - r), Vector2(x, y + r), _c(a), 2.5)
