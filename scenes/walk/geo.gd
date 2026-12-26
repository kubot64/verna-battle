extends RefCounted
## 立体を1つのメッシュにまとめる道具。箱・円柱・球・輪などを、色を付けて足していく。
## 面ごとに平らな陰（ローポリゴン）。画像の素材は使わない。

var verts := PackedVector3Array()
var norms := PackedVector3Array()
## rgb は地の色、a は自分で光る強さ（1で最大）
var cols := PackedColorArray()


## a, b, c は外から見て反時計回り
func tri(a: Vector3, b: Vector3, c: Vector3, col: Color) -> void:
	var n := (b - a).cross(c - a).normalized()
	verts.append_array([a, c, b])
	norms.append_array([n, n, n])
	cols.append_array([col, col, col])


func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color) -> void:
	tri(a, b, c, col)
	tri(a, c, d, col)


static func c3(r: float, g: float, b: float, glow: float = 0.0) -> Color:
	return Color(r, g, b, glow)


static func dim(c: Color, k: float) -> Color:
	return Color(c.r * k, c.g * k, c.b * k, c.a)


static func at(x: float, y: float, z: float, ry: float = 0.0, rx: float = 0.0, rz: float = 0.0) -> Transform3D:
	return Transform3D(Basis.from_euler(Vector3(rx, ry, rz)), Vector3(x, y, z))


## 中心が xf の箱
func box(xf: Transform3D, size: Vector3, col: Color, bottom: bool = false) -> void:
	var h := size * 0.5
	var p: Array[Vector3] = []
	for i in 8:
		p.append(xf * Vector3(h.x if i & 1 else -h.x, h.y if i & 2 else -h.y, h.z if i & 4 else -h.z))
	quad(p[4], p[5], p[7], p[6], col)
	quad(p[5], p[1], p[3], p[7], col)
	quad(p[1], p[0], p[2], p[3], col)
	quad(p[0], p[4], p[6], p[2], col)
	quad(p[6], p[7], p[3], p[2], col)
	if bottom:
		quad(p[0], p[1], p[5], p[4], col)


## 回転体。profile は (半径, 高さ) を下から上へ
func lathe(xf: Transform3D, profile: Array, n: int, col: Color, col2 = null, squash: float = 1.0) -> void:
	for k in profile.size() - 1:
		var p0: Vector2 = profile[k]
		var p1: Vector2 = profile[k + 1]
		for i in n:
			var a0 := TAU * i / n
			var a1 := TAU * (i + 1) / n
			var v00 := xf * Vector3(sin(a0) * p0.x, p0.y, cos(a0) * p0.x * squash)
			var v01 := xf * Vector3(sin(a1) * p0.x, p0.y, cos(a1) * p0.x * squash)
			var v10 := xf * Vector3(sin(a0) * p1.x, p1.y, cos(a0) * p1.x * squash)
			var v11 := xf * Vector3(sin(a1) * p1.x, p1.y, cos(a1) * p1.x * squash)
			var c: Color = col if col2 == null or k % 2 == 0 else col2
			if p0.x > 0.0001:
				tri(v00, v01, v11, c)
			if p1.x > 0.0001:
				tri(v00, v11, v10, c)


func cyl(xf: Transform3D, r0: float, r1: float, h: float, n: int, col: Color) -> void:
	lathe(xf, [Vector2(0, 0), Vector2(r0, 0), Vector2(r1, h), Vector2(0, h)], n, col)


func ball(xf: Transform3D, r: Vector3, n: int, col: Color) -> void:
	var rows := maxi(n / 2, 3)
	var profile: Array = []
	for i in rows + 1:
		var a := PI * i / rows
		profile.append(Vector2(sin(a), -cos(a)))
	lathe(xf * Transform3D(Basis.from_scale(r), Vector3.ZERO), profile, n, col)


func torus(xf: Transform3D, big: float, small: float, n: int, m: int, col: Color) -> void:
	for i in n:
		for j in m:
			var q: Array[Vector3] = []
			for s in [[0, 0], [1, 0], [1, 1], [0, 1]]:
				var a: float = TAU * (i + s[0]) / n
				var b: float = TAU * (j + s[1]) / m
				q.append(xf * Vector3(sin(a) * (big + cos(b) * small), sin(b) * small, cos(a) * (big + cos(b) * small)))
			quad(q[0], q[1], q[2], q[3], col)


## 2点を結ぶ細い棒（ロープや網）
func rod(a: Vector3, b: Vector3, r: float, col: Color, n: int = 4) -> void:
	var d := b - a
	var l := d.length()
	if l < 0.001:
		return
	var y := d / l
	var x := y.cross(Vector3.UP if absf(y.y) < 0.95 else Vector3.RIGHT).normalized()
	cyl(Transform3D(Basis(x, y, x.cross(y)), a), r, r, l, n, col)


func mesh(baked = null) -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_COLOR] = cols
	var flags := 0
	if baked != null:
		arrays[Mesh.ARRAY_CUSTOM0] = baked
		flags = Mesh.ARRAY_CUSTOM_RGBA8_UNORM << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
	var m := ArrayMesh.new()
	if verts.size() > 0:
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, flags)
	return m
