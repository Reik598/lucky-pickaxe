extends Control
## Dibuja la mina (fondo, rocas, monedas, efectos y textos) y recibe los toques.

var layers = []
var c: CanvasItem         # capa en la que se dibuja ahora
var radial: Texture2D     # blanco al centro, transparente en la orilla
var radial_soft: Texture2D
var lin: Texture2D        # blanco a transparente, de izquierda a derecha
var vignette: Texture2D
var bg_key = ""
var demo_ores = []
var raw_dt = 0.016
var crack_cache = {}
var crack_order = []
var font: Font

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	font = Art.font(800)
	radial = _grad_tex(true, [Color(1, 1, 1, 1), Color(1, 1, 1, 0)], [0.0, 1.0])
	radial_soft = _grad_tex(true, [Color(1, 1, 1, 1), Color(1, 1, 1, 0.45), Color(1, 1, 1, 0)], [0.0, 0.35, 1.0])
	lin = _grad_tex(false, [Color(1, 1, 1, 1), Color(1, 1, 1, 0)], [0.0, 1.0])
	vignette = _grad_tex(true, [Color(1, 0.706, 0.392, 0.10), Color(0, 0, 0, 0.15), Color(0, 0, 0, 0.78)], [0.24, 0.6, 1.0])
	for i in 5:
		var n = Node2D.new()
		if i == 1 or i == 3:
			var m = CanvasItemMaterial.new()
			m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
			n.material = m
		add_child(n)
		layers.append(n)
	layers[0].draw.connect(func(): c = layers[0]; _draw_base())
	layers[1].draw.connect(func(): c = layers[1]; _draw_add())
	layers[2].draw.connect(func(): c = layers[2]; _draw_mid())
	layers[3].draw.connect(func(): c = layers[3]; _draw_add_fx())
	layers[4].draw.connect(func(): c = layers[4]; _draw_top())
	resized.connect(_on_resize)
	_on_resize()

func _grad_tex(rad: bool, cols: Array, offs: Array) -> Texture2D:
	var g = Gradient.new()
	g.colors = PackedColorArray(cols)
	g.offsets = PackedFloat32Array(offs)
	var t = GradientTexture2D.new()
	t.gradient = g
	t.width = 128
	t.height = 128 if rad else 4
	if rad:
		t.fill = GradientTexture2D.FILL_RADIAL
		t.fill_from = Vector2(0.5, 0.5)
		t.fill_to = Vector2(1.0, 0.5)
	else:
		t.fill_from = Vector2(0, 0)
		t.fill_to = Vector2(1, 0)
	return t

func _on_resize() -> void:
	G.set_view(size.x, size.y)
	if G.mode == "title" or demo_ores.is_empty():
		reset_demo()

func reset_demo() -> void:
	demo_ores = []
	var m: String = G.mode
	for i in 8:
		G.spawn_ore(demo_ores, D.randi_r(0, 5), false)
	G.mode = m

# ---------------- entrada ----------------
func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed:
			G.aim = {"x": e.position.x, "y": e.position.y, "show": true}
			G.pressing = true
			G.auto_t = 0.24
			if G.mode == "mine":
				G.swing_at(e.position.x, e.position.y)
				if G.ui: G.ui.hide_hint()
		else:
			G.pressing = false
		accept_event()
	elif e is InputEventMouseMotion:
		G.aim.x = e.position.x
		G.aim.y = e.position.y

# ---------------- ciclo ----------------
func _process(delta: float) -> void:
	var raw: float = min(0.05, delta)
	raw_dt = raw
	var dt = raw
	if G.hit_stop > 0:
		G.hit_stop -= raw
		dt = raw * 0.08
	G.clock += dt
	if G.mode == "title":
		G.update_ores(demo_ores, dt)
	G.update_mine(dt)
	if G.mode == "mine" and G.T and not G.T.paused:
		G.tut_update(dt)
		G.mine_tips(dt)
	_sim(dt, raw)
	var vis: bool = G.mode != "hub"
	for l in layers:
		l.visible = vis
		if vis:
			l.queue_redraw()
	if G.mode == "mine" and G.ui:
		G.ui.update_hud()

var shake_off = Vector2.ZERO
var _dt = 0.016

func _sim(dt: float, raw: float) -> void:
	_dt = dt
	var FX: Dictionary = G.FX
	var sh: float = FX.shake * (0.2 if G.CFG.get("soft", false) else 1.0)
	FX.shake = max(0, FX.shake - dt * 40)
	shake_off = Vector2(D.rand(-sh, sh) * 0.5, D.rand(-sh, sh) * 0.5) if sh > 0 else Vector2.ZERO
	var u: float = G.V.u
	for r in FX.rings: r.life -= dt
	FX.rings = FX.rings.filter(func(r): return r.life > 0)
	for b in FX.beams: b.life -= dt
	FX.beams = FX.beams.filter(func(b): return b.life > 0)
	for h in FX.holes: h.life -= dt
	FX.holes = FX.holes.filter(func(h): return h.life > 0)
	for l in FX.lights: l.life -= dt
	FX.lights = FX.lights.filter(func(l): return l.life > 0)
	for t in FX.twinkles: t.life -= dt
	FX.twinkles = FX.twinkles.filter(func(t): return t.life > 0)
	for p in FX.parts:
		p.life -= dt
		if not p.get("float"):
			p.vz -= 1000 * u * dt
		p.z += p.vz * dt
		if p.z < 0:
			p.z = 0.0; p.vz *= -0.3; p.vx *= 0.5; p.vy *= 0.5
		p.x += p.vx * dt
		p.y += p.vy * dt
		if p.get("shard"):
			p.rot += p.vr * dt
			if p.z == 0: p.vr *= 0.85
		elif p.get("conf"):
			p.rot += dt * 8
	FX.parts = FX.parts.filter(func(p): return p.life > 0)
	if G.CFG.get("low", false) and FX.parts.size() > 140:
		FX.parts = FX.parts.slice(FX.parts.size() - 140)
	for p in FX.sp:
		p.life -= dt
		p.rot += p.vr * dt
		p.y += p.vy * dt
	FX.sp = FX.sp.filter(func(p): return p.life > 0)
	for t in FX.texts:
		t.life -= dt
		t.y -= (8 if t.get("slow") else 45) * dt
		if t.get("pop", 0) > 0: t.pop -= dt * 5
	FX.texts = FX.texts.filter(func(t): return t.life > 0)
	if FX.banner and FX.banner.life > 0 and G.mode == "mine": FX.banner.life -= dt
	if FX.relic and FX.relic.life > 0 and G.mode == "mine": FX.relic.life -= dt
	if FX.skull and FX.skull.life > 0 and G.mode == "mine": FX.skull.life -= dt
	if FX.gain and FX.gain.t > 0 and G.mode == "mine": FX.gain.t -= dt
	if G.mode == "mine" and G.aim.show:
		G.swing_t = min(1, G.swing_t + dt / 0.2)
	if G.mode == "mine" and G.T and G.T.overtime and randf() < dt * 6:
		var V: Dictionary = G.V
		G.part({"x": D.rand(V.fx, V.fx + V.fw), "y": D.rand(V.fy, V.fy + V.fh * 0.5), "z": D.rand(150, 300) * u, "vx": 0.0, "vy": 0.0, "vz": 0.0, "c": "#6b5444", "life": 1.0, "s": D.rand(2, 3.5) * u, "rock": true})
	if G.motes.is_empty():
		for i in 36:
			G.motes.append({"x": randf(), "y": randf(), "vx": D.rand(-0.01, 0.01), "vy": D.rand(-0.012, -0.003), "s": D.rand(0.6, 1.8), "ph": D.rand(0, 6.28)})
	for m in G.motes:
		m.x += m.vx * dt; m.y += m.vy * dt
		if m.y < 0:
			m.y = 1.0; m.x = randf()
		if m.x < 0 or m.x > 1: m.x = randf()
	if FX.flash and FX.flash.a > 0:
		FX.flash.a -= raw * 1.8

# ---------------- ayudantes de dibujo ----------------
func ellipse(cx: float, cy: float, rx: float, ry: float, col: Color, rot := 0.0) -> void:
	if rx <= 0 or ry <= 0: return
	c.draw_set_transform(Vector2(cx, cy) + shake_off * _sk, rot, Vector2(1, ry / rx))
	c.draw_circle(Vector2.ZERO, rx, col)
	c.draw_set_transform(shake_off * _sk, 0, Vector2.ONE)

func ellipse_line(cx: float, cy: float, rx: float, ry: float, col: Color, w: float, a0 := 0.0, a1 := TAU) -> void:
	if rx <= 0 or ry <= 0: return
	var pts = PackedVector2Array()
	var n = 40
	for i in n + 1:
		var a = a0 + (a1 - a0) * i / n
		pts.append(Vector2(cx + cos(a) * rx, cy + sin(a) * ry))
	c.draw_polyline(pts, col, w, true)

