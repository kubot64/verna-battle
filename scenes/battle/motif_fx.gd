extends Control
## 技ごとの「見た目の種類」（skills.json の hit.motif）。当たりの効果（impact_fx.gd）の上に重ねて、
## 技の名前や説明に合った形を出す。progress を 0 → 1 に動かして描く。
##
## 派手さの量は段階（tier 0〜3、威力から決まる）と strength で決まり、ここでは形だけを決める。
## 技を足すときは、hit に "motif" を1つ書けばよい（書かなければ重ねない）。dir で向きを変えられるものもある。
##
##   kick     : 蹴りの軌跡（太い弧と風を切る線）。dir: up（蹴り上げ）/ down（蹴り落とし）/ 省略で横
##   wave     : 横へ走る波頭と白いしぶき
##   spin     : 回って斬る、ぐるりと一周する斬撃
##   light    : 放射する光の筋と横一文字の閃光
##   star     : 四つの角を持つ星のきらめき
##   thunder  : 上から落ちるジグザグの稲妻
##   steam    : もくもくと広がって昇る蒸気（煙）
##   spark    : パチパチと散る小さな電光
##   blast    : 火の玉がはじけて煙の輪が残る爆発
##   rock     : 飛び散る岩のかけら。dir: down で上から降る（落盤）、up で下から突き上げる
##   ice      : 外へ飛ぶ氷の欠片
##   snow     : ふわりと舞い落ちる雪の結晶
##   crystal  : 色の光る結晶の欠片
##   palm     : 大きな手のひらの形と、押しこむ圧の輪
##   vortex   : 中心へ巻きこむ渦
##   pierce   : 撃った側・突いた側から一直線に貫く槍の筋
##   dash     : 横へ駆け抜ける速さの線
##   ricochet : あちこちで跳ね返って当たる弾の折れ線
##   vein     : 枝分かれして光る力の脈
##   sound    : 広がる音の波の弧
##   web      : 張りついていく蜘蛛の糸
##   poison   : 立ちのぼる毒の泡
##   gate     : 上から落ちてくる、先のとがった鉄格子
##   banner   : 風になびいて広がる旗
##   shadow   : 足もとに広がる影と、そこから突き出す黒い刃
##   moon     : 辺りが暗くなり、細い月がひとつ光る

var motif := ""
var dir := ""
var color := Color.WHITE
var strength := 0.5
var tier := 2
## 技を出した側の向き（当たった所から見た単位ベクトル）。わからなければ下（味方の側）
var source := Vector2(0, 1)
var ground := 30.0
var progress := 0.0:
	set(v):
		progress = v
		queue_redraw()
var _r: Array[float] = []


func setup(at: Vector2, fx_motif: String, fx_color: Color, fx_strength: float, fx_tier: int, fx_dir: String = "") -> void:
	position = at
	motif = fx_motif
	color = fx_color
	strength = clampf(fx_strength, 0.0, 1.0)
	tier = clampi(fx_tier, 0, 3)
	dir = fx_dir
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for i in 96:
		_r.append(randf())


func _a() -> float:
	return clampf(1.0 - progress, 0.0, 1.0)


func _e() -> float:
	return 1.0 - pow(1.0 - progress, 3.0)


func _c(a: float, col: Color = color) -> Color:
	return Color(col.r, col.g, col.b, clampf(a, 0.0, 1.0))


## 大きさのものさし（段階と強さで 0.6〜1.5 くらい）
func _k() -> float:
	return 0.6 + 0.18 * tier + 0.35 * strength


func _draw() -> void:
	if has_method("_m_" + motif):
		call("_m_" + motif)


