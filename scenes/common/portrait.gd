extends Control
## 仲間の顔（戦闘と同じ「色の丸に目」の描き方に、ひとりずつ目印を足す）。
## リオ: 赤いバンダナ、ガルド: 鉱夫のヘルメットとランプ、ノア: 額のゴーグル、
## リッツ: 青い房の付いた鉄兜、シズ: 頭巾と口もとの覆い。

## party.json の id（courier / brawler / gunner）
var member_id := "":
	set(v):
		member_id = v
		queue_redraw()


func _init() -> void:
	custom_minimum_size = Vector2(48, 48)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## 仲間でない人（場面に出る人）。色だけ決めて同じ描き方にする
const OTHERS := {"foreman": Color(0.62, 0.5, 0.4)}


func _member():
	for m in GameData.data.party:
		if m.id == member_id:
			return m
	if OTHERS.has(member_id):
		return {"color": OTHERS[member_id]}
	return null


func _draw() -> void:
	var m = _member()
	if m == null:
		return
	var c := size / 2.0
	var r := minf(size.x, size.y) / 2.0
	# 額縁（古地図の札と同じ色）
	draw_circle(c, r, Color(0.27, 0.18, 0.1))
	draw_circle(c, r - 2.0, Color(0.93, 0.86, 0.68))
	var head := c + Vector2(0, r * 0.12)
	var hr := r * 0.62
	var col: Color = m["color"] if m is Dictionary else m.color
	draw_circle(head, hr, col)
	draw_circle(head + Vector2(-hr * 0.3, -hr * 0.35), hr * 0.35, Color(1, 1, 1, 0.18))
	var eye := hr * 0.14
	draw_circle(head + Vector2(-hr * 0.32, -hr * 0.05), eye, Color(0, 0, 0, 0.8))
	draw_circle(head + Vector2(hr * 0.32, -hr * 0.05), eye, Color(0, 0, 0, 0.8))
	draw_arc(head + Vector2(0, hr * 0.22), hr * 0.25, 0.3, PI - 0.3, 10, Color(0, 0, 0, 0.6), 1.5, true)
	match member_id:
		"courier":
			# 赤いバンダナと、結び目のはし
			draw_colored_polygon(PackedVector2Array([
				head + Vector2(-hr * 0.95, -hr * 0.35), head + Vector2(-hr * 0.6, -hr * 0.85), head + Vector2(0, -hr * 1.02),
				head + Vector2(hr * 0.6, -hr * 0.85), head + Vector2(hr * 0.95, -hr * 0.35), head + Vector2(0, -hr * 0.5)]), Color(0.82, 0.22, 0.2))
			draw_colored_polygon(PackedVector2Array([head + Vector2(hr * 0.9, -hr * 0.4), head + Vector2(hr * 1.35, -hr * 0.2), head + Vector2(hr * 1.1, -hr * 0.05)]), Color(0.7, 0.16, 0.15))
		"brawler":
			# 鉱夫のヘルメットとランプ
			draw_colored_polygon(PackedVector2Array([
				head + Vector2(-hr * 1.05, -hr * 0.3), head + Vector2(-hr * 0.8, -hr * 0.85), head + Vector2(0, -hr * 1.12),
				head + Vector2(hr * 0.8, -hr * 0.85), head + Vector2(hr * 1.05, -hr * 0.3)]), Color(0.92, 0.75, 0.2))
			draw_rect(Rect2(head + Vector2(-hr * 1.1, -hr * 0.38), Vector2(hr * 2.2, hr * 0.14)), Color(0.75, 0.58, 0.12))
			draw_circle(head + Vector2(0, -hr * 0.72), hr * 0.2, Color(1.0, 0.97, 0.75))
			draw_arc(head + Vector2(0, -hr * 0.72), hr * 0.2, 0, TAU, 12, Color(0.4, 0.3, 0.1), 1.0, true)
		"earth_sage":
			# 石読みの老術士: 茶色の頭巾と白いひげ
			draw_colored_polygon(PackedVector2Array([
				head + Vector2(-hr * 1.05, -hr * 0.1), head + Vector2(-hr * 0.9, -hr * 0.8), head + Vector2(0, -hr * 1.15),
				head + Vector2(hr * 0.9, -hr * 0.8), head + Vector2(hr * 1.05, -hr * 0.1), head + Vector2(hr * 0.7, -hr * 0.45),
				head + Vector2(-hr * 0.7, -hr * 0.45)]), Color(0.45, 0.32, 0.2))
			draw_colored_polygon(PackedVector2Array([
				head + Vector2(-hr * 0.6, hr * 0.2), head + Vector2(hr * 0.6, hr * 0.2), head + Vector2(hr * 0.3, hr * 0.95),
				head + Vector2(0, hr * 1.15), head + Vector2(-hr * 0.3, hr * 0.95)]), Color(0.94, 0.94, 0.92))
		"water_maiden":
			# ネリス島の巫女: 長い黒髪と水色の髪飾り
			draw_colored_polygon(PackedVector2Array([
				head + Vector2(-hr * 1.05, hr * 0.9), head + Vector2(-hr * 1.05, -hr * 0.4), head + Vector2(-hr * 0.6, -hr * 0.95),
				head + Vector2(0, -hr * 1.05), head + Vector2(hr * 0.6, -hr * 0.95), head + Vector2(hr * 1.05, -hr * 0.4),
				head + Vector2(hr * 1.05, hr * 0.9), head + Vector2(hr * 0.8, hr * 0.9), head + Vector2(hr * 0.7, -hr * 0.45),
				head + Vector2(-hr * 0.7, -hr * 0.45), head + Vector2(-hr * 0.8, hr * 0.9)]), Color(0.12, 0.12, 0.18))
			draw_circle(head + Vector2(hr * 0.55, -hr * 0.62), hr * 0.17, Color(0.7, 0.95, 1.0))
			draw_circle(head + Vector2(hr * 0.75, -hr * 0.45), hr * 0.11, Color(0.7, 0.95, 1.0))
		"fire_dancer":
			# 流れの踊り子: 赤い髪と花の髪飾り
			draw_colored_polygon(PackedVector2Array([
				head + Vector2(-hr * 1.0, -hr * 0.1), head + Vector2(-hr * 0.7, -hr * 0.9), head + Vector2(0, -hr * 1.08),
				head + Vector2(hr * 0.7, -hr * 0.9), head + Vector2(hr * 1.0, -hr * 0.1), head + Vector2(hr * 0.6, -hr * 0.5),
				head + Vector2(-hr * 0.6, -hr * 0.5)]), Color(0.55, 0.12, 0.1))
			for k in 5:
				var a := TAU * k / 5.0
				draw_circle(head + Vector2(-hr * 0.6, -hr * 0.62) + Vector2(cos(a), sin(a)) * hr * 0.13, hr * 0.1, Color(1.0, 0.8, 0.3))
			draw_circle(head + Vector2(-hr * 0.6, -hr * 0.62), hr * 0.07, Color(1.0, 0.45, 0.2))
		"wind_scholar":
			# 遺跡を調べる学者: 緑の帽子と丸い眼鏡
			draw_colored_polygon(PackedVector2Array([
				head + Vector2(-hr * 0.95, -hr * 0.45), head + Vector2(-hr * 0.6, -hr * 1.0), head + Vector2(hr * 0.6, -hr * 1.0),
				head + Vector2(hr * 0.95, -hr * 0.45)]), Color(0.25, 0.45, 0.3))
			draw_rect(Rect2(head + Vector2(-hr * 1.15, -hr * 0.5), Vector2(hr * 2.3, hr * 0.12)), Color(0.2, 0.35, 0.24))
			for sx in [-1.0, 1.0]:
				draw_arc(head + Vector2(sx * hr * 0.32, -hr * 0.05), hr * 0.22, 0, TAU, 16, Color(0.2, 0.15, 0.1), 1.6, true)
			draw_line(head + Vector2(-hr * 0.1, -hr * 0.05), head + Vector2(hr * 0.1, -hr * 0.05), Color(0.2, 0.15, 0.1), 1.4)
		"lancer":
			# 城門を守る騎士: 鉄の兜と、なびく青い房
			draw_colored_polygon(PackedVector2Array([
				head + Vector2(-hr * 0.12, -hr * 1.0), head + Vector2(hr * 0.35, -hr * 1.42), head + Vector2(hr * 1.0, -hr * 1.22),
				head + Vector2(hr * 1.32, -hr * 0.62), head + Vector2(hr * 0.86, -hr * 0.86), head + Vector2(hr * 0.3, -hr * 0.9)]), Color(0.2, 0.36, 0.78))
			draw_colored_polygon(PackedVector2Array([
				head + Vector2(-hr * 1.06, hr * 0.42), head + Vector2(-hr * 1.04, -hr * 0.4), head + Vector2(-hr * 0.66, -hr * 0.92),
				head + Vector2(0, -hr * 1.1), head + Vector2(hr * 0.66, -hr * 0.92), head + Vector2(hr * 1.04, -hr * 0.4),
				head + Vector2(hr * 1.06, hr * 0.42), head + Vector2(hr * 0.74, hr * 0.3), head + Vector2(hr * 0.72, -hr * 0.34),
				head + Vector2(-hr * 0.72, -hr * 0.34), head + Vector2(-hr * 0.74, hr * 0.3)]), Color(0.5, 0.54, 0.62))
			draw_rect(Rect2(head + Vector2(-hr * 1.02, -hr * 0.46), Vector2(hr * 2.04, hr * 0.15)), Color(0.85, 0.7, 0.32))
			draw_line(head + Vector2(0, -hr * 1.08), head + Vector2(0, -hr * 0.46), Color(0.72, 0.76, 0.84), hr * 0.1)
		"shadow":
			# 夜回りの影使い: 濃い紫の頭巾と、口もとの覆い
			draw_colored_polygon(PackedVector2Array([
				head + Vector2(-hr * 1.1, hr * 0.7), head + Vector2(-hr * 1.08, -hr * 0.35), head + Vector2(-hr * 0.62, -hr * 0.98),
				head + Vector2(hr * 0.1, -hr * 1.28), head + Vector2(hr * 0.66, -hr * 0.94), head + Vector2(hr * 1.08, -hr * 0.35),
				head + Vector2(hr * 1.1, hr * 0.7), head + Vector2(hr * 0.74, hr * 0.5), head + Vector2(hr * 0.7, -hr * 0.3),
				head + Vector2(0, -hr * 0.62), head + Vector2(-hr * 0.7, -hr * 0.3), head + Vector2(-hr * 0.74, hr * 0.5)]), Color(0.2, 0.15, 0.32))
			draw_colored_polygon(PackedVector2Array([
				head + Vector2(-hr * 0.9, hr * 0.12), head + Vector2(0, hr * 0.24), head + Vector2(hr * 0.9, hr * 0.12),
				head + Vector2(hr * 0.72, hr * 0.72), head + Vector2(0, hr * 1.04), head + Vector2(-hr * 0.72, hr * 0.72)]), Color(0.28, 0.21, 0.44))
		"foreman":
			# ドルムの親方: 古いヘルメットと白いひげ
			draw_colored_polygon(PackedVector2Array([
				head + Vector2(-hr * 1.0, -hr * 0.35), head + Vector2(-hr * 0.75, -hr * 0.85), head + Vector2(0, -hr * 1.08),
				head + Vector2(hr * 0.75, -hr * 0.85), head + Vector2(hr * 1.0, -hr * 0.35)]), Color(0.55, 0.5, 0.42))
			draw_rect(Rect2(head + Vector2(-hr * 1.05, -hr * 0.42), Vector2(hr * 2.1, hr * 0.12)), Color(0.4, 0.36, 0.3))
			draw_colored_polygon(PackedVector2Array([
				head + Vector2(-hr * 0.7, hr * 0.15), head + Vector2(hr * 0.7, hr * 0.15), head + Vector2(hr * 0.45, hr * 0.85),
				head + Vector2(0, hr * 1.05), head + Vector2(-hr * 0.45, hr * 0.85)]), Color(0.92, 0.92, 0.9))
		"gunner":
			# 額のゴーグル
			draw_line(head + Vector2(-hr * 0.98, -hr * 0.55), head + Vector2(hr * 0.98, -hr * 0.55), Color(0.3, 0.22, 0.16), hr * 0.18)
			for sx in [-1.0, 1.0]:
				var g := head + Vector2(sx * hr * 0.36, -hr * 0.55)
				draw_circle(g, hr * 0.27, Color(0.45, 0.45, 0.48))
				draw_circle(g, hr * 0.19, Color(0.55, 0.85, 0.95))
				draw_circle(g + Vector2(-hr * 0.06, -hr * 0.06), hr * 0.06, Color(1, 1, 1, 0.8))