func glow(x: float, y: float, r: float, col: Color, tex: Texture2D = null) -> void:
	if r <= 0: return
	c.draw_texture_rect(tex if tex else radial, Rect2(x - r, y - r, r * 2, r * 2), false, col)

func tex_at(t: Texture2D, x: float, y: float, w: float, h: float, mod := Color.WHITE, rot := 0.0, flip := false) -> void:
	if not t: return
	c.draw_set_transform(Vector2(x, y) + shake_off * _sk, rot, Vector2(-1 if flip else 1, 1))
	c.draw_texture_rect(t, Rect2(-w / 2, -h / 2, w, h), false, mod)
	c.draw_set_transform(shake_off * _sk, 0, Vector2.ONE)

func text(s: String, x: float, y: float, size: float, col: Color, outline := 4.0, align := 0, fnt: Font = null) -> float:
	var f: Font = fnt if fnt else font
	var fs = int(max(1, size))
	var w = f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var asc = f.get_ascent(fs)
	var desc = f.get_descent(fs)
	var px = x - w / 2 if align == 0 else (x if align < 0 else x - w)
	var py = y + (asc - desc) / 2
	if outline > 0:
		c.draw_string_outline(f, Vector2(px, py), s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, int(outline), Color(0, 0, 0, 0.75 * col.a))
	c.draw_string(f, Vector2(px, py), s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
	return w

func edge_glow(rgb: Color, a: float, w: float) -> void:
	var V: Dictionary = G.V
	var col = Color(rgb.r, rgb.g, rgb.b, a)
	c.draw_texture_rect(lin, Rect2(0, 0, w, V.h), false, col)
	c.draw_set_transform(Vector2(V.w, 0), 0, Vector2(-1, 1))
	c.draw_texture_rect(lin, Rect2(0, 0, w, V.h), false, col)
	c.draw_set_transform(Vector2(0, 0), PI / 2, Vector2(1, -1))
	c.draw_texture_rect(lin, Rect2(0, 0, w, V.w), false, col)
	c.draw_set_transform(Vector2(0, V.h), -PI / 2, Vector2(1, 1))
	c.draw_texture_rect(lin, Rect2(0, 0, w, V.w), false, col)
	c.draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)

var _sk = 1.0  # si el temblor mueve esta capa

# ---------------- capa 0: fondo, hoyos, vetas y rocas ----------------
func _draw_base() -> void:
	var V: Dictionary = G.V
	var u: float = V.u
	_sk = 0.0
	c.draw_rect(Rect2(0, 0, V.w, V.h), Color("#1c140f"))
	var bm: String = G.biome() if G.S else "mina"
	var pk: String = G.pc_bg()
	var art = Art.tex("fondo_" + bm)
	if pk != "":
		var pt = Art.tex(pk)
		c.draw_texture_rect(pt, G.pc_rect(pt.get_width(), pt.get_height()), false)
		art = null
	if not art and pk == "" and bm in ["mina", "cristal", "ciudad", "lava", "nucleo"]:
		art = Art.tex("fondo")
	if art:
		var br: Rect2 = G.bg_rect(art.get_width(), art.get_height())
		if V.get("wide", false):
			# a los lados: la misma cueva, más grande y oscura, para que no queden franjas
			var k2: float = max(V.w / art.get_width(), V.h / art.get_height()) * 1.15
			var aw2 = art.get_width() * k2
			var ah2 = art.get_height() * k2
			c.draw_texture_rect(art, Rect2((V.w - aw2) / 2, (V.h - ah2) / 2, aw2, ah2), false, Color(0.24, 0.2, 0.18))
			# sombra suave en las orillas de la mina
			for i in 16:
				var a2: float = 0.55 * pow((16 - i) / 16.0, 2)
				var wd: float = br.size.x * 0.015
				c.draw_rect(Rect2(br.position.x - wd * (i + 1), 0, wd, V.h), Color(0, 0, 0, a2))
				c.draw_rect(Rect2(br.end.x + wd * i, 0, wd, V.h), Color(0, 0, 0, a2))
		c.draw_texture_rect(art, br, false)
	var cxm: float = V.w / 2
	var cym: float = V.fy + V.fh * 0.5
	var R: float = Vector2(V.w, V.h).length() * 0.62
	c.draw_texture_rect(vignette, Rect2(cxm - R, cym - R, R * 2, R * 2), false)
	# lo de afuera del círculo de la viñeta queda oscuro
	var dark = Color(0, 0, 0, 0.78)
	if cym - R > 0: c.draw_rect(Rect2(0, 0, V.w, cym - R), dark)
	if cym + R < V.h: c.draw_rect(Rect2(0, cym + R, V.w, V.h - cym - R), dark)
	_sk = 1.0
	c.draw_set_transform(shake_off, 0, Vector2.ONE)
	var FX: Dictionary = G.FX
	for r in FX.rings:
		var p: float = 1 - r.life / r.max
		var col = Color(1, 0.353, 0.235, r.life / r.max) if r.get("red") else Color(1, 0.9, 0.706, 0.6 * r.life / r.max)
		var rr: float = r.r * (0.6 + p * 0.4)
		ellipse_line(r.x + shake_off.x, r.y + shake_off.y, rr, rr * 0.75, col, 3 * u)
	for h in FX.holes:
		ellipse(h.x, h.y, h.r * 1.05, h.r * 0.32, Color(0.086, 0.059, 0.039, 0.6 * min(1, h.life)))
	var list: Array = demo_ores if G.mode == "title" else (G.T.ores if G.T else [])
	for o in list:
		if not o.vein or o.pop <= 0.6:
			continue
		for n in list:
			if n != o and n.vein == o.vein and n.pop > 0.6 and n.x > o.x:
				var col: Color = D.hsl(fmod(G.clock * 120, 360), 90, 65) if o.get("rainbow") else Color(G.fk0(o))
				col.a = 0.55 + 0.2 * sin(G.clock * 4)
				var ay: float = o.y + o.r * 0.5
				var by: float = n.y + n.r * 0.5
				var mx: float = (o.x + n.x) / 2
				var my: float = (ay + by) / 2 + 6 * u
				c.draw_polyline(PackedVector2Array([Vector2(o.x, ay), Vector2(mx - 4 * u, my), Vector2(mx + 4 * u, my - 4 * u), Vector2(n.x, by)]), col, 3 * u, true)
	var sorted = list.duplicate()
	sorted.sort_custom(func(a, b): return a.y < b.y)
	if G.T and G.mode == "mine":
		for h in G.T.get("holes", []):
			draw_hole(h)
	for o in sorted:
		draw_ore(o)
	if G.T and G.mode == "mine":
		draw_boss_bar()
	c.draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)

func crack_tex(key: String, base: Texture2D, lvl: int, variant: int) -> Texture2D:
	var ck = "%s|%d|%d" % [key, lvl, variant]
	if crack_cache.has(ck):
		return crack_cache[ck]
	var gk = Art.tex("grieta%d" % lvl)
	if not gk or not base:
		return null
	var img = base.get_image()
	if img.is_compressed(): img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	var W = img.get_width()
	var H = img.get_height()
	var cimg = gk.get_image()
	if cimg.is_compressed(): cimg.decompress()
	cimg.convert(Image.FORMAT_RGBA8)
	var cs = int(min(W, H) * (1.1 if lvl == 1 else 1.35))
	cimg.resize(cs, cs, Image.INTERPOLATE_BILINEAR)
	for i in variant % 4:
		cimg.rotate_90(CLOCKWISE)
	if variant >= 4:
		cimg.flip_x()
	var layer = Image.create(W, H, false, Image.FORMAT_RGBA8)
	var t = int(max(1, W / 60.0))
	var cx = W / 2 - cs / 2
	var cy = int(H * 0.55) - cs / 2
	for off in [Vector2i(0, 0), Vector2i(t, 0), Vector2i(0, t), Vector2i(-t, 0), Vector2i(0, -t)]:
		layer.blend_rect(cimg, Rect2i(0, 0, cs, cs), Vector2i(cx, cy) + off)
	var out = img.duplicate()
	out.blend_rect_mask(layer, img, Rect2i(0, 0, W, H), Vector2i(0, 0))
	var tex = ImageTexture.create_from_image(out)
	crack_cache[ck] = tex
	crack_order.append(ck)
	if crack_order.size() > 80:
		crack_cache.erase(crack_order.pop_front())
	return tex