## 細くなりながら消える弧（頭が走り、尾が追う）。蹴り・回転斬りに使う
func _trail(center: Vector2, radius: float, a0: float, a1: float, width: float, col: Color, t: float) -> void:
	var head := minf(t / 0.3, 1.0)
	var tail := clampf((t - 0.15) / 0.6, 0.0, 1.0)
	if head - tail < 0.02:
		return
	var outer := PackedVector2Array()
	var inner := PackedVector2Array()
	for k in 19:
		var u := lerpf(tail, head, k / 18.0)
		var ang := lerpf(a0, a1, u)
		var w := width * sin(PI * clampf((u - tail) / maxf(head - tail, 0.001), 0.0, 1.0)) * (0.3 + 0.7 * u)
		outer.append(center + Vector2.from_angle(ang) * (radius + w))
		inner.append(center + Vector2.from_angle(ang) * (radius - w * 0.5))
	inner.reverse()
	var poly := outer.duplicate()
	poly.append_array(inner)
	if poly.size() >= 3:
		draw_colored_polygon(poly, col)
	draw_polyline(outer, Color(1, 1, 1, col.a), 1.5)


func _m_kick() -> void:
	var k := _k()
	var r := 48.0 * k
	# 弧が当たった所のすぐそばを通るように中心を置く
	var a0 := deg_to_rad(200.0)
	var a1 := deg_to_rad(340.0)
	var center := Vector2(0, r * 0.8)
	if dir == "up":
		a0 = deg_to_rad(140.0)
		a1 = deg_to_rad(265.0)
		center = Vector2(r * 0.85, r * 0.3)
	elif dir == "down":
		a0 = deg_to_rad(220.0)
		a1 = deg_to_rad(95.0)
		center = Vector2(r * 0.85, -r * 0.3)
	_trail(center, r, a0, a1, 14.0 * k, _c(_a() * 0.95), progress)
	# 風を切る線（弧に沿って外側に3本）
	for i in 2 + tier:
		var off := 12.0 + 9.0 * i
		var t := clampf(progress * 1.3 - 0.08 * i, 0.0, 1.0)
		var ang := lerpf(a0, a1, minf(t / 0.35, 1.0))
		var p := center + Vector2.from_angle(ang) * (r + off)
		var tangent := Vector2.from_angle(ang + PI / 2.0 * signf(a1 - a0))
		draw_line(p, p - tangent * 18.0 * k, _c((1.0 - t) * 0.7), 1.5)


func _m_wave() -> void:
	var k := _k()
	var a := _a()
	var width := 140.0 * k
	var shift := lerpf(-width * 0.45, width * 0.25, _e())
	var base_y := 26.0
	var top := PackedVector2Array()
	for i in 25:
		var x := lerpf(-width / 2.0, width / 2.0, i / 24.0)
		var crest := exp(-pow((x - shift) / (26.0 * k), 2.0))
		var y := base_y - (10.0 + 46.0 * k * crest) * (0.4 + 0.6 * minf(progress / 0.25, 1.0)) - 4.0 * sin(x * 0.12 + progress * 9.0)
		top.append(Vector2(x, y))
	var poly := top.duplicate()
	poly.append(Vector2(width / 2.0, base_y + 8.0))
	poly.append(Vector2(-width / 2.0, base_y + 8.0))
	draw_colored_polygon(poly, _c(a * 0.45))
	draw_polyline(top, _c(a), 3.0 + 2.0 * k * a)
	draw_polyline(top, Color(1, 1, 1, a * 0.9), 1.5)
	# 波頭の巻きと白いしぶき
	var crest_p := Vector2(shift, base_y - (10.0 + 46.0 * k))
	draw_arc(crest_p + Vector2(10.0 * k, 8.0 * k), 12.0 * k, PI, PI * 2.4, 14, Color(1, 1, 1, a * 0.85), 2.5)
	for i in 4 + 3 * tier:
		var ang := lerpf(-PI * 0.9, -PI * 0.2, _r[i])
		var t := progress
		var p := crest_p + Vector2.from_angle(ang) * (30.0 + 40.0 * _r[i + 20]) * k * t + Vector2(0, 90.0 * t * t)
		draw_circle(p, 2.0 + 2.0 * _r[i + 40], Color(1, 1, 1, a))


