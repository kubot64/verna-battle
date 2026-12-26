extends Control
## 攻撃が当たった所に出す効果。progress を 0 → 1 に動かして描く。
## style で形が変わる（武器や技ごとの違い）:
##   slash : 斜めの斬り跡（count 本）と細かい火花      … 刀
##   strike: 太い衝撃の輪と放射状の線                  … 拳・蹴り
##   thrust: 使った人の側（from_dir）から突き抜ける、まっすぐな穂先  … 槍
##   shot  : 小さな十字の閃光（count 個）と細く長い火花 … 銃
##   bite  : 三本の牙の跡                              … 獣
##   blunt : 横に広がる土ぼこりの輪と破片              … 鈍器
##   muzzle: 撃った側の小さな発射の光
##   beam  : 撃った側から当たった所まで伸びる光の筋（to までの線）
##   heal  : 回復。やわらかい輪と、上へ昇る小さな十字
##   tracer: 銃の弾の光跡。撃った側から当たった所（to）まで、細い光が走り抜ける
##   stroke: 共鳴の一撃。相手を貫く、両端の細い1本の筋（to が向き）。progress 0 でいちばん太く、すぐ細くなって消える。
##           tier が 1 なら決めの一撃で、破片も飛ぶ
## 術の属性ごと（術の当たり、または属性を帯びた共鳴の一撃に重ねる）:
##   fire  : 足もとから立ちのぼる炎の舌と、舞い上がる火の粉
##   water : 王冠のように跳ねる水しぶきと、足もとに広がる波紋
##   earth : 地面から突き出す岩の牙と、飛び散る石くれ
##   wind  : 渦を巻いて回るつむじ風の弧と、横へ流れる風の筋
## strength（0〜1）が大きいほど大きく派手になる。
## 刀の斬り跡は弧を描き、拳は足もとの地面にひびが走る。
##
## tier（段階 0〜3）で重ねる飾りが増える。段階は技の威力から自動で決まる（battle_scene.gd の _fx_tier）。
##   0: 通常攻撃。形だけのいちばん素朴な効果（斬り跡1本・小さな輪・十字だけ）
##   1: 弱い技。きらめき・弾の光跡が付く
##   2: 中くらいの技。残像・地を這う衝撃波が付く
##   3: 強い技。地面のひび、外側にもう一段の斬撃の波、大きな衝撃の二重の輪が付く

var style := "strike"
var color := Color.WHITE
var strength := 0.5
var count := 1
## 段階（0: 通常攻撃 〜 3: 強い技）
var tier := 2
## 左右を反転する（連撃の2回目などで、斬り跡の向きを変える）
var mirror := false
## thrust のときの、使った人の向き（単位ベクトル）
var from_dir := Vector2(0, 1)
## beam のときの終点（この Control からの相対位置）
var to := Vector2.ZERO
var progress := 0.0:
	set(v):
		progress = v
		queue_redraw()
var _angles: Array[float] = []
var _lengths: Array[float] = []
var _offsets: Array[Vector2] = []
## 足もと（地面）までの下向きの距離。大きい敵ほど深い
var ground := 30.0
## 形ごとのばらつき（炎の位置、しぶきの向き、岩の牙の向き、ひびの曲がり方など）
var _rand: Array[float] = []

const FIRE_OUT := Color(1.0, 0.42, 0.12)
const FIRE_IN := Color(1.0, 0.88, 0.35)
const WATER := Color(0.45, 0.8, 1.0)
const EARTH := Color(0.72, 0.56, 0.36)
const EARTH_DARK := Color(0.42, 0.32, 0.22)
const WIND := Color(0.75, 1.0, 0.86)


func setup(at: Vector2, fx_style: String, fx_color: Color, fx_strength: float, fx_count: int = 1, fx_tier: int = 2) -> void:
	position = at
	style = fx_style
	color = fx_color
	strength = clampf(fx_strength, 0.0, 1.0)
	count = maxi(fx_count, 1)
	tier = clampi(fx_tier, 0, 3)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sparks: int = [3, 6, 9, 13][tier]
	if style == "shot":
		sparks = [2, 4, 6, 9][tier]
	for i in sparks:
		_angles.append(TAU * i / sparks + randf_range(-0.25, 0.25))
		_lengths.append(randf_range(0.7, 1.3))
	for i in count:
		_offsets.append(Vector2(randf_range(-14, 14), randf_range(-12, 12)) if count > 1 else Vector2.ZERO)
	for i in 64:
		_rand.append(randf())