func draw_ore(o: Dictionary) -> void:
	if o.get("chest"):
		draw_chest(o); return
	if o.get("plant"):
		draw_plant(o); return
	if o.has("legend"):
		draw_legend_ore(o); return
	var V: Dictionary = G.V
	var u: float = V.u
	var clock: float = G.clock
	var ore = D.ORES[o.type]
	var r: float = o.r
	if o.get("heart") or o.get("boss"):
		r *= 1 + (0.035 if o.get("boss") else 0.06) * max(0, sin(clock * (3.2 if o.get("boss") else 5.7)))
	var e: float = clamp(o.pop, 0, 1)
	var ease = 1 - pow(1 - e, 3)
	var jit: float = (randf() - 0.5) * r * 0.16 * o.shake if o.shake > 0 else 0.0
	var x: float = o.x + jit
	var gy: float = o.y + r * 0.55
	var y: float = o.y + (1 - ease) * r * 1.6
	if o.pop <= 0:
		return
	var m: float = min(1, e * 4)
	ellipse(o.x, gy, r * 1.1 * m, r * 0.34 * m, Color(0.086, 0.059, 0.039, 0.7))
	for cl in o.shape.clods:
		ellipse(o.x + cos(cl.a) * r * 1.12 * m, gy + sin(cl.a) * r * 0.36 * m, cl.s * r * m, cl.s * r * 0.7 * m, Color("#6e5643") if cl.l else Color("#4f3d30"))
	if o.get("rainbow") or o.get("heart"):
		glow(o.x, y, r * 2.4, D.hsl(fmod(clock * 90 + o.x * 0.6 + 180, 360), 90, 65, 0.45))
	if o.get("boss"):
		var B = D.BOSSES[o.bi]
		glow(o.x, y, r * 2.6, D.rgb(B.col, 0.4 + 0.12 * sin(clock * 3)))
	if o.get("guard") and G.T:
		var bo = null
		for b in G.T.ores:
			if b.get("boss"): bo = b
		if bo:
			ellipse_line(o.x + shake_off.x, gy + shake_off.y, r * 1.2, r * 0.4, D.rgb(D.BOSSES[bo.bi].col, 0.6 + 0.3 * sin(clock * 6)), 2.5 * u)
	if o.golden:
		glow(o.x, y, r * 2.2, Color(1, 0.82, 0.35, 0.35 + 0.15 * sin(clock * 5)))
	if o.get("cursed"):
		glow(o.x, y, r * 2, Color(0.59, 0.2, 1, 0.35 + 0.15 * sin(clock * 4 + o.x)))
	elif ore.get("glow") and not o.gas and not o.get("lead") and not o.golden and not o.get("rainbow"):
		glow(o.x, y, r * 2.1, D.glow_col(ore.glow, 0.28 + 0.1 * sin(clock * 3 + o.x)))
	if o.gas:
		glow(o.x, y - r * 0.4, r * 1.8, Color(0.59, 1, 0.43, 0.22 + 0.1 * sin(clock * 3 + o.x)))
	var sk: String = G.ore_tex_key(o)
	var sp = Art.tex(sk)
	if not sp: sp = Art.tex(ore.id)
	if sp:
		var k: float = min(r * 2.35 / sp.get_width(), r * 2.3 / sp.get_height())
		var w: float = sp.get_width() * k
		var hh: float = sp.get_height() * k
		var sx: float = x - w / 2
		var sy: float = y + r * 0.75 - hh
		var dmg: float = 1 - o.hp / o.max
		var tex = sp
		if dmg > 0:
			var lvl = 1 if dmg < 0.4 else (2 if dmg < 0.75 else 3)
			var ct = crack_tex(sk, sp, lvl, o.shape.get("flip", 0))
			if ct: tex = ct
		var sq: float = o.squash
		var piv = Vector2(x, y + r * 0.3)
		var sc = Vector2(1 + sq * 0.12, 1 - sq * 0.12)
		c.draw_set_transform(piv + shake_off, 0, sc)
		var rect = Rect2(sx - piv.x, sy - piv.y, w, hh)
		var src = Rect2(0, 0, tex.get_width(), tex.get_height())
		if e < 1:
			var vis: float = clamp((gy - sy) / hh, 0, 1)
			rect.size.y = hh * vis
			src.size.y = tex.get_height() * vis
		var draw_part = func(mod: Color):
			if rect.size.y > 0:
				c.draw_texture_rect_region(tex, rect, src, mod)
		draw_part.call(Color.WHITE)
		if o.get("burnt"):
			draw_part.call(Color(0.14, 0.075, 0.04, 0.62))
		elif o.get("heat", 0) > 0.3:
			var kk: float = (o.heat - 0.3) / 0.7
			draw_part.call(Color(1, 0.35, 0.125, min(1, kk * 1.1)))
			draw_part.call(Color(6, 1.4, 0, kk * 0.3 * (0.8 + 0.2 * sin(clock * (4 + 10 * o.heat)))))
		if o.get("vd") and G.void_bright(o):
			draw_part.call(Color(4, 3.2, 5, 0.35 + 0.15 * sin(clock * 9)))
		if o.get("ice", 0.0) > clock:
			var st_: bool = o.get("statue", false)
			draw_part.call(Color(0.55, 0.85, 1.25, 0.75 if st_ else 0.5))
			draw_part.call(Color(2.2, 2.6, 3.0, (0.35 if st_ else 0.18) + 0.06 * sin(clock * 3 + o.x)))
			var it = fx_frame("fx_hielo", 8, 6.0, o.x)
			if it and e >= 1:
				# cascarón de hielo pintado (arte de Ricardo) encima de la roca
				var isz: float = max(rect.size.x, hh) * 1.15
				var ic: Vector2 = rect.position + Vector2(rect.size.x, hh) / 2
				c.draw_texture_rect(it, Rect2(ic.x - isz / 2, ic.y - isz / 2, isz, isz), false, Color(1, 1, 1, 0.75 if st_ else 0.5))
		if o.flash > 0:
			draw_part.call(Color(12, 12, 12, o.flash * 0.7))
		c.draw_set_transform(shake_off, 0, Vector2.ONE)
	if o.get("boss") and e >= 1:
		draw_boss_overlay(o, x, y, r)
	if o.has("glyph") and e >= 0.7:
		draw_glyph(int(o.glyph), x, y - r * 0.05, r * 0.5)
	if o.hp < o.max and o.hp > 0 and not o.get("boss") and not o.get("heart"):
		var bw = r * 1.4
		c.draw_rect(Rect2(x - bw / 2, y - r * 1.15, bw, 5), Color(0, 0, 0, 0.65))
		c.draw_rect(Rect2(x - bw / 2, y - r * 1.15, bw * (o.hp / o.max), 5), Color("#e9b24a"))

func draw_chest(o: Dictionary) -> void:
	if o.pop <= 0: return
	var r: float = o.r
	var e: float = clamp(o.pop, 0, 1)
	var x: float = o.x + ((randf() - 0.5) * r * 0.16 * o.shake if o.shake > 0 else 0.0)
	var y: float = o.y + (1 - e) * r
	glow(x, y, r * 2, Color(1, 0.82, 0.35, 0.3 + 0.15 * sin(G.clock * 4)))
	ellipse(x, y + r * 0.6, r * 1.1, r * 0.3, Color(0.086, 0.059, 0.039, 0.6))
	var sp = Art.tex("cofre")
	if sp:
		var w = r * 2.3
		var hh = w * sp.get_height() / sp.get_width()
		var sx = x - w / 2
		var sy = y + r * 0.75 - hh
		c.draw_texture_rect(sp, Rect2(sx, sy, w, hh), false)
		if o.flash > 0:
			c.draw_texture_rect(sp, Rect2(sx, sy, w, hh), false, Color(12, 12, 12, o.flash * 0.6))
		if o.hp < o.max:
			var bw = r * 1.4
			c.draw_rect(Rect2(x - bw / 2, sy - 8, bw, 5), Color(0, 0, 0, 0.65))
			c.draw_rect(Rect2(x - bw / 2, sy - 8, bw * (o.hp / o.max), 5), Color("#e9b24a"))

func draw_plant(o: Dictionary) -> void:
	if o.pop <= 0: return
	var psp = Art.tex("planta")
	if not psp: return
	var clock: float = G.clock
	var e: float = min(1, o.pop)
	var r: float = o.r
	var gy: float = o.y + r * 0.55
	var p = 0.5 + 0.5 * sin(clock * 4 + o.ph)
	var hh = r * 2.5 * (1 - pow(1 - e, 3))
	var w = hh * psp.get_width() / psp.get_height()
	ellipse(o.x, gy, r * 0.8, r * 0.25, Color(0.078, 0.118, 0.039, 0.55))
	glow(o.x, gy - hh * 0.7, r * 2, Color(0.667, 1, 0.35, 0.3 + 0.25 * p))
	c.draw_set_transform(Vector2(o.x, gy) + shake_off, sin(clock * 1.5 + o.ph) * 0.08, Vector2.ONE)
	c.draw_texture_rect(psp, Rect2(-w / 2, -hh, w, hh), false)
	if o.flash > 0:
		c.draw_texture_rect(psp, Rect2(-w / 2, -hh, w, hh), false, Color(12, 12, 12, o.flash * 0.6))
	c.draw_set_transform(shake_off, 0, Vector2.ONE)

