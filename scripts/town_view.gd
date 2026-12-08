extends "res://scripts/draw_kit.gd"
## El pueblo que vas reconstruyendo: cielo, montaña, edificios pintados, gente y fuegos artificiales.

const W = 720.0
const H = 420.0
var T0 = 0.0
var TFX = []
var fw_t = 0.0

func _process(dt: float) -> void:
	dt = min(dt, 0.05)
	T0 += dt
	if G.town_total() >= D.TOWN.size() * D.TOWN_MAX:
		fw_t -= dt
		if fw_t <= 0:
			fw_t = D.rand(0.6, 1.4)
			firework(D.rand(80, 640), D.rand(30, 130))
	for f in TFX:
		f.life -= dt
		if f.get("ring"):
			f.r += 260 * dt
			continue
		f.vy += (60 if f.get("fw") else 320) * dt
		f.x += f.vx * dt
		f.y += f.vy * dt
		f.vx *= 0.98
	TFX = TFX.filter(func(f): return f.life > 0)
	queue_redraw()

func burst(bx: float, row: int) -> void:
	var x = bx * W
	var y = 330.0 if row else 190.0
	for i in 60:
		var a = D.rand(0, TAU)
		var v = D.rand(60, 260)
		TFX.append({"x": x, "y": y, "vx": cos(a) * v, "vy": sin(a) * v - 120, "c": D.hsl(D.rand(30, 60), 95, D.rand(55, 75)), "life": D.rand(0.8, 1.5), "s": D.rand(2, 5)})
	TFX.append({"ring": true, "x": x, "y": y, "r": 10.0, "life": 0.5})
	if G.town_total() >= D.TOWN.size() * D.TOWN_MAX:
		for i in 4:
			Snd.later(i * 0.3, func(): firework(D.rand(100, 620), D.rand(40, 140)))

func firework(x: float, y: float) -> void:
	var h = D.rand(0, 360)
	for i in 50:
		var a = i / 50.0 * TAU
		var v = D.rand(80, 150)
		TFX.append({"x": x, "y": y, "vx": cos(a) * v, "vy": sin(a) * v, "c": D.hsl(h + D.rand(-20, 20), 95, 65), "life": D.rand(1, 1.6), "s": 2.5, "fw": true})
	Snd.tone(D.rand(500, 900), 0.3, "sine", 0.03)

func mix(a: String, b: String, t: float) -> Color:
	return Color(a).lerp(Color(b), t)

func _draw() -> void:
	var k = size.x / W
	stack = []
	set_xf(Transform2D(0, Vector2(k, k), 0, Vector2.ZERO))
	var t = G.town_total()
	var p = float(t) / (D.TOWN.size() * D.TOWN_MAX)
	var bg0 = Art.tex("fondo_pueblo_0")
	if bg0:
		_bg(bg0, 1.0)
		var bg1 = Art.tex("fondo_pueblo_1")
		if bg1 and p > 0: _bg(bg1, smoothstep(0.0, 1.0, p))
	else:
		_bg_code(p, t)
	_rest(p, t)

func _bg(tx: Texture2D, a: float) -> void:
	var iw = float(tx.get_width())
	var ih = float(tx.get_height())
	var cw = ih * W / H
	draw_texture_rect_region(tx, Rect2(0, 0, W, H), Rect2((iw - cw) / 2, 0, cw, ih), Color(1, 1, 1, a))

func _bg_code(p: float, t: int) -> void:
	vgrad(Rect2(0, 0, W, 260), [[0, mix("#33363e", "#2a4f96", p)], [1, mix("#6b625a", "#ffad66", p)]])
	draw_rect(Rect2(0, 260, W, H - 260), mix("#6b625a", "#ffad66", p))
	glow(560, 120, 140, Color(1, 0.86, 0.55), 0.25 + 0.45 * p)
	draw_circle(Vector2(560, 120), 30, mix("#b8b2aa", "#ffe08a", p))
	var cc = Color(1, 1, 1, 0.25 + 0.2 * p)
	for i in 4:
		var cx = fmod(i * 230 + T0 * (8 + i * 3), W + 200) - 100
		var cy = 40 + i * 22
		ell(cx, cy, 50, 12, cc)
		ell(cx + 30, cy - 8, 32, 12, cc)
	poly([Vector2(0, 230), Vector2(70, 90), Vector2(150, 150), Vector2(240, 70), Vector2(360, 170), Vector2(470, 110), Vector2(600, 180), Vector2(720, 120), Vector2(720, 260), Vector2(0, 260)], mix("#3d3530", "#5b4636", p))
	poly([Vector2(335, 215), Vector2(335, 185)] + quad_pts(Vector2(335, 185), Vector2(360, 160), Vector2(385, 185)) + [Vector2(385, 215)], Color("#1a120c"))
	draw_rect(Rect2(330, 178, 6, 38), Color("#6a4a2e"))
	draw_rect(Rect2(384, 178, 6, 38), Color("#6a4a2e"))
	draw_rect(Rect2(326, 174, 68, 7), Color("#6a4a2e"))
	draw_rect(Rect2(0, 238, W, H - 238), mix("#4b4540", "#a7865c", p))
	draw_rect(Rect2(0, 262, W, 28), mix("#3e3934", "#8b6c48", p))
	draw_rect(Rect2(0, 398, W, 22), mix("#3e3934", "#8b6c48", p))
	var seed = 5
	for i in 160:
		seed = (seed * 16807) % 2147483647
		var a = seed / 2147483647.0
		seed = (seed * 16807) % 2147483647
		var b = seed / 2147483647.0
		seed = (seed * 16807) % 2147483647
		var c = seed / 2147483647.0
		seed = (seed * 16807) % 2147483647
		var d = seed / 2147483647.0
		ell(a * W, 240 + b * 180, 4 + c * 5, 2 + d * 2, Color(0, 0, 0, 0.12))

