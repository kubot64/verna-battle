extends Control
## 火の嵐: 炎の竜巻が左から右へ通り抜ける。position が竜巻の足もと（battle_scene.gd が動かす）。
## progress を 0 → 1 に動かすと、立ち上がり、回りながら太くなり、最後にほどけて消える。
## 火の色の胴に、風の白緑の筋が巻き付く。

## 大きさ（0〜1）。合わさった術が強いほど大きい
var strength := 0.5
var progress := 0.0:
	set(v):
		progress = v
		queue_redraw()

const LAYERS := 22
## 外から内へ: 胴の太さに対する割合と色
const BODY := [
	[1.0, Color(0.78, 0.16, 0.05, 0.9)],
	[0.84, Color(1.0, 0.42, 0.1, 0.95)],
	[0.56, Color(1.0, 0.7, 0.2, 1.0)],
	[0.26, Color(1.0, 0.94, 0.68, 1.0)],
]
const WIND := Color(0.86, 1.0, 0.92)
## 回る速さ（通り抜ける間に回る数）
const TURNS := 3.2

var _rand: Array[float] = []


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for i in 40:
		_rand.append(randf())


## 立ち上がって、ほどけるまでの大きさ
func _grow() -> float:
	return smoothstep(0.0, 0.22, progress) * (1.0 - smoothstep(0.86, 1.0, progress))


func _radius(u: float, spin: float) -> float:
	var wide := lerpf(15.0, 66.0 + 34.0 * strength, pow(u, 1.25))
	return wide * (1.0 + 0.07 * sin(u * 16.0 - spin * 1.5))


## 胴の芯。上へいくほど左右にうねり、進む向きと逆へ少し流れる
func _spine(u: float, spin: float, height: float) -> Vector2:
	return Vector2(sin(u * 4.2 - spin * 0.55) * 13.0 * u - 26.0 * u * u, -height * u)


func _draw() -> void:
	var g := _grow()
	if g <= 0.02:
		return
	var spin := progress * TAU * TURNS
	var height := (200.0 + 50.0 * strength) * (0.35 + 0.65 * g)
	# 足もとの炎の輪
	_ellipse(Vector2.ZERO, (46.0 + 22.0 * strength) * g, 9.0 * g, Color(1.0, 0.45, 0.12, 0.75))
	for layer in BODY:
		var left := PackedVector2Array()
		var right := PackedVector2Array()
		for i in LAYERS + 1:
			var u := float(i) / LAYERS
			var c := _spine(u, spin, height)
			var r: float = _radius(u, spin) * g * layer[0]
			left.append(c - Vector2(r, 0))
			right.append(c + Vector2(r, 0))
		right.reverse()
		left.append_array(right)
		draw_colored_polygon(left, layer[1])
	# 巻き付く筋（手前に回ってきたところだけ描く）
	for b in 7:
		var windy := b % 2 == 0
		var line := PackedVector2Array()
		for i in 31:
			var u := float(i) / 30.0
			var a := spin * 1.6 + TAU * b / 7.0 - u * 5.0
			if sin(a) > 0.05:
				var r := _radius(u, spin) * g * 1.02
				line.append(_spine(u, spin, height) + Vector2(cos(a) * r, sin(a) * r * 0.16))
			else:
				_band(line, windy, g)
				line = PackedVector2Array()
		_band(line, windy, g)
	# 舞い上がる火の粉（少なく、大きめに）
	for i in 12:
		var t := fposmod(_rand[i] + progress * 1.7, 1.0)
		var a := _rand[i + 12] * TAU + spin * 1.2
		var r := _radius(t, spin) * g * (1.15 + 0.35 * _rand[i + 24])
		var at := _spine(t, spin, height) + Vector2(cos(a) * r, sin(a) * r * 0.16)
		var s := (3.0 + 3.0 * _rand[i + 24]) * g * (1.0 - t * 0.5)
		draw_colored_polygon(PackedVector2Array([at + Vector2(0, -s * 1.7), at + Vector2(s, 0), at + Vector2(0, s), at + Vector2(-s, 0)]), Color(1.0, 0.75, 0.3))


func _band(line: PackedVector2Array, windy: bool, g: float) -> void:
	if line.size() < 2:
		return
	if windy:
		draw_polyline(line, Color(WIND.r, WIND.g, WIND.b, 0.95), 4.5 * g, true)
	else:
		draw_polyline(line, Color(0.62, 0.1, 0.03, 0.7), 6.0 * g, true)


func _ellipse(at: Vector2, rx: float, ry: float, color: Color) -> void:
	var pts := PackedVector2Array()
	for i in 28:
		var a := TAU * i / 28.0
		pts.append(at + Vector2(cos(a) * rx, sin(a) * ry))
	draw_colored_polygon(pts, color)
