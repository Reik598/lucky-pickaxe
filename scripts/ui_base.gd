extends Control
## Piezas de interfaz: botones con el arte de madera, textos, paneles e imágenes.

const GOLD = Color("#e9b24a")
const GOLD_DIM = Color("#9c7230")
const TEXT = Color("#f1e7d6")
const MUTED = Color("#a8977f")
const GREEN = Color("#4caf6a")
const RED = Color("#b8322c")
const SOFT_RED = Color("#ff7a6b")
const LINE = Color("#5a4330")
const PANEL = Color("#1b130d")
const INK = Color("#2a1d14")

var sb = {}               # estilos
var tex_dim = {}          # copias apagadas (tubo y riel vacíos)
var font_i: FontVariation
var font_bi: FontVariation

func L(es: String, en: String) -> String:
	return D.L(es, en)

func _init_kit() -> void:
	font_i = FontVariation.new()
	font_i.base_font = Art.font(500)
	font_i.variation_transform = Transform2D(Vector2(1, 0), Vector2(0.2, 1), Vector2.ZERO)
	font_bi = FontVariation.new()
	font_bi.base_font = Art.font(700)
	font_bi.variation_transform = Transform2D(Vector2(1, 0), Vector2(0.2, 1), Vector2.ZERO)
	for k in ["p", "s", "d"]:
		var t = _scaled("ui_btn_" + k, 1.0 / 3.0)
		for st in ["", "_p", "_x"]:
			var b = StyleBoxTexture.new()
			b.texture = t
			b.texture_margin_left = 9
			b.texture_margin_right = 9
			b.texture_margin_top = 13
			b.texture_margin_bottom = 13
			b.content_margin_left = 14
			b.content_margin_right = 14
			b.content_margin_top = 5
			b.content_margin_bottom = 7
			if st == "_p": b.modulate_color = Color(0.85, 0.85, 0.85)
			if st == "_x": b.modulate_color = Color(1, 1, 1, 0.45)
			sb["btn_" + k + st] = b
	sb.empty = StyleBoxEmpty.new()
	for k in ["ui_tubo", "ui_riel"]:
		tex_dim[k] = _dimmed(k)

func _scaled(k: String, f: float) -> Texture2D:
	var src: Texture2D = Art.tex(k)
	if not src: return null
	var img: Image = src.get_image()
	if img.is_compressed(): img.decompress()
	img.resize(max(1, int(img.get_width() * f)), max(1, int(img.get_height() * f)), Image.INTERPOLATE_LANCZOS)
	return ImageTexture.create_from_image(img)

## gris y oscuro, como el filtro grayscale(.8) brightness(.4) del original
func _dimmed(k: String) -> Texture2D:
	var src: Texture2D = Art.tex(k)
	if not src: return null
	var img: Image = src.get_image()
	if img.is_compressed(): img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	for y in img.get_height():
		for x in img.get_width():
			var c = img.get_pixel(x, y)
			var l = c.r * 0.3 + c.g * 0.59 + c.b * 0.11
			img.set_pixel(x, y, Color(lerp(c.r, l, 0.82) * 0.4, lerp(c.g, l, 0.82) * 0.4, lerp(c.b, l, 0.82) * 0.4, c.a))
	return ImageTexture.create_from_image(img)

# ---------------- piezas ----------------
func flat(bg: Color, border := Color(0, 0, 0, 0), radius := 8, pad := 12, bw := 1) -> StyleBoxFlat:
	var s = StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(bw if border.a > 0 else 0)
	s.set_corner_radius_all(radius)
	s.content_margin_left = pad
	s.content_margin_right = pad
	s.content_margin_top = pad * 0.75
	s.content_margin_bottom = pad * 0.75
	return s

func btn(text: String, kind := "s", cb = null, fs := 18, enabled := true) -> Button:
	var b = Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_filter = Control.MOUSE_FILTER_PASS
	for st in ["normal", "hover", "focus", "hover_pressed"]:
		b.add_theme_stylebox_override(st, sb["btn_" + kind])
	b.add_theme_stylebox_override("pressed", sb["btn_" + kind + "_p"])
	b.add_theme_stylebox_override("disabled", sb["btn_" + kind + "_x"])
	var col = {"p": Color("#2a1708"), "s": Color("#f4cf7a"), "d": Color("#fff1dc")}[kind]
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(c, col)
	b.add_theme_color_override("font_disabled_color", Color(col, 0.55))
	if kind != "p":
		b.add_theme_constant_override("outline_size", 3)
		b.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.6))
	b.add_theme_font_override("font", Art.font(800))
	b.add_theme_font_size_override("font_size", fs)
	b.disabled = not enabled
	if cb:
		b.pressed.connect(cb)
	return b

func link(text: String, cb = null, col := TEXT, fs := 17, icon_k := "") -> Button:
	var b = Button.new()
	b.text = text
	b.flat = true
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_filter = Control.MOUSE_FILTER_PASS
	for st in ["normal", "hover", "pressed", "focus", "hover_pressed"]:
		b.add_theme_stylebox_override(st, sb.empty)
	for c in ["font_color", "font_hover_color", "font_focus_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(c, col)
	b.add_theme_color_override("font_pressed_color", col.darkened(0.25))
	b.add_theme_font_override("font", Art.font(700))
	b.add_theme_font_size_override("font_size", fs)
	if icon_k != "" and Art.has(icon_k):
		b.icon = Art.tex(icon_k)
		b.expand_icon = false
		b.add_theme_constant_override("icon_max_width", 24)
	if cb:
		b.pressed.connect(cb)
	return b

func lbl(text: String, fs := 17, col := TEXT, w := 600, align := HORIZONTAL_ALIGNMENT_CENTER, wrap := true) -> Label:
	var l = Label.new()
	l.text = text
	l.horizontal_alignment = align
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_override("font", Art.font(w))
	l.add_theme_font_size_override("font_size", fs)
	l.add_theme_color_override("font_color", col)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

func h2(text: String, col := GOLD, fs := 30) -> Label:
	var l = lbl(text, fs, col, 800)
	l.add_theme_constant_override("outline_size", 4)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.5))
	return l

