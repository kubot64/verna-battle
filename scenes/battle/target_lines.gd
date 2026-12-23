extends Control
## 誰が誰を狙っているかを、味方から敵への線で描く（行動を選んでいる間だけ出す）。
## 線の色は味方の色。いま選んでいる味方の線は太く濃くする。

## [{"from": UnitView, "to": UnitView, "color": Color, "active": bool}]
var pairs: Array = []


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func set_pairs(value: Array) -> void:
	pairs = value
	queue_redraw()


func _process(_delta: float) -> void:
	# 画面の並びが決まる前に呼ばれても位置がずれないよう、表示中は毎フレーム描き直す
	if visible and not pairs.is_empty():
		queue_redraw()


func _draw() -> void:
	for p in pairs:
		# 敵の名前とHPのすぐ下、その敵の真下を指す（斜めの線を手前で切ると隣の敵を指して見えるため）
		var rect: Rect2 = p["to"].get_global_rect()
		var b: Vector2 = Vector2(rect.get_center().x, rect.end.y + 4.0) - global_position
		var a: Vector2 = p["from"].body_global_position() - global_position
		var dir := (b - a).normalized()
		# 味方の体の縁から引く
		a += dir * 30.0
		var c: Color = p["color"]
		var active: bool = p["active"]
		c.a = 0.95 if active else 0.45
		draw_line(a, b, c, 4.0 if active else 2.0, true)
		# 狙っている側の先に矢じり
		var side := Vector2(-dir.y, dir.x)
		var tip := 10.0 if active else 7.0
		draw_colored_polygon(PackedVector2Array([
			b + dir * tip,
			b - dir * tip * 0.4 + side * tip * 0.7,
			b - dir * tip * 0.4 - side * tip * 0.7,
		]), c)