func _draw() -> void:
	if tier >= 3 and style not in ["beam", "tracer", "muzzle", "heal", "stroke"]:
		_burst()
	match style:
		"slash":
			_draw_slash()
		"thrust":
			_draw_thrust()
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
		"tracer":
			_draw_tracer()
		"stroke":
			_draw_stroke()
		"fire":
			_draw_fire()
		"water":
			_draw_water()
		"earth":
			_draw_earth()
		"wind":
			_draw_wind()
		_:
			_draw_strike()


## 共鳴の一撃: 両端の細い1本の筋。中は白、縁に色
func _draw_stroke() -> void:
	var dir := to.normalized() if to != Vector2.ZERO else Vector2.RIGHT
	var side := dir.orthogonal()
	var thin := pow(1.0 - progress, 2.5)
	var length := (40.0 + 220.0 * strength) * (1.0 + 0.25 * _ease())
	var width := (6.0 + 17.0 * strength) * thin
	if width > 0.4:
		for layer in [[1.0, _c(0.95)], [0.55, Color.WHITE]]:
			var l: float = length * (0.8 + 0.2 * layer[0])
			var w: float = width * layer[0]
			draw_colored_polygon(PackedVector2Array([-dir * l, -dir * l * 0.15 - side * w, dir * l * 0.15 - side * w,
				dir * l, dir * l * 0.15 + side * w, -dir * l * 0.15 + side * w]), layer[1])
	if tier < 1 or progress <= 0.0:
		return
	# 破片: 筋の両側へ、少ない数を速く飛ばす
	var e := _ease()
	for i in 6 + roundi(6.0 * strength):
		var out := dir.rotated((_rand[i] - 0.5) * 1.5) * (1.0 if i % 2 == 0 else -1.0)
		var at := out * (24.0 + (90.0 + 110.0 * _rand[i + 16]) * e)
		var r := (7.0 + 7.0 * _rand[i + 32]) * (1.0 - progress)
		if r > 0.5:
			draw_colored_polygon(PackedVector2Array([at + out * r * 1.8, at + out.orthogonal() * r * 0.6, at - out * r * 0.8, at - out.orthogonal() * r * 0.6]), _c(1.0))


## 強い技: 外へ広がる大きな二重の衝撃の輪と、中心の白い閃き
func _burst() -> void:
	var a := 1.0 - progress
	var e := _ease()
	for k in 2:
		var r := lerpf(20.0, 96.0 + 40.0 * strength, clampf(e * (1.0 - k * 0.18), 0.0, 1.0))
		draw_arc(Vector2.ZERO, r, 0.0, TAU, 48, _c(a * (0.55 - k * 0.2)), 2.0 + 4.0 * a)
	if progress < 0.22:
		var k2 := 1.0 - progress / 0.22
		draw_circle(Vector2.ZERO, (30.0 + 20.0 * strength) * k2, Color(1, 1, 1, 0.6 * k2))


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


## 槍の突き: 手前から相手を突き抜ける、先のとがった1本の筋。段階が上がると、穂先の光と両わきの筋が付く
func _draw_thrust() -> void:
	var d := -from_dir
	var n := d.orthogonal()
	var a := 1.0 - progress
	var reach := minf(progress / 0.18, 1.0)
	for i in count:
		var o: Vector2 = _offsets[i] + n * (i - (count - 1) / 2.0) * 16.0
		var tip := o + d * (12.0 + (22.0 + 34.0 * strength) * reach)
		var tail := o - d * (46.0 + 60.0 * strength) * (1.0 - 0.55 * progress)
		var w := (2.6 + 6.0 * strength) * a
		var head := 13.0 + 12.0 * strength
		if w > 0.3:
			draw_colored_polygon(PackedVector2Array([tail, tip - d * head + n * w, tip, tip - d * head - n * w]), _c(a))
			draw_line(tail.lerp(tip, 0.3), tip, Color(1, 1, 1, a), 1.5)
		if tier >= 1:
			# 穂先のひし形のきらめき
			var s := (9.0 + 11.0 * strength) * a
			if s > 0.5:
				draw_colored_polygon(PackedVector2Array([tip + d * s * 1.5, tip + n * s * 0.5, tip - d * s * 0.8, tip - n * s * 0.5]), Color(1, 1, 1, 0.9 * a))
	if tier >= 2:
		for side: float in [-1.0, 1.0]:
			var q := n * side * (16.0 + 26.0 * _ease())
			draw_line(q - d * 40.0 * a, q + d * (14.0 + 20.0 * _ease()), _c(a * 0.7), 2.0)
	if tier >= 3:
		_ground_wave()
	_sparks(0.8, 1.2 + 0.5 * tier)