func note(html: String, col := MUTED, fs := 16, bcol = null) -> RichTextLabel:
	return rich(html, fs, col, true, bcol)

static func html2bb(s: String, bcol = null) -> String:
	s = s.replace("<br>", "\n").replace("&nbsp;", " ")
	s = s.replace("<b>", "[b]").replace("</b>", "[/b]").replace("<i>", "[i]").replace("</i>", "[/i]")
	var re = RegEx.new()
	re.compile("<[^>]+>")
	s = re.sub(s, "", true)
	if bcol is Color:
		s = s.replace("[b]", "[b][color=#%s]" % bcol.to_html(false)).replace("[/b]", "[/color][/b]")
	return s

func rich(html: String, fs := 17, col := TEXT, center := true, bcol = null) -> RichTextLabel:
	var r = RichTextLabel.new()
	r.bbcode_enabled = true
	r.fit_content = true
	r.scroll_active = false
	r.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.add_theme_font_override("normal_font", Art.font(600))
	r.add_theme_font_override("bold_font", Art.font(800))
	r.add_theme_font_override("italics_font", font_i)
	r.add_theme_font_override("bold_italics_font", font_bi)
	for k in ["normal_font_size", "bold_font_size", "italics_font_size", "bold_italics_font_size"]:
		r.add_theme_font_size_override(k, fs)
	r.add_theme_color_override("default_color", col)
	r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var t = html2bb(html, bcol)
	r.text = "[center]" + t + "[/center]" if center else t
	return r

func img(k: String, w: float, h := -1.0) -> TextureRect:
	var t = TextureRect.new()
	t.texture = Art.tex(k) if Art.has(k) else Art.icon(k)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.custom_minimum_size = Vector2(w, w if h < 0 else h)
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t

func vbox(sep := 12, kids := []) -> VBoxContainer:
	var v = VBoxContainer.new()
	v.add_theme_constant_override("separation", sep)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for k in kids:
		if k: v.add_child(k)
	return v

func hbox(sep := 10, kids := [], align := BoxContainer.ALIGNMENT_CENTER) -> HBoxContainer:
	var h = HBoxContainer.new()
	h.add_theme_constant_override("separation", sep)
	h.alignment = align
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for k in kids:
		if k: h.add_child(k)
	return h

func panel(child: Control, style: StyleBox) -> PanelContainer:
	var p = PanelContainer.new()
	p.add_theme_stylebox_override("panel", style)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if child: p.add_child(child)
	return p

## caja oscura con borde (la .info del original): texto a la izquierda, botón a la derecha
func info(title: String, desc: String, right: Control = null, left: Control = null, accent = null) -> PanelContainer:
	var t = vbox(2)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var tl = rich("[b]" + title + "[/b]", 18, accent if accent is Color else TEXT, false)
	t.add_child(tl)
	if desc != "":
		t.add_child(rich(desc, 15, MUTED, false))
	if right: right.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if left: left.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var row = hbox(12, [left, t, right])
	row.alignment = BoxContainer.ALIGNMENT_BEGIN
	return panel(row, flat(PANEL, LINE, 8, 12))

## caja que se toca: el contenido define el tamaño y un botón invisible encima recibe el toque
func tap_panel(content: Control, style: StyleBox, cb: Callable, pressed_style: StyleBox = null) -> PanelContainer:
	var p = PanelContainer.new()
	p.add_theme_stylebox_override("panel", style)
	p.mouse_filter = Control.MOUSE_FILTER_PASS
	p.add_child(content)
	var b = Button.new()
	b.flat = true
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_filter = Control.MOUSE_FILTER_PASS
	for st in ["normal", "hover", "pressed", "focus", "hover_pressed", "disabled"]:
		b.add_theme_stylebox_override(st, sb.empty)
	b.pressed.connect(cb)
	if pressed_style:
		b.button_down.connect(func(): p.add_theme_stylebox_override("panel", pressed_style))
		b.button_up.connect(func(): p.add_theme_stylebox_override("panel", style))
	p.add_child(b)
	return p

func spacer(h: float) -> Control:
	var c = Control.new()
	c.custom_minimum_size = Vector2(0, h)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c

func clear(n: Node) -> void:
	for ch in n.get_children():
		n.remove_child(ch)
		ch.queue_free()

## barra que se llena recortando el arte (tubo de energía y riel de la factura)
class ClipBar extends Control:
	var tex: Texture2D
	var dim: Texture2D
	var cut = 0.0
	var tint = Color.WHITE
	func _draw() -> void:
		if not tex: return
		var r = Rect2(Vector2.ZERO, size)
		if dim: draw_texture_rect(dim, r, false)
		var f = 1.0 - cut
		if f <= 0: return
		var ts = tex.get_size()
		draw_texture_rect_region(tex, Rect2(0, 0, size.x * f, size.y), Rect2(0, 0, ts.x * f, ts.y), tint)

## imagen dibujada con un _draw (para piezas con brillo o silueta)
class Pic extends Control:
	var tex: Texture2D
	var mod = Color.WHITE
	var glow_c = Color(0, 0, 0, 0)
	func _draw() -> void:
		if not tex: return
		var ts = tex.get_size()
		var k = min(size.x / ts.x, size.y / ts.y)
		var w = ts * k
		var r = Rect2((size - w) / 2, w)
		draw_texture_rect(tex, r, false, mod)
