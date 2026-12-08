extends Control
## La historia del inicio: video pintado (video/intro.ogv, imágenes de Ricardo con zoom lento y música)
## con el texto de D.INTRO encima, en el idioma del jugador.

const VIDEO = "res://video/intro.ogv"
# versión vertical para el celular: los mismos cuadros con su propio encuadre, a pantalla completa
const VIDEO_TALL = "res://video/intro_vertical.ogv"
var VW = 1280.0
var VH = 720.0
var tall = false
var grad: TextureRect
# cuándo sale cada texto [entra, sale] en segundos del video (igual que el video de muestra)
const CAPS = [[0.6, 5.64], [6.14, 11.1], [11.6, 16.56], [17.06, 22.02], [22.52, 27.62], [27.92, 30.5]]
const FADE = 0.45

var done: Callable
var player: VideoStreamPlayer
var back: TextureRect
var cap: RichTextLabel
var skip: Button
var shade: ColorRect
var t = 0.0
var end = 0.0
# lo usa test_runner (antes se avanzaba escena por escena)
var chars = 0.0

const BLUR_SHADER = """
shader_type canvas_item;
uniform float r = 0.018;
void fragment() {
	vec4 c = vec4(0.0);
	for (int x = -3; x <= 3; x++) {
		for (int y = -3; y <= 3; y++) {
			c += texture(TEXTURE, UV + vec2(float(x), float(y)) * r);
		}
	}
	c /= 49.0;
	COLOR = vec4(c.rgb * 0.45, 1.0);
}
"""

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bg = ColorRect.new()
	bg.color = Color.BLACK
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	# fondo borroso con el mismo video, para llenar la pantalla del teléfono
	back = TextureRect.new()
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	back.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	back.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	var sh = Shader.new()
	sh.code = BLUR_SHADER
	var mat = ShaderMaterial.new()
	mat.shader = sh
	back.material = mat
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(back)
	player = VideoStreamPlayer.new()
	player.mouse_filter = Control.MOUSE_FILTER_IGNORE
	player.expand = true
	tall = size.y > size.x * 1.1 if size.x > 0 else get_viewport_rect().size.y > get_viewport_rect().size.x * 1.1
	if tall:
		VW = 720.0
		VH = 1280.0
	var st = load(VIDEO_TALL if tall else VIDEO)
	if st: player.stream = st
	player.volume_db = -80.0 if (G.muted or not G.CFG.get("music", true)) else 0.0
	add_child(player)
	player.finished.connect(func(): if end == 0: end = 0.01)
	# sombra abajo para que el texto se lea encima de la imagen
	grad = TextureRect.new()
	grad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var gt = GradientTexture2D.new()
	gt.fill_from = Vector2(0, 0)
	gt.fill_to = Vector2(0, 1)
	var gg = Gradient.new()
	gg.set_color(0, Color(0, 0, 0, 0))
	gg.set_color(1, Color(0, 0, 0, 0.8))
	gt.gradient = gg
	grad.texture = gt
	grad.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	grad.stretch_mode = TextureRect.STRETCH_SCALE
	add_child(grad)
	cap = RichTextLabel.new()
	cap.bbcode_enabled = true
	cap.fit_content = true
	cap.scroll_active = false
	cap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cap.add_theme_font_override("normal_font", Art.font(600))
	cap.add_theme_font_override("italics_font", get_parent().font_i if get_parent() and "font_i" in get_parent() else Art.font(500))
	cap.add_theme_color_override("default_color", Color("#f1e7d6"))
	cap.add_theme_constant_override("outline_size", 8)
	cap.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	add_child(cap)
	skip = Button.new()
	skip.text = D.L("Saltar ›", "Skip ›")
	skip.flat = true
	skip.focus_mode = Control.FOCUS_NONE
	skip.add_theme_font_override("font", Art.font(700))
	skip.add_theme_font_size_override("font_size", 17)
	skip.add_theme_color_override("font_color", Color("#d8c8ae"))
	skip.add_theme_constant_override("outline_size", 5)
	skip.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	skip.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	skip.offset_left = -100
	skip.offset_top = 46
	skip.offset_right = -14
	skip.offset_bottom = 80
	skip.pressed.connect(func(): next())
	shade = ColorRect.new()
	shade.color = Color(0, 0, 0, 1)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	add_child(skip)
	_layout()
	resized.connect(_layout)
	if player.stream:
		player.play()
	else:
		end = 0.01

func _layout() -> void:
	var W = size.x
	var H = size.y
	if W <= 0 or H <= 0: return
	# vertical: llena toda la pantalla; horizontal: el video entero
	var sc = max(W / VW, H / VH) if tall else min(W / VW, H / VH)
	var vw = VW * sc
	var vh = VH * sc
	var y = (H - vh) / 2
	player.position = Vector2((W - vw) / 2, y)
	player.size = Vector2(vw, vh)
	back.visible = not tall
	grad.visible = tall
	grad.position = Vector2(0, H * 0.62)
	grad.size = Vector2(W, H * 0.38)
	var fs = 21 if tall else int(max(20.0, vh * 0.042))
	for k in ["normal_font_size", "italics_font_size", "bold_font_size"]:
		cap.add_theme_font_size_override(k, fs)
	if tall:
		cap.position = Vector2(20, H - 150)
		cap.size = Vector2(W - 40, 0)
	else:
		cap.position = Vector2(W * 0.1, y + vh - fs * 3.6)
		cap.size = Vector2(W * 0.8, 0)

func next() -> void:
	if end == 0: end = 0.01

func _bb(s: String) -> String:
	return s.replace("<i>", "[i]").replace("</i>", "[/i]").replace("<b>", "[b]").replace("</b>", "[/b]")

func _process(dt: float) -> void:
	dt = min(dt, 0.05)
	t += dt
	var tex = player.get_video_texture()
	if tex and back.texture != tex: back.texture = tex
	var pos = player.stream_position if player.is_playing() else t
	# texto del momento
	var a = 0.0
	var idx = -1
	for k in CAPS.size():
		if pos >= CAPS[k][0] and pos < CAPS[k][1] and k < D.INTRO.size():
			idx = k
			a = min(1.0, (pos - CAPS[k][0]) / FADE, (CAPS[k][1] - pos) / FADE)
	if idx >= 0:
		var txt = "[center]" + _bb(D.INTRO[idx].t) + "[/center]"
		if cap.text != txt: cap.text = txt
		cap.modulate.a = clamp(a, 0.0, 1.0)
	else:
		cap.modulate.a = 0.0
	# fundido de entrada y de salida
	if end:
		end += dt
		shade.color.a = min(1.0, end / 0.8)
		player.volume_db = min(player.volume_db, linear_to_db(max(0.001, 1.0 - end / 0.8)))
		if end > 0.9:
			player.stop()
			G.META.intro = true
			G.save_meta()
			var d = done
			queue_free()
			if d: d.call()
			return
	else:
		shade.color.a = max(0.0, 1.0 - t / 0.6)