func _draw_strike() -> void:
	var e := _ease()
	var a := 1.0 - progress
	if tier >= 1:
		_core(18.0 + 22.0 * strength)
	for i in count:
		var o: Vector2 = _offsets[i]
		var radius := lerpf(8.0, 30.0 + 70.0 * strength, e)
		draw_arc(o, radius, 0.0, TAU, 40, _c(a), 2.0 + (3.0 + 2.0 * tier) * a * (0.5 + strength))
	if tier >= 2:
		_ground_wave()
	if tier >= 3:
		_cracks()
	_sparks(1.0, 1.5 + 0.8 * tier)


## 拳（中くらい以上）: 地を這う平たい衝撃波
func _ground_wave() -> void:
	var a := 1.0 - progress
	var g := Vector2(0, ground)
	var rx := lerpf(10.0, 70.0 + 60.0 * strength, _ease())
	var ring := PackedVector2Array()
	for i in 33:
		var t := TAU * i / 32.0
		ring.append(g + Vector2(cos(t) * rx, sin(t) * rx * 0.28))
	draw_polyline(ring, _c(a * 0.7), 2.0 + 5.0 * a * strength)


## 拳（強い技）: 足もとの地面に走るひび
func _cracks() -> void:
	var a := 1.0 - progress
	var grow := minf(progress / 0.2, 1.0)
	var g := Vector2(0, ground)
	# ひび（地面に放射状に、ギザギザに曲がりながら）
	var n := 5 + roundi(3 * strength)
	for i in n:
		var theta := TAU * (i + _rand[i] * 0.6) / n
		var dir := Vector2(cos(theta), sin(theta) * 0.32)
		var length := (40.0 + 46.0 * strength) * (0.6 + 0.5 * _rand[i + 8]) * grow
		var normal := Vector2(-dir.y, dir.x).normalized()
		var pts := PackedVector2Array([g])
		for k in 4:
			var jag := (_rand[(i * 4 + k + 16) % 64] - 0.5) * 12.0
			pts.append(g + dir * length * (k + 1) / 4.0 + normal * jag * (1.0 if k < 3 else 0.3))
		draw_polyline(pts, Color(0.08, 0.06, 0.04, a * 0.9), 3.5 + 2.5 * strength * a)
		draw_polyline(pts, _c(a), 1.2 + strength)


func _draw_slash() -> void:
	for i in count:
		var o: Vector2 = _offsets[i]
		var flip := -1.0 if i % 2 == 1 else 1.0
		if mirror:
			flip = -flip
		var rot := deg_to_rad(-25.0 + 22.0 * i) * flip
		# 強い技は外側にもう一段、大きな斬撃の波
		if tier >= 3:
			_crescent(o, rot, flip, progress - 0.04, 0.45, 1.5)
		# 残像（少し遅れて薄く）
		if tier >= 2:
			_crescent(o, rot, flip, progress - 0.08, 0.35)
		_crescent(o, rot, flip, progress, 1.0)
	_sparks(0.6, 1.0 + 0.4 * tier)
	if tier >= 1 and progress < 0.3:
		# 刃が抜けた所のきらめき
		var k := 1.0 - progress / 0.3
		var r := (16.0 + 14.0 * strength) * k
		draw_line(Vector2(-r, 0), Vector2(r, 0), Color(1, 1, 1, k), 2.0)
		draw_line(Vector2(0, -r * 0.6), Vector2(0, r * 0.6), Color(1, 1, 1, k), 2.0)