func _m_spin() -> void:
	var k := _k()
	var r := 44.0 * k
	var start := _r[0] * TAU
	_trail(Vector2.ZERO, r, start, start + TAU * 0.95, 9.0 * k, _c(_a() * 0.75), progress)
	if tier >= 2:
		_trail(Vector2.ZERO, r * 0.7, start + PI, start + PI + TAU * 0.8, 6.0 * k, _c(_a() * 0.5), progress - 0.06)
	draw_arc(Vector2.ZERO, r * (0.9 + 0.5 * _e()), 0.0, TAU, 40, _c(_a() * 0.35), 1.5)


func _m_light() -> void:
	var k := _k()
	var a := _a()
	var grow := minf(progress / 0.2, 1.0)
	var n := 6 + 3 * tier
	var turn := progress * 0.6
	for i in n:
		var ang := TAU * i / n + turn + _r[i] * 0.2
		var length := (50.0 + 50.0 * _r[i + 10]) * k * grow
		var d := Vector2.from_angle(ang)
		var side := Vector2(-d.y, d.x) * (3.0 + 2.0 * k) * a
		draw_colored_polygon(PackedVector2Array([side, d * length, -side]), _c(a * 0.75))
	# 横一文字の閃光
	var flare := (70.0 + 50.0 * k) * grow
	draw_line(Vector2(-flare, 0), Vector2(flare, 0), _c(a * 0.6), 6.0 * a + 1.0)
	draw_line(Vector2(-flare * 0.8, 0), Vector2(flare * 0.8, 0), Color(1, 1, 1, a), 2.0)
	draw_circle(Vector2.ZERO, (10.0 + 8.0 * k) * a, Color(1, 1, 0.92, a))


func _star(at: Vector2, size: float, col: Color) -> void:
	var w := size * 0.22
	draw_colored_polygon(PackedVector2Array([at + Vector2(0, -size), at + Vector2(w, -w), at + Vector2(size, 0), at + Vector2(w, w),
		at + Vector2(0, size), at + Vector2(-w, w), at + Vector2(-size, 0), at + Vector2(-w, -w)]), col)


func _m_star() -> void:
	var k := _k()
	var a := _a()
	var pop := sin(PI * minf(progress / 0.5, 1.0))
	_star(Vector2.ZERO, (26.0 + 18.0 * k) * (0.4 + 0.8 * pop), _c(a))
	_star(Vector2.ZERO, (14.0 + 8.0 * k) * (0.4 + 0.8 * pop), Color(1, 1, 1, a))
	for i in 3 + 2 * tier:
		var ang := TAU * _r[i]
		var p := Vector2.from_angle(ang) * (30.0 + 50.0 * _r[i + 12]) * k * _e()
		var tw := absf(sin(progress * 14.0 + _r[i + 24] * TAU))
		_star(p, (5.0 + 6.0 * _r[i + 36]) * k * tw, _c(a))


func _bolt(from: Vector2, to_p: Vector2, seed_at: int, width: float, a: float) -> PackedVector2Array:
	var pts := PackedVector2Array([from])
	var segs := 7
	var d := to_p - from
	var normal := Vector2(-d.y, d.x).normalized()
	for i in range(1, segs):
		pts.append(from + d * (float(i) / segs) + normal * (_r[(seed_at + i) % 96] - 0.5) * 34.0)
	pts.append(to_p)
	draw_polyline(pts, _c(a * 0.6), width * 2.5)
	draw_polyline(pts, Color(1, 1, 1, a), width)
	return pts


func _m_thunder() -> void:
	var k := _k()
	var a := _a()
	# 落ちるのは一瞬、そのあと2回ちらつく
	var flicker := 1.0 if progress < 0.18 or (progress > 0.3 and progress < 0.38) or (progress > 0.5 and progress < 0.55) else 0.25
	var top := Vector2((_r[0] - 0.5) * 30.0, -110.0)
	var pts := _bolt(top, Vector2.ZERO, 3, 2.0 + 1.5 * k, a * flicker)
	if tier >= 2:
		var mid := pts[3]
		_bolt(mid, mid + Vector2(40.0 * k * (1.0 if _r[5] > 0.5 else -1.0), 60.0), 20, 1.2 + k, a * flicker * 0.8)
	draw_circle(Vector2.ZERO, (16.0 + 10.0 * k) * a, Color(1, 1, 0.85, a * 0.7 * flicker))