func draw_glyph(k: int, x: float, y: float, s: float) -> void:
	var g = Art.tex("gl_%d" % k)
	if not g: return
	var q = s * 1.15 / max(g.get_width(), g.get_height())
	glow(x, y, s * 0.9, Color(1, 0.78, 0.31, 0.35 + 0.2 * sin(G.clock * 4)))
	c.draw_texture_rect(g, Rect2(x - g.get_width() * q / 2, y - g.get_height() * q / 2, g.get_width() * q, g.get_height() * q), false)

func draw_boss_overlay(o: Dictionary, x: float, y: float, r: float) -> void:
	var B = D.BOSSES[o.bi]
	var ms: Array = G.boss_mech(o)
	var u: float = G.V.u
	var clock: float = G.clock
	if o.get("shield", 0) > 0:
		var a: float = min(1, o.shield * 3) * (0.75 + 0.25 * sin(clock * 12))
		glow(x, y, r * 1.35, Color(0.55, 0.82, 1, 0.45 * a), radial_soft)
		ellipse_line(x + shake_off.x, y + shake_off.y, r * 1.35, r * 1.25, Color(0.86, 0.96, 1, 0.9 * a), 2.5 * u)
		ellipse_line(x + shake_off.x, y + shake_off.y, r * 1.15, r * 1.05, Color(1, 1, 1, 0.7 * a), 3 * u, 3.6, 4.4)
	var warm = 0.0
	if o.get("hot", 0) > 0: warm = 1.0
	elif "calor" in ms and o.get("htT", 3.0) < 0.9: warm = 0.35 if sin(clock * 30) > 0 else 0.0
	if warm:
		glow(x, y, r * 1.6, Color(1, 0.35, 0.08, 0.55 * warm))
	if "punto" in ms:
		var p: Vector2 = G.weak_pos(o)
		var pr = r * 0.2 * (1 + 0.15 * sin(clock * 9))
		glow(p.x, p.y, pr * 2.2, Color(1, 0.9, 0.5, 0.95), radial_soft)
		c.draw_arc(p, pr * (1.4 + 0.4 * fmod(clock * 2, 1.0)), 0, TAU, 32, Color(1, 0.9, 0.55, 0.9), 2 * u, true)
	for i in 6:
		var a = clock * 1.3 + i * 1.047
		c.draw_circle(Vector2(x + cos(a) * r * 1.5, y + sin(a) * r * 0.55), (2 + (i % 3)) * u, D.rgb(B.col, 0.85))

func draw_boss_bar() -> void:
	var o = null
	for x in G.T.ores:
		if x.get("boss") or x.get("heart"): o = x
	if not o or o.pop < 0.3: return
	var V: Dictionary = G.V
	var u: float = V.u
	var w: float = min(V.fw * 0.84, 420 * u)
	var h = 11 * u
	var x: float = V.w / 2 - w / 2
	var f: float = max(0, o.hp / o.max)
	var hud: float = G.ui.hud_bottom() if G.ui else 60.0
	var y: float = max(V.fy + 34 * u, hud + 26 * u)
	var B = D.BOSSES[o.bi] if o.get("boss") else null
	var col: String = B.col if B else "255,107,214"
	var nm: String = B.n if B else D.L("Corazón de la Montaña", "Heart of the Mountain")
	c.draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
	c.draw_rect(Rect2(x - 3 * u, y - 3 * u, w + 6 * u, h + 6 * u), Color(0.04, 0.024, 0.016, 0.78))
	c.draw_rect(Rect2(x - 3 * u, y - 3 * u, w + 6 * u, h + 6 * u), Color("#e9b24a"), false, 1.5 * u)
	c.draw_texture_rect(lin, Rect2(x, y, w * f, h), false, D.rgb(col, 0.75))
	c.draw_rect(Rect2(x + w * f * 0.3, y, w * f * 0.7, h), D.rgb(col, 0.6))
	c.draw_rect(Rect2(x, y, w * f, h * 0.35), Color(1, 1, 1, 0.35))
	var ticks = []
	if B and B.get("final"): ticks = [0.66, 0.33]
	elif B and "guardias" in B.get("m", []): ticks = [0.75, 0.5, 0.25]
	for t in ticks:
		c.draw_rect(Rect2(x + w * t - u, y - 2 * u, 2 * u, h + 4 * u), Color(0, 0, 0, 0.7))
	var lab: String = (D.L("JEFE FINAL · ", "FINAL BOSS · ") if (B and B.get("final")) else D.L("JEFE · ", "BOSS · ")) + nm
	text(lab, x, y - 9 * u, 15 * u, D.rgb(col), 4, -1)
	text(D.fmtS(ceil(o.hp)), x + w, y - 9 * u, 15 * u, Color("#f3e1b5"), 4, 1)
	c.draw_set_transform(shake_off, 0, Vector2.ONE)

func draw_legend_ore(o: Dictionary) -> void:
	var Lg = D.LEGENDS[o.legend]
	if o.pop <= 0: return
	var V: Dictionary = G.V
	var clock: float = G.clock
	var e: float = clamp(o.pop, 0, 1)
	var ease = 1 - pow(1 - e, 3)
	var r: float = o.r
	var gy: float = o.y + r * 0.6
	var y: float = o.y + (1 - ease) * r * 1.6 - sin(clock * 2) * r * 0.08
	var jit: float = (randf() - 0.5) * r * 0.16 * o.shake if o.shake > 0 else 0.0
	var m: float = min(1, e * 4)
	ellipse(o.x, gy, r * 1.1 * m, r * 0.34 * m, Color(0.086, 0.059, 0.039, 0.7))
	var gc: Color = D.rgb(Lg.glow)
	var beam = PackedVector2Array([Vector2(o.x - r * 0.5, V.fy), Vector2(o.x + r * 0.5, V.fy), Vector2(o.x + r * 1.3, y), Vector2(o.x - r * 1.3, y)])
	c.draw_colored_polygon(beam, Color(gc.r, gc.g, gc.b, 0.08 + 0.03 * sin(clock * 3)))
	for i in 12:
		var a = clock * 0.5 + i * PI / 6
		var d = Vector2(sin(a), -cos(a))
		var n = Vector2(d.y, -d.x)
		c.draw_colored_polygon(PackedVector2Array([Vector2(o.x, y), Vector2(o.x, y) + d * r * 3.2 + n * r * 0.3, Vector2(o.x, y) + d * r * 3.2 - n * r * 0.3]), Color(gc.r, gc.g, gc.b, 0.15))
	glow(o.x, y, r * 2.8, Color(gc.r, gc.g, gc.b, 0.5 + 0.15 * sin(clock * 4)))
	draw_leg_art(o.x + jit, y, r, Lg, clock, {"dmg": 1 - o.hp / o.max, "flash": o.flash * 0.7})
	for i in 5:
		var a = clock * 1.3 + i * 1.2566
		star4(o.x + cos(a) * r * 1.6, y + sin(a) * r * 1.05, r * 0.2 * (0.4 + 0.6 * abs(sin(clock * 4 + i))), Color.WHITE)

func star4(x: float, y: float, s: float, col: Color) -> void:
	var pts = PackedVector2Array()
	for i in 8:
		var a = i * PI / 4 - PI / 2
		var rr = s if i % 2 == 0 else s * 0.22
		pts.append(Vector2(x + cos(a) * rr, y + sin(a) * rr))
	c.draw_colored_polygon(pts, col)

func draw_leg_art(x: float, y: float, r: float, Lg: Dictionary, t: float, o := {}) -> void:
	var sp = Art.tex("leg_" + Lg.id)
	if not sp: return
	var k = r * 2.5 / max(sp.get_width(), sp.get_height())
	var w = sp.get_width() * k
	var hh = sp.get_height() * k
	var sx = 1.0
	if o.has("spin"):
		sx = max(0.08, abs(cos(o.spin)))
	c.draw_set_transform(Vector2(x, y) + shake_off * _sk, 0, Vector2(sx, 1))
	var rect = Rect2(-w / 2, -hh / 2, w, hh)
	if o.get("dark", false):
		c.draw_texture_rect(sp, rect, false, Color(0.05, 0.035, 0.03, 1))
	else:
		c.draw_texture_rect(sp, rect, false)
		var gc: Color = D.rgb(Lg.glow)
		c.draw_texture_rect(sp, rect, false, Color(gc.r * 3, gc.g * 3, gc.b * 3, max(0, 0.1 + 0.08 * sin(t * 4))))
		var dmg: float = o.get("dmg", 0.0)
		if dmg > 0:
			var lw: float = max(2, w * 0.025)
			for i in 6:
				var a = i * 1.1 + 0.4
				var L1: float = min(w, hh) * 0.5 * dmg
				c.draw_polyline(PackedVector2Array([Vector2.ZERO, Vector2(cos(a) * L1 * 0.55 + sin(a * 3) * w * 0.04, sin(a) * L1 * 0.55), Vector2(cos(a + 0.2) * L1, sin(a + 0.2) * L1)]), Color(1, 1, 1, 0.95), lw, true)
		if o.get("flash", 0.0) > 0:
			c.draw_texture_rect(sp, rect, false, Color(12, 12, 12, min(1, o.flash)))
	c.draw_set_transform(shake_off * _sk, 0, Vector2.ONE)