## 三日月の斬り跡。弧の頭が一気に走り、尾が追いかけて細くなって消える
func _crescent(o: Vector2, rot: float, flip: float, t: float, alpha: float, size: float = 1.0) -> void:
	if t <= 0.0:
		return
	var radius := (34.0 + 44.0 * strength) * size
	var span := deg_to_rad(130.0)
	var head := minf(t / 0.22, 1.0)
	var tail := clampf((t - 0.12) / 0.6, 0.0, 1.0)
	if head - tail < 0.02:
		return
	# 弧の中心は当たった所の少し後ろ。flip が負なら左右を反転する
	var center := Vector2(-radius * 0.55, 0).rotated(rot)
	var start := rot - span / 2.0
	var thick := (4.0 + 14.0 * strength) * (1.0 - t * 0.6) * (0.6 if size > 1.0 else 1.0)
	var outer := PackedVector2Array()
	var inner := PackedVector2Array()
	var mid := PackedVector2Array()
	var steps := 16
	var mirror := Vector2(flip, 1.0)
	for k in steps + 1:
		var u := lerpf(tail, head, float(k) / steps)
		var dir := Vector2.from_angle(start + span * u)
		var w := thick * sin(PI * clampf((u - tail) / maxf(head - tail, 0.001), 0.0, 1.0)) * (0.4 + 0.6 * u)
		outer.append(o + (center + dir * (radius + w)) * mirror)
		inner.append(o + (center + dir * (radius - w * 0.4)) * mirror)
		mid.append(o + (center + dir * (radius + w * 0.3)) * mirror)
	var poly := outer.duplicate()
	inner.reverse()
	poly.append_array(inner)
	var fade := clampf(1.0 - t, 0.0, 1.0) * alpha
	if poly.size() >= 3:
		draw_colored_polygon(poly, _c(fade * 0.85))
	draw_polyline(mid, Color(1, 1, 1, fade), maxf(thick * 0.25, 1.0))


func _draw_shot() -> void:
	var a := 1.0 - progress
	var e := _ease()
	for i in count:
		var o: Vector2 = _offsets[i]
		var r := (6.0 + 20.0 * strength) * (1.0 - progress * 0.6)
		# 十字の閃光
		draw_line(o + Vector2(-r * 1.6, 0), o + Vector2(r * 1.6, 0), _c(a), 3.0)
		draw_line(o + Vector2(0, -r * 1.6), o + Vector2(0, r * 1.6), _c(a), 3.0)
		draw_circle(o, r * 0.55, Color(1, 1, 1, a))
		if tier >= 1:
			draw_arc(o, lerpf(4.0, 18.0 + 18.0 * strength, e), 0.0, TAU, 24, _c(a * 0.8), 2.0)
		if tier >= 2:
			draw_arc(o, lerpf(6.0, 30.0 + 26.0 * strength, e), 0.0, TAU, 24, _c(a * 0.5), 1.5)
	_sparks(1.5, 1.0 + 0.3 * tier)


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


## 銃の光跡。頭が先に走り、少し遅れて尾が追う。count が多いと少しずれて何発も
func _draw_tracer() -> void:
	var length := to.length()
	if length < 1.0:
		return
	var dir := to / length
	var normal := Vector2(-dir.y, dir.x)
	for i in count:
		var t := progress * 1.3 - i * 0.12
		if t <= 0.0:
			continue
		var head := minf(t / 0.55, 1.0)
		var tail := clampf((t - 0.18) / 0.55, 0.0, 1.0)
		if head <= tail:
			continue
		var side := normal * ((i - (count - 1) / 2.0) * 7.0)
		var p1 := dir * length * tail + side
		var p2 := dir * length * head + side
		var a := clampf(1.2 - t, 0.0, 1.0)
		draw_line(p1, p2, _c(a * 0.55), 2.0 + 3.0 * tier + 3.0 * strength)
		draw_line(p1, p2, Color(1, 1, 0.92, a), 1.0 + 0.6 * tier)
		draw_circle(p2, 2.0 + tier + 2.0 * strength, Color(1, 1, 0.95, a))


