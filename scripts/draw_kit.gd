extends Control
## Pinceles para dibujar con código (pueblo e historia del inicio).

var radial: Texture2D
var xf = Transform2D.IDENTITY     # transformación actual (como el save/translate del canvas)
var stack = []

func _init() -> void:
	var g = Gradient.new()
	g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
	g.offsets = PackedFloat32Array([0.0, 1.0])
	var t = GradientTexture2D.new()
	t.gradient = g
	t.width = 128
	t.height = 128
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	radial = t
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func push() -> void:
	stack.append(xf)

func pop() -> void:
	xf = stack.pop_back()
	draw_set_transform_matrix(xf)

func translate(x: float, y: float) -> void:
	xf = xf * Transform2D(0, Vector2(x, y))
	draw_set_transform_matrix(xf)

func rotate(a: float) -> void:
	xf = xf * Transform2D(a, Vector2.ZERO)
	draw_set_transform_matrix(xf)

func scale_by(sx: float, sy: float) -> void:
	xf = xf * Transform2D(0, Vector2(sx, sy), 0, Vector2.ZERO)
	draw_set_transform_matrix(xf)

func set_xf(t: Transform2D) -> void:
	xf = t
	draw_set_transform_matrix(xf)

func vgrad(r: Rect2, stops: Array) -> void:
	# stops: [[offset, Color], ...]
	for i in stops.size() - 1:
		var a = stops[i]
		var b = stops[i + 1]
		var y0 = r.position.y + r.size.y * a[0]
		var y1 = r.position.y + r.size.y * b[0]
		var pts = PackedVector2Array([Vector2(r.position.x, y0), Vector2(r.end.x, y0), Vector2(r.end.x, y1), Vector2(r.position.x, y1)])
		draw_polygon(pts, PackedColorArray([a[1], a[1], b[1], b[1]]))

func glow(x: float, y: float, r: float, c: Color, a: float) -> void:
	if r <= 0: return
	draw_texture_rect(radial, Rect2(x - r, y - r, r * 2, r * 2), false, Color(c, a))

func ell(x: float, y: float, rx: float, ry: float, c: Color, rot := 0.0) -> void:
	var pts = PackedVector2Array()
	var n = 24
	for i in n:
		var a = i * TAU / n
		var p = Vector2(cos(a) * rx, sin(a) * ry).rotated(rot)
		pts.append(Vector2(x, y) + p)
	draw_colored_polygon(pts, c)

func poly(pts: Array, c: Color) -> void:
	draw_colored_polygon(PackedVector2Array(pts), c)

func quad_pts(p0: Vector2, c: Vector2, p1: Vector2, n := 10) -> Array:
	var out = []
	for i in range(1, n + 1):
		var t = float(i) / n
		out.append(p0.lerp(c, t).lerp(c.lerp(p1, t), t))
	return out

func bez_pts(p0: Vector2, c1: Vector2, c2: Vector2, p1: Vector2, n := 14) -> Array:
	var out = []
	for i in range(1, n + 1):
		var t = float(i) / n
		var u = 1 - t
		out.append(p0 * u * u * u + c1 * 3 * u * u * t + c2 * 3 * u * t * t + p1 * t * t * t)
	return out

func line_path(pts: Array, c: Color, w: float) -> void:
	draw_polyline(PackedVector2Array(pts), c, w, true)