# ---------------- capa 1 (suma de luz): destellos, brillos, polvo y farol ----------------
func _draw_add() -> void:
	var V: Dictionary = G.V
	var u: float = V.u
	var clock: float = G.clock
	var FX: Dictionary = G.FX
	_sk = 1.0
	c.draw_set_transform(shake_off, 0, Vector2.ONE)
	for b in FX.beams:
		if b.get("met"):
			# meteorito pintado que cae hasta la roca
			var mt = Art.tex("fx_meteoro")
			var k: float = clamp(1.0 - b.life / b.max, 0, 1)
			var p = Vector2(b.x1, b.y1).lerp(Vector2(b.x2, b.y2), k)
			var mh: float = 46 * u
			var mw: float = mh * mt.get_width() / mt.get_height()
			glow(p.x, p.y, 30 * u, Color(1, 0.55, 0.15, 0.5))
			c.draw_texture_rect(mt, Rect2(p.x - mw * 0.2, p.y - mh * 0.8, mw, mh), false)
			continue
		var a: float = max(0, b.life / 0.4)
		var mx: float = (b.x1 + b.x2) / 2 + D.rand(-8, 8) * u
		var my: float = (b.y1 + b.y2) / 2 + D.rand(-8, 8) * u
		var pts = PackedVector2Array([Vector2(b.x1, b.y1), Vector2(mx, my), Vector2(b.x2, b.y2)])
		c.draw_polyline(pts, Color(0.43, 0.745, 1, 0.35 * a), 9 * u, true)
		c.draw_polyline(pts, Color(0.9, 0.98, 1, a), 3.5 * u, true)
	for l in FX.lights:
		var a: float = max(0, l.life / l.max)
		glow(l.x, l.y, l.r, Color(l.c.r, l.c.g, l.c.b, 0.55 * a))
	var list: Array = demo_ores if G.mode == "title" else (G.T.ores if G.T else [])
	if G.T and G.T.glowT > 0 and G.mode == "mine":
		for o in list:
			glow(o.x, o.y, o.r * 1.9, Color(1, 0.82, 0.35, 0.28 + 0.15 * sin(clock * 8)))
	for t in FX.twinkles:
		var a = sin(max(0, t.life) / 0.45 * PI)
		var sz: float = t.s * a
		c.draw_line(Vector2(t.x - sz, t.y), Vector2(t.x + sz, t.y), Color(1, 1, 1, 0.9 * a), 1.4 * u)
		c.draw_line(Vector2(t.x, t.y - sz), Vector2(t.x, t.y + sz), Color(1, 1, 1, 0.9 * a), 1.4 * u)
	if G.mode != "hub":
		for m in G.motes:
			c.draw_circle(Vector2(V.fx + m.x * V.fw, V.fy + m.y * V.fh), m.s * u, Color(1, 0.84, 0.63, 0.12 + 0.1 * sin(clock * 1.5 + m.ph)))
		var fl = 0.05 + 0.03 * sin(clock * 13) * sin(clock * 7.3)
		glow(V.fx - 12 * u, V.fy - 6 * u, 160 * u, Color(1, 0.745, 0.43, fl))
	c.draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)

# ---------------- capa 2: minero, carrito, partículas, monedas y pico ----------------
func _draw_mid() -> void:
	var V: Dictionary = G.V
	var u: float = V.u
	var clock: float = G.clock
	var FX: Dictionary = G.FX
	var T = G.T
	_sk = 1.0
	c.draw_set_transform(shake_off, 0, Vector2.ONE)
	if T and T.miner and G.mode == "mine":
		draw_miner(T.miner)
	if T and T.cart and G.mode == "mine":
		draw_cart(T.cart.x, G.cart_y(), T.cart)
	if T and G.mode == "mine":
		for m in T.get("moles", []):
			draw_mole(m.x, m.y, 1.5, m)
		if G.bd() == "estelar" and G.hasc("es_polvo"):
			var bw: float = V.fw * 0.5
			var bx0: float = V.fx + (V.fw - bw) / 2
			var by0: float = V.fy + V.fh - 12 * u
			var f: float = clamp(T.get("star", 0.0) / 100.0, 0, 1)
			c.draw_rect(Rect2(bx0 - 2 * u, by0 - 2 * u, bw + 4 * u, 10 * u), Color(0.04, 0.02, 0.08, 0.75))
			c.draw_rect(Rect2(bx0, by0, bw * f, 6 * u), Color(0.75, 0.55, 1.0, 0.9 if f < 0.95 else 0.6 + 0.4 * sin(clock * 12)))
			text(D.L("Energía estelar", "Star energy"), bx0 + bw / 2, by0 - 5 * u, 12 * u, Color("#d8b8ff"), 3, 0)
		var gm = T.get("gmole")
		if gm and gm.t > 0:
			gm.t -= get_process_delta_time()
			var k: float = clamp((1.4 - gm.t) / 0.25, 0, 1) * clamp(gm.t / 0.3, 0, 1)
			draw_mole(gm.x, gm.y, 3.2 * k, {"dig": 0.0, "sw": 0.0, "side": 1.0})
	for p in FX.parts:
		var col: Color = p.c
		col.a *= clamp(p.life * 2, 0, 1)
		if p.get("shard"):
			if p.img != "":
				var im = Art.tex(p.img)
				var s: float = p.s * 2.1
				var k: float = s / max(im.get_width(), im.get_height())
				tex_at(im, p.x, p.y - p.z, im.get_width() * k, im.get_height() * k, Color(1, 1, 1, col.a), p.rot * 0.4)
			else:
				var pts = PackedVector2Array()
				for i in 5:
					var a = i / 5.0 * TAU + p.rot
					pts.append(Vector2(p.x + cos(a) * p.s, p.y - p.z + sin(a) * p.s * 0.8))
				c.draw_colored_polygon(pts, col)
		elif p.get("conf"):
			c.draw_set_transform(Vector2(p.x, p.y) + shake_off, p.rot, Vector2.ONE)
			c.draw_rect(Rect2(-p.s, -p.s / 2, p.s * 2, p.s), col)
			c.draw_set_transform(shake_off, 0, Vector2.ONE)
		elif p.get("bubble"):
			c.draw_arc(Vector2(p.x, p.y - p.z), p.s, 0, TAU, 16, col, 1.5 * u)
		elif p.get("float"):
			c.draw_circle(Vector2(p.x, p.y - p.z), p.s, col)
		elif p.get("rock"):
			c.draw_colored_polygon(PackedVector2Array([Vector2(p.x, p.y - p.z - p.s), Vector2(p.x + p.s, p.y - p.z), Vector2(p.x - p.s * 0.6, p.y - p.z + p.s * 0.7)]), col)
		else:
			c.draw_rect(Rect2(p.x, p.y - p.z, p.s, p.s), col)
	var names = {"gold": "oro", "silver": "plata", "copper": "cobre"}
	for cn in FX.coins:
		if not cn.fly:
			ellipse(cn.x, cn.y + 3 * u, 6 * u, 2.5 * u, Color(0, 0, 0, 0.35))
		var y: float = cn.y - cn.z
		if cn.kind == "gem":
			var gc: Color = cn.col if cn.col else Color("#3fd58c")
			c.draw_colored_polygon(PackedVector2Array([Vector2(cn.x, y - 7 * u), Vector2(cn.x + 5.5 * u, y), Vector2(cn.x, y + 7 * u), Vector2(cn.x - 5.5 * u, y)]), gc)
			c.draw_rect(Rect2(cn.x - 1.5 * u, y - 4 * u, 2.5 * u, 2.5 * u), Color(1, 1, 1, 0.6))
		else:
			var cs = cos(cn.spin)
			var a: float = abs(cs)
			var f = 0 if a > 0.75 else (1 if a > 0.3 else 2)
			var im = Art.tex("mo_%s_%d" % [names.get(cn.kind, "plata"), f])
			if not im: im = Art.tex("mo_oro_0")
			var hh = 15 * u * (2.6 if cn.get("giant") else 1.0)
			var ww = hh * im.get_width() / im.get_height()
			tex_at(im, cn.x, y, ww, hh, Color.WHITE, 0, cs < 0 and f > 0)
	c.draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
	if G.mode == "mine" and T and T.event and T.event.id == "apagon":
		var lx: float = G.aim.x if G.aim.show else V.w / 2
		var ly: float = G.aim.y if G.aim.show else V.fy + V.fh / 2
		var R: float = T.event.v * u
		_darkness(lx, ly, R)
	if G.mode == "mine" and T and T.streak >= 16:
		var a: float = (0.5 if T.streak >= 40 else (0.38 if T.streak >= 24 else 0.26)) * (0.75 + 0.25 * sin(clock * 7))
		edge_glow(G.fever_col(), a, 46 * u)
	if G.mode == "mine" and T and T.overtime:
		edge_glow(Color(0.78, 0.12, 0.08), 0.35 + 0.2 * sin(clock * 9), 60 * u)
	if G.mode == "mine" and FX.gain and FX.gain.t > 0:
		var tg: Vector2 = G.ui.money_target() if G.ui else Vector2(V.w - 60, 30)
		var col = Color("#ffe08a")
		col.a = min(1, FX.gain.t * 2)
		# debajo de la barra de la factura, no encima de ella (antes se perdía detrás de la barra)
		var gy: float = (G.ui.hud_bottom() if G.ui else 60.0) + 12 * u
		text("+" + D.fmt(FX.gain.v), V.w - 16 - 62, gy, 17 * max(0.9, u * 0.9), col, 4)
	if G.mode == "mine" and G.aim.show and G.S:
		var st: float = G.swing_t
		var p: float = st / 0.3 if st < 0.3 else 1 - (st - 0.3) / 0.7
		var lift = 1 - p
		var s = u * 0.95
		var ax: float = G.aim.x
		var ay: float = G.aim.y
		if st < 0.35:
			c.draw_arc(Vector2(ax + 14 * u, ay + 30 * u), 62 * u, -2.3, -1.1, 20, Color(1, 0.94, 0.78, 0.4 * (1 - st / 0.35)), 9 * u, true)
		if T and T.streak >= 16 and randf() < 0.7:
			G.part({"x": ax + lift * 26 * u + D.rand(-8, 8) * u, "y": ay - lift * 40 * u, "z": 0.0, "vx": D.rand(-20, 20) * u, "vy": D.rand(-80, -30) * u, "vz": 0.0, "c": G.fever_col(), "life": 0.45, "s": D.rand(2, 4) * u, "float": true})
		ellipse(ax + 10 * u, ay + 10 * u, 34 * s, 10 * s, Color(0, 0, 0, 0.28), 0.2)
		draw_pickaxe(ax + lift * 26 * u, ay - lift * 40 * u, -0.65 + lift * 0.55, s, int(G.S.pick))
	for p in FX.sp:
		if not p.add:
			_draw_sp(p)
	c.draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)