## 炎: 足もとから炎の舌が立ちのぼり、火の粉が舞い上がる
func _draw_fire() -> void:
	var a := clampf(1.0 - progress * 1.05, 0.0, 1.0)
	var rise := minf(progress / 0.25, 1.0)
	var g := Vector2(0, ground * 0.8)
	var n := 3 + 2 * tier
	var width := 30.0 + 14.0 * tier + 20.0 * strength
	for i in n:
		var x := (_rand[i] - 0.5) * width
		var flicker := 0.75 + 0.25 * sin(progress * 28.0 + _rand[i + 10] * TAU)
		var h := (48.0 + 56.0 * strength) * (0.6 + 0.5 * _rand[i + 20]) * rise * flicker * (1.0 - progress * 0.5)
		var w := (8.0 + 6.0 * strength) * (0.7 + 0.5 * _rand[i + 30])
		var base := g + Vector2(x, 0)
		_flame(base, w, h, Color(FIRE_OUT, a * 0.9))
		_flame(base + Vector2(0, -2), w * 0.55, h * 0.62, Color(FIRE_IN, a))
	# 火の粉
	for i in 8 + roundi(6 * strength):
		var t := progress * (0.8 + 0.6 * _rand[i + 40]) + _rand[i + 2] * 0.2
		var p := g + Vector2((_rand[i + 5] - 0.5) * width * 1.3 + sin(t * 9.0 + i) * 6.0, -t * (70.0 + 50.0 * strength))
		draw_circle(p, 1.6 + 1.4 * _rand[i + 12], Color(FIRE_IN, a * (1.0 - t * 0.5)))
	_core(14.0 + 14.0 * strength)


func _flame(base: Vector2, w: float, h: float, col: Color) -> void:
	if h < 2.0:
		return
	var pts := PackedVector2Array()
	for k in 13:
		var t := PI * k / 12.0
		pts.append(base + Vector2(cos(t) * w, sin(t) * w * 0.5))
	pts.append(base + Vector2(-w * 0.55, -h * 0.45))
	pts.append(base + Vector2(sin(h) * 3.0, -h))
	pts.append(base + Vector2(w * 0.55, -h * 0.45))
	draw_colored_polygon(pts, col)


## 水: 王冠のように跳ねるしぶきと、足もとに広がる波紋
func _draw_water() -> void:
	var a := clampf(1.0 - progress, 0.0, 1.0)
	var e := _ease()
	var g := Vector2(0, ground * 0.7)
	# 波紋（2重）
	for k in 2:
		var t := clampf(progress * 1.2 - k * 0.2, 0.0, 1.0)
		if t <= 0.0:
			continue
		var rx := lerpf(8.0, 64.0 + 46.0 * strength, 1.0 - pow(1.0 - t, 2.0))
		var ring := PackedVector2Array()
		for i in 33:
			var ang := TAU * i / 32.0
			ring.append(g + Vector2(cos(ang) * rx, sin(ang) * rx * 0.3))
		draw_polyline(ring, Color(WATER, (1.0 - t) * 0.8), 2.5)
	# 中心で一瞬立つ水柱
	if progress < 0.4:
		var k := 1.0 - progress / 0.4
		var hh := (30.0 + 30.0 * strength) * minf(progress / 0.1, 1.0)
		draw_line(g, g + Vector2(0, -hh), Color(WATER, k * 0.8), 10.0 * k + 2.0)
		draw_line(g, g + Vector2(0, -hh), Color(1, 1, 1, k), 3.0 * k + 1.0)
	# しぶき（上へ跳ねて落ちる）
	var n := 6 + 4 * tier
	for i in n:
		var ang := lerpf(-PI * 0.95, -PI * 0.05, (i + _rand[i] * 0.8) / n)
		var speed := (130.0 + 90.0 * strength) * (0.6 + 0.6 * _rand[i + 20])
		var t := progress
		var p := g + Vector2(cos(ang), sin(ang)) * speed * t + Vector2(0, 200.0 * t * t)
		var r := (3.5 + 3.5 * _rand[i + 30]) * (1.0 - t * 0.4)
		draw_circle(p, r, Color(WATER, a))
		draw_circle(p - Vector2(r * 0.3, r * 0.3), r * 0.4, Color(1, 1, 1, a * 0.8))
	draw_arc(Vector2.ZERO, lerpf(6.0, 26.0 + 20.0 * strength, e), 0.0, TAU, 28, Color(1, 1, 1, a * 0.6), 2.0)


