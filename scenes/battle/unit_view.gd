extends Control
## 戦闘画面の1体。形と色で敵味方を描き、名前とHPバーを添える。
## 画像は使わず、図形だけで描く。動き（揺れ・点滅・光）は値を Tween で動かして描き直す。

## 押されたとき（敵を押して狙いを変えるのに使う）
signal tapped(view)

const VIEW_SIZE := Vector2(96, 118)
const BODY_RADIUS := 22.0
const BODY_CENTER_Y := 34.0

## 計算側の Battler（名前、味方か敵か、形と色を読む）
var unit
var hp: int = 0
var max_hp: int = 1
var ki: int = 0
var max_ki: int = 0

## コマンド入力中の味方に付ける白い輪
var active := false:
	set(v):
		active = v
		queue_redraw()
## 狙われている相手に付ける赤い輪
var targeted := false:
	set(v):
		targeted = v
		queue_redraw()

## 以下は Tween で 1 → 0 などに動かす値
var shake := 0.0:
	set(v):
		shake = v
		queue_redraw()
var flash := 0.0:
	set(v):
		flash = v
		queue_redraw()
var lunge := 0.0:
	set(v):
		lunge = v
		queue_redraw()
## 攻撃を受けて後ろへのけぞる量（相手から離れる向きへ動く）
var knock := 0.0:
	set(v):
		knock = v
		queue_redraw()
## 仲間をかばうとき、その仲間の前へずれる量
var slide := Vector2.ZERO:
	set(v):
		slide = v
		queue_redraw()
var glow := 0.0:
	set(v):
		glow = v
		queue_redraw()
var glow_color := Color(1.0, 0.84, 0.3)
## 揺れの大きさ（強い攻撃ほど大きく揺らす）
var shake_scale := 1.0


## 頭の上に出す状態と補助（毒・凍え・追風・鷹目）。味方だけ
var status_text := "":
	set(v):
		status_text = v
		queue_redraw()

## 4体以上並ぶときは幅を詰める（スマホの幅に収めるため）
const COMPACT_WIDTH := 80.0
var compact := false


func setup(battler, is_compact: bool = false) -> void:
	unit = battler
	compact = is_compact
	hp = battler.hp
	max_hp = maxi(battler.max_hp, 1)
	ki = battler.ki
	max_ki = battler.max_ki
	custom_minimum_size = Vector2(COMPACT_WIDTH, VIEW_SIZE.y) if compact else VIEW_SIZE
	if battler.size > 1.0:
		custom_minimum_size.x *= battler.size
		custom_minimum_size.y += _extra_y()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	queue_redraw()


## 押せるようにする（敵だけ）
func set_tappable(on: bool) -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP if on else Control.MOUSE_FILTER_IGNORE


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		tapped.emit(self)
		accept_event()


func set_hp(value: int) -> void:
	hp = value
	queue_redraw()


func set_ki(value: int) -> void:
	ki = value
	queue_redraw()


## 体の中心（画面の座標）。ダメージの数字や連携の線の起点に使う
func body_global_position() -> Vector2:
	return global_position + body_center()


## 体の中心（この図形の中の座標）
func body_center() -> Vector2:
	return Vector2(size.x / 2.0, BODY_CENTER_Y) + slide


## いま描いている体の中心（踏み込みや揺れも含む。画面の座標）。ボスの腕の関節をつなぐのに使う
func drawn_center() -> Vector2:
	return body_global_position() + Vector2(sin(shake * 30.0) * 7.0 * shake * shake_scale, (lunge - knock) * (-1.0 if unit.side == 0 else 1.0))


## 体の中心から足もと（地面）までの距離。効果のひびや炎をここから出す
func ground_offset() -> float:
	return BODY_RADIUS * (unit.size if unit != null else 1.0) + 8.0


