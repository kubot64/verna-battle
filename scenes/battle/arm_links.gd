extends Control
## ボスの体と腕をつなぐ鉄の関節を描く（暴走組み立て機）。
## 腕が残っているあいだは体とつながって見え、壊れると根元だけが残る。

const IRON := Color(0.30, 0.26, 0.25)
const EDGE := Color(0.52, 0.40, 0.30)

var _boss
var _arms: Array = []


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func setup(boss_view, arm_views: Array) -> void:
	_boss = boss_view
	_arms = arm_views


func _process(_delta: float) -> void:
	# 体と腕は動きながら戦うので、毎フレーム引き直す
	queue_redraw()


func _draw() -> void:
	if _boss == null:
		return
	var from: Vector2 = _boss.drawn_center() - global_position
	for arm in _arms:
		var to: Vector2 = arm.drawn_center() - global_position
		var alive: bool = arm.hp > 0
		# ひじは体と腕のあいだの上
		var elbow := Vector2(lerpf(from.x, to.x, 0.55), minf(from.y, to.y) - 16.0 - absf(to.x - from.x) * 0.12)
		if not alive:
			elbow = from.lerp(elbow, 0.75) + Vector2(0, 14.0)
		_bone(from, elbow, 11.0)
		if alive:
			_bone(elbow, to, 9.0)
		draw_circle(elbow, 7.0, EDGE)
		draw_circle(elbow, 3.0, IRON)


func _bone(a: Vector2, b: Vector2, width: float) -> void:
	draw_line(a, b, EDGE, width + 2.0, true)
	draw_line(a, b, IRON, width - 2.0, true)