func _darkness(lx: float, ly: float, R: float) -> void:
	var V: Dictionary = G.V
	var col = Color(0.02, 0.012, 0.008, 0.95)
	var g = _grad_dark()
	c.draw_texture_rect(g, Rect2(lx - R, ly - R, R * 2, R * 2), false)
	if ly - R > 0: c.draw_rect(Rect2(0, 0, V.w, ly - R), col)
	if ly + R < V.h: c.draw_rect(Rect2(0, ly + R, V.w, V.h - ly - R), col)
	c.draw_rect(Rect2(0, ly - R, max(0, lx - R), R * 2), col)
	c.draw_rect(Rect2(lx + R, ly - R, max(0, V.w - lx - R), R * 2), col)

var _gd: Texture2D
func _grad_dark() -> Texture2D:
	if not _gd:
		var t = _grad_tex(true, [Color(0.02, 0.012, 0.008, 0), Color(0.02, 0.012, 0.008, 0), Color(0.02, 0.012, 0.008, 0.95), Color(0.02, 0.012, 0.008, 0.95)], [0.0, 0.4, 0.99, 1.0])
		_gd = t
	return _gd

const PICK_DIAG = 117.0  # tamaño en pantalla (diagonal del dibujo) del pico inicial
var _pick_diag = {}
func draw_pickaxe(x: float, y: float, ang: float, s: float, pick: int) -> void:
	var ps = D.PICK_SPR.get(str(pick))
	if not ps: return
	var sp = Art.tex(ps[0])
	if not sp: return
	var W = sp.get_width()
	var H = sp.get_height()
	var jx: float = ps[1] * W
	var jy: float = ps[2] * H
	var dx: float = ps[3] * W - jx
	var dy: float = ps[4] * H - jy
	# todos los picos se ven del mismo tamaño que el inicial (Ricardo, 2026-12-04): se escala por el tamaño del dibujo
	if not _pick_diag.has(ps[0]):
		var r: Rect2i = sp.get_image().get_used_rect()
		_pick_diag[ps[0]] = Vector2(r.size).length()
	var k: float = PICK_DIAG * s / _pick_diag[ps[0]]
	# en canvas: rotate(ang + atan2(dx, dy)); los ejes de Godot son iguales
	c.draw_set_transform(Vector2(x, y), ang + atan2(dx, dy), Vector2(k, k))
	c.draw_texture_rect(sp, Rect2(-jx, -jy, W, H), false)
	c.draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)

func draw_miner(m: Dictionary) -> void:
	var u: float = G.V.u
	var y: float = m.y + sin(G.clock * 3) * 2 * u
	glow(m.x, y - 26 * u, 60 * u, Color(1, 0.9, 0.59, 0.45))
	ellipse(m.x, y + 24 * u, 14 * u, 4 * u, Color(0, 0, 0, 0.35))
	var sp = Art.tex(m.k)
	if not sp: sp = Art.tex("minero")
	if sp:
		var mh = 70 * u
		var mw = mh * sp.get_width() / sp.get_height()
		c.draw_texture_rect(sp, Rect2(m.x - mw / 2, y + 26 * u - mh, mw, mh), false)
	text(D.L("¡Ayuda!", "Help!"), m.x, y - 54 * u, 14 * max(0.9, u * 0.9), Color("#ffe27a"), 3)

func draw_cart(x: float, y: float, cart: Dictionary) -> void:
	var u: float = G.V.u
	var j: float = D.rand(-3, 3) * cart.shake if cart.shake else 0.0
	var w = 60 * u
	ellipse(x + j, y + 4 * u, w * 0.6, 6 * u, Color(0, 0, 0, 0.35))
	var sp = Art.tex("carrito")
	if sp:
		var cw = w * 1.35
		var chh = cw * sp.get_height() / sp.get_width()
		tex_at(sp, x + j, y + 6 * u - chh / 2, cw, chh, Color.WHITE, 0, true)
		if cart.hits < 2:
			text(D.L("¡Pégale!", "Hit it!"), x + j, y + 6 * u - chh - 8 * u, 13 * u, Color("#ffd27a"), 3)

func _draw_sp(p: Dictionary) -> void:
	var im = Art.tex(p.k)
	if not im: return
	var t: float = 1 - p.life / p.max
	var s: float = p.s * (0.55 + 0.45 * min(1, t * 4)) * (1 + t * p.grow)
	var k: float = s / max(im.get_width(), im.get_height())
	var col: Color = p.col if p.col != null else Color.WHITE
	col.a = min(1, (p.life / p.max) * 1.6)
	c.draw_set_transform(Vector2(p.x, p.y), p.rot, Vector2.ONE)
	c.draw_texture_rect(im, Rect2(-im.get_width() * k / 2, -im.get_height() * k / 2, im.get_width() * k, im.get_height() * k), false, col)
	c.draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)

# ---------------- capa 3 (suma de luz): efectos pintados ----------------
func _draw_add_fx() -> void:
	for p in G.FX.sp:
		if p.add:
			_draw_sp(p)