func _draw() -> void:
	if unit == null:
		return
	var alive := hp > 0
	var is_party: bool = unit.side == 0
	var center := Vector2(size.x / 2.0, BODY_CENTER_Y) + slide
	# 攻撃するときは相手のほうへ踏み込む（味方は上へ、敵は下へ）
	center.y += lunge * (-1.0 if is_party else 1.0)
	center.y += knock * (1.0 if is_party else -1.0)
	# 攻撃を受けると左右に揺れる
	center.x += sin(shake * 30.0) * 7.0 * shake * shake_scale

	# 閃き・共鳴のときの光
	if glow > 0.0:
		var c := glow_color
		draw_circle(center, BODY_RADIUS + 8.0 + 16.0 * glow, Color(c.r, c.g, c.b, 0.35 * glow))

	var body: Color = unit.color if alive else Color(0.35, 0.35, 0.38)
	body = body.lerp(Color.WHITE, clampf(flash, 0.0, 1.0))
	if not alive:
		body.a = 0.55
	_draw_body(center, body)

	# 目を付けて、ただの図形よりキャラクターらしくする（ボスの腕には付けない）
	if unit.gimmick.has("arm_skill"):
		if not alive:
			_draw_cross(center)
	elif alive:
		var eye_y := -3.0 if unit.shape != "triangle" else -7.0
		draw_circle(center + Vector2(-7, eye_y), 3.0, Color(0, 0, 0, 0.75))
		draw_circle(center + Vector2(7, eye_y), 3.0, Color(0, 0, 0, 0.75))
	else:
		_draw_cross(center + Vector2(-7, -3))
		_draw_cross(center + Vector2(7, -3))

	if active:
		draw_arc(center, BODY_RADIUS * unit.size + 7.0, 0.0, TAU, 48, Color(1, 1, 1, 0.95), 2.5)
	if targeted:
		draw_arc(center, BODY_RADIUS * unit.size + 7.0, 0.0, TAU, 48, Color(1.0, 0.35, 0.35, 0.95), 2.5)

	var font := get_theme_default_font()
	if status_text != "" and alive:
		draw_string_outline(font, Vector2(0, 8), status_text, HORIZONTAL_ALIGNMENT_CENTER, size.x, 11, 4, Color(0, 0, 0, 0.9))
		draw_string(font, Vector2(0, 8), status_text, HORIZONTAL_ALIGNMENT_CENTER, size.x, 11, Color(0.85, 0.7, 1.0))
	var text_color := Color(1, 1, 1, 1.0 if alive else 0.5)
	draw_string(font, Vector2(0, 79 + _extra_y()), unit.name, HORIZONTAL_ALIGNMENT_CENTER, size.x, 12 if compact else 13, text_color)

	var bar_margin := 8.0 if compact else 12.0
	var bar := Rect2(bar_margin, 85 + _extra_y(), size.x - bar_margin * 2.0, 6)
	draw_rect(bar, Color(0, 0, 0, 0.55))
	var ratio := clampf(float(hp) / max_hp, 0.0, 1.0)
	var bar_color := Color(0.35, 0.85, 0.45)
	if ratio < 0.25:
		bar_color = Color(0.95, 0.35, 0.3)
	elif ratio < 0.5:
		bar_color = Color(0.95, 0.8, 0.3)
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * ratio, bar.size.y)), bar_color)
	draw_string(font, Vector2(0, 103 + _extra_y()), "%d / %d" % [hp, max_hp], HORIZONTAL_ALIGNMENT_CENTER, size.x, 11, Color(1, 1, 1, 0.75))

	# 気力を小さな粒で見せる（光っている粒が残りの気力）
	if max_ki > 0:
		var gap := 10.0
		var left := size.x / 2.0 - gap * (max_ki - 1) / 2.0
		for i in max_ki:
			var p := Vector2(left + gap * i, 112 + _extra_y())
			if i < ki and alive:
				draw_circle(p, 3.2, Color(0.55, 0.85, 1.0))
			else:
				draw_arc(p, 2.8, 0.0, TAU, 16, Color(1, 1, 1, 0.35), 1.1)


## 大きい敵（ボス）は体がはみ出さないよう、名前やHPを下へずらす
func _extra_y() -> float:
	return maxf(0.0, (unit.size - 1.0) * BODY_RADIUS * 1.2) if unit != null else 0.0