func _rest(p: float, t: int) -> void:
	if t >= 8 and not Art.has("fondo_pueblo_1"):
		for kk in 2:
			var y0 = 14 + kk * 26
			line_path([Vector2(0, y0)] + quad_pts(Vector2(0, y0), Vector2(W / 2, y0 + 18), Vector2(W, y0), 16), Color(1, 1, 1, 0.5), 1)
			var n = min(26, int(t * 0.7))
			for i in n:
				var fx = (i + 0.5) / n * W
				var q = fx / W
				var fy = y0 + 4 * 18 * q * (1 - q)
				var sw = sin(T0 * 3 + i) * 2
				poly([Vector2(fx - 9, fy), Vector2(fx + 9, fy), Vector2(fx + 8 + sw, fy + 16), Vector2(fx - 8 + sw, fy + 16)], D.hsl(fmod(i * 47 + kk * 90, 360), 80, 60))
	for b in D.TOWN:
		if not b.row: _bld(b, G.town_lv(b.id), b.x * W, 252, 0.92)
	for b in D.TOWN:
		if b.row: _bld(b, G.town_lv(b.id), b.x * W, 396, 1)
	var folks = 0
	for i in folks:
		var dir = 1 if i % 2 else -1
		var sp = 14 + (i * 7) % 16
		var x = fposmod(i * 131 + dir * T0 * sp, W + 60) - 30
		var y = 282.0 if i % 3 == 0 else 410.0
		var bob = abs(sin(T0 * 6 + i)) * 2
		ell(x, y, 7, 2.5, Color(0, 0, 0, 0.25))
		var lg = sin(T0 * 8 + i) * 3
		draw_line(Vector2(x, y - 9), Vector2(x - lg, y), Color("#2a1d14"), 2.5)
		draw_line(Vector2(x, y - 9), Vector2(x + lg, y), Color("#2a1d14"), 2.5)
		draw_rect(Rect2(x - 4, y - 21 - bob, 8, 13), D.hsl(fmod(i * 67, 360), 55, 50))
		draw_circle(Vector2(x, y - 25 - bob), 4, Color("#e0b48a"))
		if i % 3 == 1:
			ell(x, y - 28 - bob, 8, 2.5, Color("#d8b25a"))
			draw_rect(Rect2(x - 3.5, y - 32 - bob, 7, 4), Color("#d8b25a"))
	for f in TFX:
		if f.get("ring"):
			draw_arc(Vector2(f.x, f.y), f.r, 0, TAU, 40, Color(1, 0.86, 0.47, max(0, f.life * 2)), 4)
			continue
		draw_rect(Rect2(f.x - f.s / 2, f.y - f.s / 2, f.s, f.s), Color(f.c, clamp(f.life * 1.5, 0, 1)))
	# viñeta
	draw_texture_rect(radial, Rect2(-100, -150, W + 200, H + 300), false, Color(0, 0, 0, 0))
	var va = 0.55 - 0.25 * p
	vgrad(Rect2(0, 0, W, 60), [[0, Color(0, 0, 0, va * 0.7)], [1, Color(0, 0, 0, 0)]])
	vgrad(Rect2(0, H - 60, W, 60), [[0, Color(0, 0, 0, 0)], [1, Color(0, 0, 0, va * 0.7)]])

func _bld(b: Dictionary, l: int, x: float, y: float, k: float) -> void:
	var r = l == 0
	push()
	translate(x, y)
	scale_by(k, k)
	if l >= 5:
		glow(0, -60, 120, Color(1, 0.84, 0.43), 0.35 + 0.12 * sin(T0 * 3 + x))
	ell(0, 0, 70, 8, Color(0, 0, 0, 0.3))
	var bs = Art.tex("pb_" + b.id + ("_r" if r else ""))
	if bs:
		var ar = float(bs.get_height()) / bs.get_width()
		var w = min(176.0, 140.0 / ar)
		var hh = w * ar
		var br = 1.0 if (r or l >= D.TOWN_MAX) else 0.82 + 0.045 * l
		draw_texture_rect(bs, Rect2(-w / 2, 8 - hh, w, hh), false, Color(br, br, br))
	if l >= 5:
		for i in 3:
			var q = fmod(T0 * 0.8 + i / 3.0 + x * 0.01, 1.0)
			var a = i * 2.1 + x
			var sx = cos(a) * 50
			var sy = -60 + sin(a) * 40
			var c = Color(1, 0.94, 0.67, sin(q * PI))
			poly([Vector2(sx, sy - 5), Vector2(sx + 1.5, sy), Vector2(sx, sy + 5), Vector2(sx - 1.5, sy)], c)
			poly([Vector2(sx - 5, sy), Vector2(sx, sy + 1.5), Vector2(sx + 5, sy), Vector2(sx, sy - 1.5)], c)
	pop()