func _m_steam() -> void:
	var k := _k()
	var a := _a()
	for i in 5 + 2 * tier:
		var ang := TAU * _r[i]
		var t := _e()
		var p := Vector2.from_angle(ang) * (14.0 + 40.0 * _r[i + 10]) * k * t + Vector2(0, -36.0 * progress * k)
		var rad := (10.0 + 12.0 * _r[i + 20]) * k * (0.5 + 0.8 * t)
		draw_circle(p, rad, Color(0.92, 0.95, 1.0, a * 0.45))
		draw_circle(p + Vector2(-rad * 0.25, -rad * 0.25), rad * 0.55, Color(1, 1, 1, a * 0.35))


func _m_spark() -> void:
	var k := _k()
	var a := _a()
	for i in 6 + 3 * tier:
		var on := sin(progress * 30.0 + _r[i] * TAU) > -0.2
		if not on:
			continue
		var ang := TAU * _r[i + 10]
		var p := Vector2.from_angle(ang) * (16.0 + 46.0 * _r[i + 20]) * k * (0.4 + 0.6 * _e())
		var d := Vector2.from_angle(ang + 1.2)
		var n := Vector2(-d.y, d.x)
		var l := (7.0 + 7.0 * _r[i + 30]) * k
		var pts := PackedVector2Array([p - d * l, p - d * l * 0.2 + n * 4.0, p + d * l * 0.2 - n * 4.0, p + d * l])
		draw_polyline(pts, _c(a), 2.0)
		draw_polyline(pts, Color(1, 1, 1, a), 0.8)


func _m_blast() -> void:
	var k := _k()
	var a := _a()
	var e := _e()
	# 煙の輪（あとに残る）
	draw_arc(Vector2.ZERO, (20.0 + 60.0 * k) * e, 0.0, TAU, 40, Color(0.35, 0.32, 0.3, a * 0.6), 6.0 * a + 2.0)
	# 火の玉（いくつか重なってはじける）
	for i in 3 + tier:
		var ang := TAU * _r[i]
		var p := Vector2.from_angle(ang) * 16.0 * k * e * _r[i + 8]
		var rad := (14.0 + 14.0 * _r[i + 16]) * k * (0.5 + 0.7 * minf(progress / 0.25, 1.0)) * (1.0 - progress * 0.6)
		draw_circle(p, rad, Color(1.0, 0.45, 0.15, a * 0.85))
		draw_circle(p, rad * 0.62, Color(1.0, 0.8, 0.3, a))
		draw_circle(p, rad * 0.3, Color(1, 1, 0.9, a))
	for i in 6 + 3 * tier:
		var ang := TAU * _r[i + 30]
		var p := Vector2.from_angle(ang) * (20.0 + 70.0 * _r[i + 40]) * k * e
		draw_rect(Rect2(p - Vector2(2.5, 2.5), Vector2(5, 5)), Color(0.3, 0.25, 0.2, a))