func _draw_body(center: Vector2, body: Color) -> void:
	var r: float = BODY_RADIUS * unit.size
	match unit.shape:
		"triangle":
			# 下向きの三角（敵の鋭さ）
			draw_colored_polygon(PackedVector2Array([
				center + Vector2(-r * 1.1, -r * 0.8),
				center + Vector2(r * 1.1, -r * 0.8),
				center + Vector2(0, r * 1.0),
			]), body)
		"diamond":
			draw_colored_polygon(PackedVector2Array([
				center + Vector2(0, -r * 1.05),
				center + Vector2(r, 0),
				center + Vector2(0, r * 1.05),
				center + Vector2(-r, 0),
			]), body)
		"hexagon":
			# 六角形（硬い人形やカニ）
			var hex := PackedVector2Array()
			for i in 6:
				var a := PI / 6.0 + TAU * i / 6.0
				hex.append(center + Vector2(cos(a), sin(a)) * r)
			draw_colored_polygon(hex, body)
		"star":
			# 五つの角の星（ボス）
			var pts := PackedVector2Array()
			for i in 10:
				var rr: float = r * (1.15 if i % 2 == 0 else 0.5)
				var a := -PI / 2.0 + PI * i / 5.0
				pts.append(center + Vector2(cos(a), sin(a)) * rr)
			draw_colored_polygon(pts, body)
		"rivet_arm":
			# 鋲打ち腕: 三つの銃口が下を向く
			draw_rect(Rect2(center + Vector2(-r, -r * 0.8), Vector2(r * 2.0, r * 0.95)), body)
			for i in 3:
				draw_rect(Rect2(center + Vector2(-r * 0.92 + r * 0.67 * i, r * 0.15), Vector2(r * 0.5, r * 0.85)), body.darkened(0.25))
				draw_circle(center + Vector2(-r * 0.67 + r * 0.67 * i, -r * 0.33), r * 0.15, body.darkened(0.5))
		"weld_arm":
			# 溶接腕: 細くなった先に青い火
			draw_colored_polygon(PackedVector2Array([
				center + Vector2(-r * 0.85, -r * 0.9), center + Vector2(r * 0.85, -r * 0.9),
				center + Vector2(r * 0.28, r * 0.45), center + Vector2(-r * 0.28, r * 0.45),
			]), body)
			draw_rect(Rect2(center + Vector2(-r * 0.7, -r * 0.55), Vector2(r * 1.4, r * 0.22)), body.darkened(0.45))
			if hp > 0:
				draw_colored_polygon(PackedVector2Array([
					center + Vector2(-r * 0.24, r * 0.45), center + Vector2(r * 0.24, r * 0.45), center + Vector2(0, r * 1.25),
				]), Color(0.65, 0.92, 1.0))
		"sledge_arm":
			# 鉄槌腕: 柄の先に大きな槌
			draw_rect(Rect2(center + Vector2(-r * 0.2, -r), Vector2(r * 0.4, r)), body.darkened(0.35))
			draw_rect(Rect2(center + Vector2(-r * 1.05, -r * 0.2), Vector2(r * 2.1, r * 1.1)), body)
			draw_rect(Rect2(center + Vector2(-r * 1.05, r * 0.68), Vector2(r * 2.1, r * 0.22)), body.lightened(0.25))
		"assembler":
			# 暴走組み立て機: 角ばった炉の胴に、赤く燃える口
			draw_colored_polygon(PackedVector2Array([
				center + Vector2(-r * 0.62, -r), center + Vector2(r * 0.62, -r), center + Vector2(r * 1.05, -r * 0.45),
				center + Vector2(r * 1.05, r * 0.6), center + Vector2(r * 0.7, r), center + Vector2(-r * 0.7, r),
				center + Vector2(-r * 1.05, r * 0.6), center + Vector2(-r * 1.05, -r * 0.45),
			]), body)
			for x in [-0.82, 0.82]:
				draw_circle(center + Vector2(r * x, -r * 0.05), r * 0.13, body.darkened(0.5))
			draw_rect(Rect2(center + Vector2(-r * 0.55, r * 0.22), Vector2(r * 1.1, r * 0.5)), body.darkened(0.7))
			if hp > 0:
				draw_rect(Rect2(center + Vector2(-r * 0.47, r * 0.3), Vector2(r * 0.94, r * 0.34)), Color(1.0, 0.62, 0.2))
				for i in 3:
					draw_rect(Rect2(center + Vector2(-r * 0.27 + r * 0.24 * i, r * 0.22), Vector2(r * 0.07, r * 0.5)), body.darkened(0.7))
		"square":
			draw_rect(Rect2(center - Vector2(r, r) * 0.85, Vector2(r, r) * 1.7), body)
		_:
			draw_circle(center, r, body)


func _draw_cross(at: Vector2) -> void:
	var c := Color(0, 0, 0, 0.6)
	draw_line(at + Vector2(-3, -3), at + Vector2(3, 3), c, 2.0)
	draw_line(at + Vector2(-3, 3), at + Vector2(3, -3), c, 2.0)