# ---------------- capa 4: calavera, textos, letrero, reliquia, legendaria y destello ----------------
func _draw_top() -> void:
	var V: Dictionary = G.V
	var u: float = V.u
	var FX: Dictionary = G.FX
	_sk = 0.0
	if FX.skull and FX.skull.life > 0 and G.mode == "mine" and Art.has("fx_calavera"):
		var k: Dictionary = FX.skull
		var t: float = 1.6 - k.life
		var im = Art.tex("fx_calavera")
		var s: float = u * 120 * (t / 0.25 * 1.2 if t < 0.25 else 1.2 - min(0.2, (t - 0.25) * 0.5))
		var hh = s * im.get_height() / im.get_width()
		c.draw_set_transform(Vector2(k.x + sin(t * 9) * 4 * u, k.y - t * 50 * u), sin(t * 6) * 0.08, Vector2.ONE)
		c.draw_texture_rect(im, Rect2(-s / 2, -hh, s, hh), false, Color(1, 1, 1, min(1, k.life * 1.5) * 0.95))
		c.draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
	var tmin: float = (G.ui.hud_bottom() if G.ui else 60.0)
	for t in FX.texts:
		var a: float = clamp(t.life * 2.5, 0, 1)
		var ps: float = 1 + t.pop if t.get("pop", 0) > 0 else 1.0
		var fs: float = t.size * ps * max(0.9, u * 0.9)
		if t.y < tmin + fs * 0.7: t.y = tmin + fs * 0.7  # que el dinero que sube no se meta debajo de la barra de arriba
		var col: Color = t.c
		col.a = a
		if not t.has("lines"):
			t.lines = null
			if font.get_string_size(t.t, HORIZONTAL_ALIGNMENT_LEFT, -1, int(fs)).x > V.w * 0.92:
				var mid: float = t.t.length() / 2.0
				var best = -1
				for i in t.t.length():
					if t.t[i] == " " and (best < 0 or abs(i - mid) < abs(best - mid)):
						best = i
				if best > 0:
					t.lines = [t.t.substr(0, best), t.t.substr(best + 1)]
		if t.lines:
			var lh = fs * 1.1
			for i in 2:
				text(t.lines[i], t.x, t.y + (i - 0.5) * lh, fs, col, 4)
		else:
			text(t.t, t.x, t.y, fs, col, 4)
	if FX.banner and FX.banner.life > 0 and G.mode == "mine":
		var b: Dictionary = FX.banner
		var sc: float = 1 + max(0, b.life - 1) * 2 if b.big else 1.0
		var a: float = min(1, b.life * 2.5)
		var fs: float = min(84 if b.big else 56, V.w / (6 if b.big else 8))
		var w = font.get_string_size(b.t, HORIZONTAL_ALIGNMENT_LEFT, -1, int(fs)).x
		var fit: float = min(1, V.w * 0.9 / max(1, w))
		c.draw_set_transform(Vector2(V.w / 2, V.fy + V.fh * 0.35), -0.06 if b.big else 0.0, Vector2(sc * fit, sc * fit))
		var col = Color("#ffb444") if b.big else Color("#f1e7d6")
		col.a = a
		text(b.t, 0, 0, fs, col, 8)
		if b.big:
			# brillo de arriba, como el degradado del original
			var asc = font.get_ascent(int(fs))
			c.draw_string(font, Vector2(-w / 2, (asc - font.get_descent(int(fs))) / 2), b.t, HORIZONTAL_ALIGNMENT_LEFT, -1, int(fs), Color(1, 0.83, 0.42, a * 0.55))
		c.draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
	if FX.relic and FX.relic.life > 0 and G.mode == "mine" and Art.has(FX.relic.k):
		var r: Dictionary = FX.relic
		var t: float = 2.4 - r.life
		var im = Art.tex(r.k)
		var sc: float = t / 0.35 * 1.15 if t < 0.35 else (1.15 - (t - 0.35) * 0.75 if t < 0.55 else 1.0)
		var a: float = min(1, r.life * 2)
		var s: float = min(V.w, V.h) * 0.15 * sc
		var cx: float = V.w / 2
		var cy: float = V.fy + V.fh * 0.13 + s * 0.1
		for i in 12:
			var ang = t * 0.8 + (i + 1) * PI / 6
			var d = Vector2(sin(ang), -cos(ang))
			var n = Vector2(d.y, -d.x)
			c.draw_colored_polygon(PackedVector2Array([Vector2(cx, cy), Vector2(cx, cy) + d * s * 0.95 + n * s * 0.12, Vector2(cx, cy) + d * s * 0.95 - n * s * 0.12]), Color(1, 0.84, 0.43, 0.16 * a))
		glow(cx, cy, s, Color(1, 0.886, 0.55, 0.45 * a))
		var k: float = s / max(im.get_width(), im.get_height())
		tex_at(im, cx, cy, im.get_width() * k, im.get_height() * k, Color(1, 1, 1, a), sin(t * 3) * 0.06)
	if FX.legCine and G.mode == "mine":
		draw_legend_cine(raw_dt)
	if FX.flash and FX.flash.a > 0:
		var fc: Color = FX.flash.c
		c.draw_rect(Rect2(0, 0, V.w, V.h), Color(fc.r, fc.g, fc.b, FX.flash.a * (0.25 if G.CFG.get("soft", false) else 1.0)))

const LEG_CINE := 4.6
func draw_legend_cine(raw: float) -> void:
	var FX: Dictionary = G.FX
	var F: Dictionary = FX.legCine
	var Lg = D.LEGENDS[F.i]
	var t0: float = F.t
	F.t += raw
	var t: float = F.t
	var V: Dictionary = G.V
	var u: float = V.u
	var cx: float = V.w / 2
	var cy: float = V.fy + V.fh * 0.42
	var R: float = min(V.w, V.fh) * 0.2
	var at = func(k: float) -> bool: return t0 < k and t >= k
	if at.call(0.6):
		var fs = [784, 988, 1175, 1568]
		for i in 4:
			Snd.later(i * 0.11, func(): Snd.tone(fs[i], 0.18, "triangle", 0.05))
	if at.call(2.0): Snd.tone(196, 0.5, "sawtooth", 0.03)
	if at.call(2.7):
		Snd.sfx("jackpot"); Snd.later(0.18, func(): Snd.sfx("jackpot"))
		FX.shake = 22.0
		FX.flash = {"c": Color.WHITE, "a": 0.9}
		var sh = []
		for i in 16:
			var a = i / 16.0 * 6.28 + D.rand(-0.15, 0.15)
			var spd = D.rand(0.6, 1.5) * R * 3
			sh.append({"x": cx, "y": cy, "vx": cos(a) * spd, "vy": sin(a) * spd, "rot": D.rand(0, 6), "vr": D.rand(-8, 8), "s": D.rand(0.12, 0.26) * R})
		F.shards = sh
	var dark: float = min(0.86, t * 1.6) * ((LEG_CINE - t) / 0.4 if t > LEG_CINE - 0.4 else 1.0)
	c.draw_rect(Rect2(0, 0, V.w, V.h), Color(0.024, 0.012, 0.04, max(0, dark)))
	var fl: float = min(1, t / 0.6)
	var ef = 1 - pow(1 - fl, 3)
	var x: float = F.x + (cx - F.x) * ef
	var y: float = F.y + (cy - F.y) * ef - sin(t * 2.2) * R * 0.05 * fl
	var r: float = F.r + (R - F.r) * ef
	var gc: Color = D.rgb(Lg.glow)
	var ra: float = min(1, t * 1.5) * (1.4 if t > 2.7 else 1.0)
	for i in 16:
		var ang = t * 0.6 + (i + 1) * PI / 8
		var d = Vector2(sin(ang), -cos(ang))
		var n = Vector2(d.y, -d.x)
		c.draw_colored_polygon(PackedVector2Array([Vector2(x, y), Vector2(x, y) + d * r * 4.5 * ra + n * r * 0.25, Vector2(x, y) + d * r * 4.5 * ra - n * r * 0.25]), Color(gc.r, gc.g, gc.b, 0.18 * ra))
	glow(x, y, r * 3, Color(gc.r, gc.g, gc.b, 0.6))
	if t < 2.7:
		var spin: float = (t - 0.6) / 1.4 * PI * 4 if (t > 0.6 and t < 2.0) else 0.0
		var cr: float = (t - 2.0) / 0.7 if t > 2.0 else 0.0
		var sh: float = cr * r * 0.08
		draw_leg_art(x + D.rand(-sh, sh), y + D.rand(-sh, sh), r * (1 + 0.06 * sin(t * 9) * (1 if t > 0.6 else 0)), Lg, G.clock, {"spin": spin, "dmg": cr, "flash": (cr - 0.8) * 5 if cr > 0.8 else 0.0})
		for i in 7:
			var a = t * 2 + i * 0.8976
			star4(x + cos(a) * r * 1.7, y + sin(a) * r * 1.2, r * 0.14 * (0.4 + 0.6 * abs(sin(t * 5 + i))), Color.WHITE)
	else:
		var k = t - 2.7
		if k < 1:
			c.draw_arc(Vector2(cx, cy), R * (1 + k * 4), 0, TAU, 48, Color(1, 1, 1, max(0, 1 - k)), max(0.5, 10 * u * (1 - k)), true)
		var fs_tex = Art.tex("legf_" + Lg.id)
		for s in (F.shards if F.shards else []):
			s.x += s.vx * raw; s.y += s.vy * raw; s.vx *= 0.97; s.vy *= 0.97; s.rot += s.vr * raw
			if fs_tex:
				var q: float = s.s * 2.4 / max(fs_tex.get_width(), fs_tex.get_height())
				tex_at(fs_tex, s.x, s.y, fs_tex.get_width() * q, fs_tex.get_height() * q, Color(1, 1, 1, max(0, 1 - k / 1.6)), s.rot)
		var rb: float = min(1, k / 0.5)
		var eb = 1 + sin(min(1, rb) * PI) * 0.25
		draw_leg_art(cx, cy, R * 0.78 * rb * eb, Lg, G.clock, {})
		for i in 9:
			var a = -t * 1.4 + i * 0.698
			star4(cx + cos(a) * R * (1.5 + k * 0.3), cy + sin(a) * R * 1.1, R * 0.1 * (0.4 + 0.6 * abs(sin(t * 6 + i))), Color.WHITE if i % 2 else Color(Lg.hex))
		var ta: float = min(1, k * 2.5)
		var ts: float = 1 + max(0, 0.4 - k) * 1.5
		var top: String = D.L("✦ ¡PIEDRA LEGENDARIA! ✦", "✦ LEGENDARY STONE! ✦") if F.first else D.L("✦ ¡OTRA LEGENDARIA! ✦", "✦ ANOTHER LEGENDARY! ✦")
		c.draw_set_transform(Vector2(cx, cy + R * 1.45), 0, Vector2(ts, ts))
		text(top, 0, -R * 0.42, min(30, V.w / 14), Color(1, 0.88, 0.54, ta), 5)
		var nfs: float = min(60, V.w / 8)
		var nw = font.get_string_size(Lg.n, HORIZONTAL_ALIGNMENT_LEFT, -1, int(nfs)).x
		var fit: float = min(1, V.w * 0.9 / max(1, nw))
		c.draw_set_transform(Vector2(cx, cy + R * 1.45), 0, Vector2(ts * fit, ts * fit))
		var hc = Color(Lg.hex)
		hc.a = ta
		text(Lg.n, 0, 0, nfs, hc, 8)
		c.draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
		text("+" + D.fmtS(F.val), cx, cy + R * 2.05, min(42, V.w / 10), Color(1, 0.81, 0.35, clamp((k - 0.4) * 2.5, 0, 1)), 6)
	if t >= LEG_CINE:
		FX.legCine = null
		if G.ui: G.ui.show_legend(Lg.id, F.val, F.first, true)