## 地: 地面から岩の牙が突き出し、石くれが飛ぶ
func _draw_earth() -> void:
	var a := clampf(1.3 - progress * 1.3, 0.0, 1.0)
	var g := Vector2(0, ground)
	# 突き出して、最後に沈む
	var up := minf(progress / 0.16, 1.0)
	up = 1.0 - pow(1.0 - up, 3.0)
	if progress > 0.7:
		up *= 1.0 - (progress - 0.7) / 0.3
	var n := 2 + tier
	var width := 36.0 + 16.0 * tier + 24.0 * strength
	for i in n:
		var x := lerpf(-width / 2.0, width / 2.0, (i + 0.5) / n) + (_rand[i] - 0.5) * 10.0
		var lean := (x / width) * 0.8 + (_rand[i + 8] - 0.5) * 0.3
		var h := (40.0 + 46.0 * strength) * (0.55 + 0.6 * _rand[i + 16]) * up
		if i == n / 2:
			h *= 1.25
		var w := (10.0 + 6.0 * strength) * (0.8 + 0.4 * _rand[i + 24])
		var base := g + Vector2(x, 0)
		var tip := base + Vector2(lean * h, -h)
		draw_colored_polygon(PackedVector2Array([base + Vector2(-w, 0), tip, base + Vector2(w, 0)]), Color(EARTH_DARK, a))
		draw_colored_polygon(PackedVector2Array([base + Vector2(-w, 0), tip, base + Vector2(w * 0.1, 0)]), Color(EARTH, a))
		draw_line(base + Vector2(-w * 0.4, -h * 0.1), tip, Color(1, 0.95, 0.8, a * 0.5), 1.5)
	# 石くれ
	for i in 8 + roundi(6 * strength):
		var ang := lerpf(-PI * 0.9, -PI * 0.1, _rand[i + 32])
		var speed := (80.0 + 70.0 * strength) * (0.5 + 0.7 * _rand[i + 40])
		var t := progress
		var p := g + Vector2(cos(ang), sin(ang)) * speed * t + Vector2(0, 260.0 * t * t)
		var r := 2.5 + 3.0 * _rand[i + 48]
		draw_rect(Rect2(p - Vector2(r, r), Vector2(r * 2.0, r * 2.0)), Color(EARTH, a))
	_core(16.0 + 16.0 * strength)


## 風: 渦を巻いて回るつむじ風の弧と、横へ流れる風の筋
func _draw_wind() -> void:
	var a := clampf(1.0 - progress, 0.0, 1.0)
	var spin := progress * TAU * 1.6
	var rings := 2 + tier
	var lift := minf(progress / 0.3, 1.0)
	for i in rings:
		# 下は細く、上へ行くほど広がる竜巻の形
		var r := (12.0 + 9.0 * i) * (0.7 + 0.5 * strength) * (0.6 + 0.6 * lift)
		var y := ground * 0.8 - i * 16.0 * lift
		var start := spin * (1.0 + 0.3 * i) + _rand[i] * TAU
		var pts := PackedVector2Array()
		for k in 17:
			var ang := start + PI * 1.3 * k / 16.0
			pts.append(Vector2(cos(ang) * r, sin(ang) * r * 0.42 + y))
		draw_polyline(pts, Color(WIND, a * (0.95 - 0.08 * i)), 3.0 + 2.5 * strength * a)
		draw_polyline(pts, Color(1, 1, 1, a * 0.5), 1.0)
	# 横へ流れる筋
	for i in 2 + 2 * tier:
		var y := (_rand[i + 10] - 0.5) * 70.0
		var t := clampf(progress * 1.4 - _rand[i + 20] * 0.3, 0.0, 1.0)
		var x := lerpf(-70.0, 70.0, t)
		var len_px := (20.0 + 26.0 * strength) * (1.0 - t)
		var dir := -1.0 if i % 2 == 0 else 1.0
		draw_line(Vector2(x * dir, y), Vector2((x - len_px) * dir, y + 3.0), Color(WIND, (1.0 - t) * 0.8), 1.8)