func _chunk(at: Vector2, size: float, rot: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 5:
		var ang := rot + TAU * i / 5.0
		pts.append(at + Vector2.from_angle(ang) * size * (0.7 + 0.3 * _r[(i * 7 + int(size)) % 96]))
	draw_colored_polygon(pts, col)


func _m_rock() -> void:
	var k := _k()
	var a := clampf(1.3 - progress * 1.3, 0.0, 1.0)
	var rock := color.lerp(Color(0.6, 0.5, 0.4), 0.5)
	for i in 5 + 3 * tier:
		var size := (4.0 + 6.0 * _r[i]) * k
		var p: Vector2
		if dir == "down":
			# 上から降ってくる
			var x := (_r[i + 10] - 0.5) * 110.0 * k
			var delay := _r[i + 20] * 0.3
			var t := clampf((progress - delay) / 0.45, 0.0, 1.2)
			p = Vector2(x, lerpf(-170.0, ground * 0.6, minf(t, 1.0)) - (24.0 * (t - 1.0) if t > 1.0 else 0.0))
		elif dir == "up":
			var ang := lerpf(-PI * 0.8, -PI * 0.2, _r[i + 10])
			p = Vector2(0, ground) + Vector2.from_angle(ang) * (60.0 + 60.0 * _r[i + 20]) * k * progress + Vector2(0, 200.0 * progress * progress)
		else:
			var ang := TAU * _r[i + 10]
			p = Vector2.from_angle(ang) * (16.0 + 70.0 * _r[i + 20]) * k * _e() + Vector2(0, 80.0 * progress * progress)
		_chunk(p, size, progress * 6.0 * (_r[i + 30] - 0.5) + _r[i + 40] * TAU, _c(a, rock))


func _shard(at: Vector2, d: Vector2, length: float, width: float, col: Color) -> void:
	var n := Vector2(-d.y, d.x) * width
	draw_colored_polygon(PackedVector2Array([at - d * length * 0.4, at + n, at + d * length, at - n]), col)
	draw_line(at - d * length * 0.3, at + d * length * 0.9, Color(1, 1, 1, col.a), 1.0)


func _m_ice() -> void:
	var k := _k()
	var a := _a()
	var ice := Color(0.72, 0.93, 1.0)
	for i in 6 + 3 * tier:
		var d := Vector2.from_angle(TAU * i / (6 + 3 * tier) + _r[i] * 0.4)
		var p := d * (10.0 + 50.0 * _r[i + 10]) * k * _e()
		_shard(p, d, (12.0 + 12.0 * _r[i + 20]) * k, (3.0 + 2.0 * k), _c(a, ice))


func _flake(at: Vector2, size: float, col: Color) -> void:
	for i in 3:
		var d := Vector2.from_angle(PI * i / 3.0) * size
		draw_line(at - d, at + d, col, 1.5)


func _m_snow() -> void:
	var k := _k()
	var a := _a()
	for i in 8 + 4 * tier:
		var x := (_r[i] - 0.5) * 130.0 * k + sin(progress * 6.0 + i) * 8.0
		var y := lerpf(-70.0, 50.0, progress * (0.6 + 0.6 * _r[i + 10])) + (_r[i + 20] - 0.5) * 60.0
		_flake(Vector2(x, y), (3.0 + 4.0 * _r[i + 30]) * k, Color(1, 1, 1, a * 0.9))


func _m_crystal() -> void:
	var k := _k()
	var a := _a()
	var tints := [Color(0.6, 1.0, 1.0), Color(1.0, 0.7, 1.0), Color(1.0, 1.0, 0.65)]
	for i in 5 + 3 * tier:
		var ang := TAU * _r[i]
		var d := Vector2.from_angle(ang)
		var p := d * (12.0 + 56.0 * _r[i + 10]) * k * _e()
		var s := (6.0 + 8.0 * _r[i + 20]) * k
		var rot := Vector2.from_angle(progress * 5.0 + _r[i + 30] * TAU)
		var n := Vector2(-rot.y, rot.x)
		var col: Color = tints[i % 3]
		draw_colored_polygon(PackedVector2Array([p + rot * s, p + n * s * 0.5, p - rot * s, p - n * s * 0.5]), _c(a * 0.85, col))
		if absf(sin(progress * 12.0 + i)) > 0.8:
			_star(p, s * 0.9, Color(1, 1, 1, a))


func _m_palm() -> void:
	var k := _k()
	var a := _a()
	var grow := 0.6 + 0.5 * _e()
	var s := 22.0 * k * grow
	var col := _c(a * 0.55)
	# 手のひら（丸みのある四角）と4本の指、親指
	draw_rect(Rect2(Vector2(-s, -s * 0.6), Vector2(s * 2.0, s * 1.8)), col)
	for i in 4:
		var x := -s + s * 0.5 * i + s * 0.25
		draw_rect(Rect2(Vector2(x - s * 0.2, -s * 1.6 - (0.2 if i in [1, 2] else 0.0) * s), Vector2(s * 0.4, s * 1.05)), col)
		draw_circle(Vector2(x, -s * 1.6 - (0.2 if i in [1, 2] else 0.0) * s), s * 0.2, col)
	draw_colored_polygon(PackedVector2Array([Vector2(-s, 0), Vector2(-s * 1.7, -s * 0.7), Vector2(-s * 1.45, -s * 0.95), Vector2(-s, -s * 0.5)]), col)
	for i in 1 + tier:
		var r := lerpf(10.0, 60.0 + 30.0 * i, clampf(progress * 1.2 - i * 0.1, 0.0, 1.0)) * k
		draw_rect(Rect2(Vector2(-r, -r * 0.8), Vector2(r * 2.0, r * 1.6)), _c(a * 0.5), false, 2.0)


func _m_vortex() -> void:
	var k := _k()
	var a := _a()
	for arm in 2 + (1 if tier >= 2 else 0):
		var pts := PackedVector2Array()
		var base := TAU * arm / 3.0 + progress * 9.0
		for i in 33:
			var t := i / 32.0
			var r := (8.0 + 62.0 * t) * k * (1.0 - 0.6 * progress)
			pts.append(Vector2.from_angle(base + t * TAU * 1.4) * r * Vector2(1.0, 0.75))
		draw_polyline(pts, _c(a * 0.85), 2.5 + k)
		draw_polyline(pts, Color(1, 1, 1, a * 0.5), 1.0)


func _m_pierce() -> void:
	var k := _k()
	var a := _a()
	var d := -source
	var n := Vector2(-d.y, d.x)
	var grow := minf(progress / 0.15, 1.0)
	var back := d * -120.0 * k
	var front := d * 60.0 * k * grow
	draw_colored_polygon(PackedVector2Array([back + n * 6.0 * k * a, front, back - n * 6.0 * k * a]), _c(a * 0.75))
	draw_line(back * 0.7, front, Color(1, 1, 1, a), 1.8)
	for i in 3 + tier:
		var off := (_r[i] - 0.5) * 50.0 * k
		var t := clampf(progress * 1.4 - _r[i + 10] * 0.3, 0.0, 1.0)
		var p := n * off + d * lerpf(-90.0, 40.0, t) * k
		draw_line(p, p - d * 26.0 * k, _c((1.0 - t) * 0.8), 1.5)


func _m_gate() -> void:
	var k := _k()
	var fall := minf(progress / 0.22, 1.0)
	var a := clampf((1.0 - progress) * 1.6, 0.0, 1.0)
	var w := 92.0 * k
	var bottom := lerpf(-130.0, ground, fall * fall)
	var top := bottom - 96.0 * k
	var bars := 5 + tier
	for i in bars:
		var x := lerpf(-w / 2.0, w / 2.0, i / float(bars - 1))
		draw_line(Vector2(x, top), Vector2(x, bottom - 12.0), _c(a * 0.9), 4.0)
		draw_colored_polygon(PackedVector2Array([Vector2(x - 5, bottom - 14.0), Vector2(x + 5, bottom - 14.0), Vector2(x, bottom)]), Color(1, 1, 1, a))
	for j in 3:
		var y := lerpf(top + 6.0, bottom - 24.0, j / 2.0)
		draw_line(Vector2(-w / 2.0 - 4.0, y), Vector2(w / 2.0 + 4.0, y), _c(a * 0.7), 3.0)
	# 落ちきったところで、足もとに砂ぼこり
	if fall >= 1.0:
		var t := (progress - 0.22) / 0.78
		for i in 6 + 2 * tier:
			var x := (_r[i] - 0.5) * w * (1.2 + t)
			draw_circle(Vector2(x, ground - 12.0 * _r[i + 20] * t), (3.0 + 7.0 * _r[i + 40]) * (0.5 + t), Color(0.8, 0.76, 0.7, 0.4 * (1.0 - t)))


func _m_banner() -> void:
	var k := _k()
	var a := clampf((1.0 - progress) * 1.5, 0.0, 1.0)
	var open := minf(progress / 0.35, 1.0)
	var length := 118.0 * k * open
	var h := 40.0 * k
	var left := -52.0 * k
	var top := PackedVector2Array()
	var low := PackedVector2Array()
	for i in 17:
		var u := i / 16.0
		var sway := sin(u * 7.0 - progress * 14.0) * 9.0 * u * k
		top.append(Vector2(left + length * u, -h * 0.75 + sway))
		# 先が二つに割れた旗
		low.append(Vector2(left + length * u, h * 0.45 + sway))
	var tip := (top[16] + low[16]) / 2.0 - Vector2(22.0 * k * open, 0)
	var poly := top.duplicate()
	poly.append(tip)
	low.reverse()
	poly.append_array(low)
	if open > 0.1:
		draw_colored_polygon(poly, _c(a * 0.62))
		draw_polyline(top, Color(1, 1, 1, a), 2.0)
		low.reverse()
		draw_polyline(low, Color(1, 1, 1, a * 0.7), 1.5)
	# 旗ざお（槍）
	draw_line(Vector2(left, -h * 1.15), Vector2(left, h * 1.2), Color(1, 1, 1, a), 3.0)


func _m_shadow() -> void:
	var k := _k()
	var a := clampf((1.0 - progress) * 1.5, 0.0, 1.0)
	var grow := minf(progress / 0.25, 1.0)
	var g := Vector2(0, ground)
	var pool := PackedVector2Array()
	for i in 28:
		var t := TAU * i / 28.0
		pool.append(g + Vector2(cos(t) * 62.0 * k * grow, sin(t) * 15.0 * k * grow))
	draw_colored_polygon(pool, Color(0.05, 0.02, 0.1, a * 0.85))
	draw_polyline(pool, _c(a * 0.8), 1.5)
	# 影から突き出す細い刃
	var n := 3 + 2 * tier
	for i in n:
		var x := lerpf(-44.0, 44.0, (i + 0.5) / n) * k
		var up := (34.0 + 40.0 * _r[i]) * k * sin(PI * minf(progress / 0.75, 1.0))
		var lean := x * 0.25
		var root := g + Vector2(x, 0)
		if up > 2.0:
			draw_colored_polygon(PackedVector2Array([root + Vector2(-5, 0), root + Vector2(5, 0), root + Vector2(lean, -up)]), Color(0.1, 0.04, 0.2, a))
			draw_line(root + Vector2(5, 0), root + Vector2(lean, -up), _c(a), 1.8)


func _m_moon() -> void:
	var k := _k()
	var a := clampf((1.0 - progress) * 1.5, 0.0, 1.0)
	var grow := 0.7 + 0.3 * _e()
	draw_circle(Vector2.ZERO, 66.0 * k * grow, Color(0.03, 0.02, 0.08, a * 0.6))
	# 細い月: 外の弧と、ずらした内の弧のあいだ
	var r := 46.0 * k * grow
	var pts := PackedVector2Array()
	for i in 21:
		pts.append(Vector2.from_angle(lerpf(-PI * 0.62, PI * 0.62, i / 20.0)) * r)
	for i in 21:
		var t := lerpf(1.0, -1.0, i / 20.0)
		var end := Vector2.from_angle(PI * 0.62) * r
		pts.append(Vector2(end.x + (r * 0.72 - end.x) * (1.0 - t * t), end.y * t))
	draw_colored_polygon(pts, Color(1, 1, 1, a).lerp(_c(a), 0.35))
	for i in 3 + 2 * tier:
		var p := Vector2.from_angle(_r[i] * TAU) * (50.0 + 34.0 * _r[i + 20]) * k
		draw_circle(p, 1.2 + 1.6 * _r[i + 40], Color(1, 1, 1, a * 0.9))


func _m_dash() -> void:
	var k := _k()
	var a := _a()
	for i in 5 + 3 * tier:
		var y := (_r[i] - 0.5) * 70.0 * k
		var t := clampf(progress * 1.5 - _r[i + 10] * 0.4, 0.0, 1.0)
		var x := lerpf(-90.0, 90.0, t) * k
		var l := (30.0 + 40.0 * _r[i + 20]) * k * (1.0 - t)
		draw_line(Vector2(x, y), Vector2(x - l, y), _c((1.0 - t) * 0.9), 2.0 + _r[i + 30] * 2.0)
	# 抜けた後に残る横一文字
	if progress > 0.15:
		var w := 70.0 * k * minf((progress - 0.15) / 0.15, 1.0)
		draw_line(Vector2(-w, 0), Vector2(w, 0), Color(1, 1, 1, a), 2.0)


func _m_ricochet() -> void:
	var k := _k()
	var a := _a()
	var pts := PackedVector2Array()
	var p := Vector2(-80.0, -60.0) * k
	pts.append(p)
	for i in 3 + (1 if tier >= 2 else 0):
		p = Vector2((_r[i] - 0.5) * 140.0, (-50.0 + 30.0 * i) * (1 if i % 2 == 0 else -0.4)) * k
		pts.append(p)
	pts.append(Vector2.ZERO)
	var reveal := minf(progress / 0.4, 1.0) * (pts.size() - 1)
	var shown := PackedVector2Array([pts[0]])
	for i in range(1, pts.size()):
		if reveal >= i:
			shown.append(pts[i])
		else:
			shown.append(pts[i - 1].lerp(pts[i], reveal - (i - 1)))
			break
	draw_polyline(shown, _c(a * 0.7), 3.0)
	draw_polyline(shown, Color(1, 1, 1, a), 1.2)
	for i in range(1, mini(int(reveal) + 1, pts.size() - 1)):
		draw_circle(pts[i], 4.0 * k, Color(1, 1, 0.9, a))


func _m_vein() -> void:
	var k := _k()
	var a := _a()
	var grow := minf(progress / 0.3, 1.0)
	for i in 4 + 2 * tier:
		var ang := TAU * i / (4 + 2 * tier) + _r[i] * 0.4
		var pts := PackedVector2Array([Vector2.ZERO])
		var p := Vector2.ZERO
		var d := Vector2.from_angle(ang)
		for s in 5:
			d = d.rotated((_r[(i * 5 + s + 20) % 96] - 0.5) * 0.9)
			p += d * 14.0 * k * grow
			pts.append(p)
		draw_polyline(pts, _c(a * 0.6), 4.0)
		draw_polyline(pts, Color(1, 1, 0.85, a), 1.4)
		draw_circle(p, 2.5, Color(1, 1, 0.85, a))


func _m_sound() -> void:
	var k := _k()
	var a := _a()
	var d := -source
	var base := d.angle()
	for i in 3 + tier:
		var t := clampf(progress * 1.3 - i * 0.12, 0.0, 1.0)
		if t <= 0.0:
			continue
		var r := lerpf(10.0, 90.0, t) * k
		draw_arc(-d * 40.0 * k, r, base - 0.7, base + 0.7, 16, _c((1.0 - t) * 0.9), 2.5)


func _m_web() -> void:
	var k := _k()
	var a := _a()
	var grow := minf(progress / 0.25, 1.0)
	var spokes := 8
	var col := Color(1, 1, 1, a * 0.85)
	for i in spokes:
		draw_line(Vector2.ZERO, Vector2.from_angle(TAU * i / spokes) * 46.0 * k * grow, col, 1.2)
	for ring in 3:
		var pts := PackedVector2Array()
		var r := (14.0 + 14.0 * ring) * k * grow
		for i in spokes + 1:
			pts.append(Vector2.from_angle(TAU * i / spokes) * r * (0.9 + 0.1 * _r[i + ring * 9]))
		draw_polyline(pts, col, 1.0)


func _m_poison() -> void:
	var k := _k()
	var a := _a()
	var purple := Color(0.72, 0.38, 0.95)
	for i in 6 + 2 * tier:
		var t := clampf(progress * 1.2 - _r[i] * 0.3, 0.0, 1.0)
		var p := Vector2((_r[i + 10] - 0.5) * 60.0 * k + sin(t * 8.0 + i) * 5.0, 20.0 - t * 70.0 * k)
		var rad := (3.0 + 4.0 * _r[i + 20]) * k
		draw_arc(p, rad, 0.0, TAU, 14, _c((1.0 - t) * a, purple), 2.0)
		draw_circle(p + Vector2(-rad * 0.3, -rad * 0.3), rad * 0.25, Color(1, 1, 1, (1.0 - t) * a))