## agujero negro de la build Estelar
## cuadro de una animación pintada (art/<base>_00.png ...), de ida y vuelta para que no brinque
func fx_frame(base: String, n: int, fps: float, seed := 0.0) -> Texture2D:
	if not Art.has(base + "_00"): return null
	var t: int = int((G.clock + seed * 0.013) * fps) % (n * 2 - 2)
	if t >= n: t = n * 2 - 2 - t
	return Art.tex("%s_%02d" % [base, t])

func draw_hole(h: Dictionary) -> void:
	var u: float = G.V.u
	var a: float = clamp(h.life / 0.3, 0, 1) * clamp((h.max - h.life) / 0.25, 0, 1)
	var r: float = h.r * (0.85 + 0.15 * a)
	glow(h.x, h.y, r * 2.4, Color(0.55, 0.3, 1.0, 0.45 * a))
	if Art.has("fx_agujero_02"):
		# agujero negro pintado (arte de Ricardo). En vez de pasar los cuadros del video (que se reinicia),
		# el remolino gira sin parar; encima, de vez en cuando, brillan los rayos de otro cuadro.
		var rot: float = G.clock * 2.2 + h.x * 0.01
		var sq := Transform2D(0, Vector2(1, 0.62), 0, Vector2.ZERO)
		c.draw_set_transform_matrix(Transform2D(0, Vector2(h.x, h.y)) * sq * Transform2D(rot, Vector2.ZERO))
		c.draw_texture_rect(Art.tex("fx_agujero_02"), Rect2(-r * 1.25, -r * 1.25, r * 2.5, r * 2.5), false, Color(1, 1, 1, a))
		var zap: float = max(0.0, sin(G.clock * 1.7 + h.x)) ** 3
		if zap > 0.02 and Art.has("fx_agujero_07"):
			c.draw_set_transform_matrix(Transform2D(0, Vector2(h.x, h.y)) * sq * Transform2D(rot * 0.8 + 1.3, Vector2.ZERO))
			c.draw_texture_rect(Art.tex("fx_agujero_07"), Rect2(-r * 1.25, -r * 1.25, r * 2.5, r * 2.5), false, Color(1, 1, 1, a * zap * 0.7))
		c.draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
		if h.get("crunch"):
			ellipse_line(h.x, h.y, r * 1.2, r * 0.8, Color(1, 1, 1, 0.6 * a), 2 * u)
		return
	ellipse(h.x, h.y, r * 0.62, r * 0.42, Color(0.02, 0.0, 0.05, 0.92 * a))
	for i in 3:
		var rot: float = G.clock * (3.0 + i) + i * 2.1
		ellipse_line(h.x, h.y, r * (0.7 + 0.15 * i), r * (0.42 + 0.1 * i), Color(0.8, 0.6, 1.0, (0.7 - 0.18 * i) * a), (3 - i) * u, rot, rot + 4.2)
	if h.get("crunch"):
		ellipse_line(h.x, h.y, r * 1.2, r * 0.8, Color(1, 1, 1, 0.6 * a), 2 * u)

## topo dibujado (sin arte todavía): montículo, cuerpo café, nariz rosa y garras
## topo pintado (arte de Ricardo): parado, levanta el pico, golpea, regresa; bajo tierra = montoncito
func _draw_mole_art(x: float, y: float, u: float, m: Dictionary, dig: bool) -> void:
	ellipse(x, y + 2 * u, 15 * u, 5 * u, Color(0, 0, 0, 0.28))
	if dig:
		var tt = Art.tex("topo_tierra")
		var tw: float = 30 * u
		var th: float = tw * tt.get_height() / tt.get_width()
		c.draw_texture_rect(tt, Rect2(x - tw / 2, y + 3 * u - th, tw, th), false)
		return
	var hit: float = m.get("sw", 0.0) / 0.18
	var cd: float = m.get("cd", 1.0)
	var f := "topo_0"
	if hit > 0.5: f = "topo_2"
	elif hit > 0.0: f = "topo_3"
	elif cd > 0.0 and cd < 0.2: f = "topo_1"
	var t = Art.tex(f)
	var h: float = 52 * u  # el cuadro mide 460x400; los pies van en y=380, el cuerpo en x=200
	var w: float = h * 460.0 / 400.0
	var flip: float = -1.0 if m.get("side", 1.0) > 0 else 1.0  # el arte mira a la derecha
	c.draw_set_transform(Vector2(x, y + 3 * u), 0, Vector2(flip, 1))
	c.draw_texture_rect(t, Rect2(-w * 200.0 / 460.0, -h * 380.0 / 400.0, w, h), false, Color(1, 1, 1) if m.get("tmp", 0.0) <= 0 else Color(1.15, 1.05, 0.8))
	c.draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)

func draw_mole(x: float, y: float, k: float, m: Dictionary) -> void:
	if k <= 0.01: return
	var u: float = G.V.u * k
	var dig: bool = m.get("dig", 0.0) > 0
	if Art.has("topo_0"):
		_draw_mole_art(x, y, u, m, dig)
		return
	ellipse(x, y + 3 * u, 16 * u, 6 * u, Color("#4f3d30"))
	ellipse(x, y + 1 * u, 13 * u, 4.5 * u, Color("#6e5643"))
	if dig: return
	var side: float = m.get("side", 1.0)
	var hit: float = m.get("sw", 0.0) / 0.18
	var bx: float = x - side * hit * 5 * u
	var by: float = y - 9 * u - hit * 2 * u
	ellipse(bx, by, 9 * u, 10 * u, Color("#7a5236"))
	ellipse(bx - side * 3 * u, by + 2 * u, 5 * u, 6 * u, Color("#a87a55"))
	var nx: float = bx - side * 7.5 * u
	ellipse(nx, by - 1 * u, 2.6 * u, 2.2 * u, Color("#ff8fa8"))
	c.draw_circle(Vector2(bx - side * 3.5 * u, by - 5 * u), 1.4 * u, Color("#1a1210"))
	c.draw_circle(Vector2(bx + side * 0.5 * u, by - 5 * u), 1.4 * u, Color("#1a1210"))
	for i in 3:
		var cx: float = bx - side * (6 + hit * 4) * u
		var cy: float = by + (3 + i * 1.6) * u
		c.draw_line(Vector2(cx, cy), Vector2(cx - side * 3.5 * u, cy + 1 * u), Color("#f3e1b5"), 1.2 * u)
	if m.get("tmp", 0.0) > 0:
		ellipse(bx, by - 9 * u, 6 * u, 2 * u, Color("#e9b24a"))
