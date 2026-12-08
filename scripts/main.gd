extends "res://scripts/hub.gd"
## Pantalla principal: arma todas las capas (mina, barra de arriba, superficie, portada,
## ventanas, avisos) y hace de puente entre el juego (G) y lo que se ve.

var hud: Control
var energy_box: VBoxContainer
var tube: ClipBar
var energy_txt: Label
var streak_txt: Label
var goal_row: HBoxContainer
var goal_ic: TextureRect
var goal_txt: Label
var hud_chip: RichTextLabel
var mkt_lbl: RichTextLabel
var _chip_lines := 1
var pill: Control
var pill_lbl: Label
var gbar_box: Control
var gbar: ClipBar
var glbl: Label
var hint: Label
var tools_row: HBoxContainer
var ot_box: PanelContainer
var tut_box: PanelContainer
var tut_lbl: RichTextLabel
var tut_timer = 0.0
var tut_is_hub = false
var toast_box: PanelContainer
var toast_timer = 0.0
var toast_q = []  # avisos en fila: se muestran de uno en uno
var title_root: Control
var title_box: VBoxContainer
var intro_v = null
var safe_top = 0.0
var safe_bot = 0.0
var _chip_cache = ""
var _goal_cache = ""
var _gb_t = 0.0

func _ready() -> void:
	G.ui = self
	_init_kit()
	Engine.max_fps = 30 if G.CFG.get("low", false) else 60
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bg = ColorRect.new()
	bg.color = Color("#0f0c0a")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	mv = load("res://scripts/mine_view.gd").new()
	add_child(mv)
	_build_hub()
	_build_title()
	_build_hud()
	_build_bits()
	_build_modal()
	_build_toast()
	flash_rect = ColorRect.new()
	flash_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flash_rect.visible = false
	add_child(flash_rect)
	resized.connect(_layout)
	_layout()
	Store.unlocked.connect(_on_full_unlocked)
	title_screen()
	if OS.get_environment("LP_TEST") != "":
		var tr = load("res://scripts/test_runner.gd").new()
		tr.ui = self
		add_child(tr)
	if OS.get_environment("LP_PROMO") != "":
		var pr = load("res://scripts/promo_runner.gd").new()
		pr.ui = self
		add_child(pr)

func _layout() -> void:
	var sa = DisplayServer.get_display_safe_area()
	var ws = DisplayServer.window_get_size()
	if ws.y > 0 and sa.size.y > 0:
		safe_top = max(0.0, sa.position.y * vh() / ws.y)
		safe_bot = max(0.0, (ws.y - sa.end.y) * vh() / ws.y)
	var W = vw()
	energy_box.position = Vector2(16, safe_top + 10)
	pill.position = Vector2(W - 16 - 124, safe_top + 10)
	gbar_box.position = Vector2(W - 16 - 124, safe_top + 10 + 38 + 6)
	hub_root.get_child(1).offset_top = safe_top + 58
	hub_root.get_child(1).offset_bottom = -safe_bot
	_fit_modal()
	_place_chip()
	_place_tut()
	tools_row.offset_bottom = -(safe_bot + 8)
	hint.offset_bottom = -(safe_bot + 52)
	if G.mode == "hub": render_hub()

func _place_chip() -> void:
	var W = vw()
	var left = 16.0 + (144.0 if energy_box.visible else 0.0)
	var right = W - 16 - 124
	hud_chip.size = Vector2(max(56, right - left), 60)
	if energy_box.visible:
		# en la mina: centrado entre el tubo de energía y el dinero
		hud_chip.position = Vector2(left, safe_top + 29 - 8.5 * _chip_lines - 1)
	else:
		hud_chip.position = Vector2(left, safe_top + 12)
	mkt_lbl.position = Vector2(8, safe_top + 94)
	mkt_lbl.size = Vector2(W - 16, 20)

## ¿cabe "Día 2 · Zona 1" en una línea entre el tubo y el dinero?
func _chip_narrow() -> bool:
	return energy_box.visible and vw() - 16 - 124 - 160 < 150

# ---------------- construcción ----------------
func _build_hud() -> void:
	hud = Control.new()
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(hud)
	energy_box = vbox(2)
	energy_box.custom_minimum_size = Vector2(152, 0)
	var lamp = img("ui_farol", 16, 34)
	tube = ClipBar.new()
	tube.tex = Art.tex("ui_tubo")
	tube.dim = tex_dim.get("ui_tubo")
	tube.custom_minimum_size = Vector2(120, 29)
	tube.mouse_filter = Control.MOUSE_FILTER_IGNORE
	energy_box.add_child(hbox(4, [lamp, tube], BoxContainer.ALIGNMENT_BEGIN))
	energy_txt = _hud_lbl(15, TEXT)
	energy_box.add_child(energy_txt)
	streak_txt = _hud_lbl(14, GOLD)
	energy_box.add_child(streak_txt)
	goal_ic = img("ic_reto", 18)
	goal_txt = _hud_lbl(14, MUTED)
	goal_txt.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	goal_txt.custom_minimum_size.x = 130
	goal_txt.autowrap_mode = TextServer.AUTOWRAP_OFF
	goal_row = hbox(4, [goal_ic, goal_txt], BoxContainer.ALIGNMENT_BEGIN)
	energy_box.add_child(goal_row)
	hud.add_child(energy_box)
	hud_chip = rich("", 15, MUTED, true, TEXT)
	hud_chip.fit_content = false
	hud_chip.add_theme_constant_override("outline_size", 4)
	hud_chip.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.7))
	hud_chip.add_theme_constant_override("line_separation", -2)
	hud.add_child(hud_chip)
	mkt_lbl = rich("", 13, TEXT, true, TEXT)
	mkt_lbl.add_theme_constant_override("outline_size", 4)
	mkt_lbl.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	mkt_lbl.visible = false
	hud.add_child(mkt_lbl)
	pill = Control.new()
	pill.size = Vector2(124, 38)
	pill.pivot_offset = Vector2(62, 19)
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pb = img("ui_contador", 124, 38)
	pb.stretch_mode = TextureRect.STRETCH_SCALE
	pb.size = Vector2(124, 38)
	pill.add_child(pb)
	pill_lbl = lbl("$0", 19, Color("#ffe6a8"), 800, HORIZONTAL_ALIGNMENT_CENTER, false)
	pill_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	pill_lbl.position = Vector2(38, 0)
	pill_lbl.size = Vector2(80, 38)
	pill_lbl.add_theme_constant_override("outline_size", 4)
	pill_lbl.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.7))
	pill.add_child(pill_lbl)
	hud.add_child(pill)
	gbar_box = Control.new()
	gbar_box.size = Vector2(124, 20)
	gbar_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gbar = ClipBar.new()
	gbar.tex = Art.tex("ui_riel")
	gbar.dim = tex_dim.get("ui_riel")
	gbar.size = Vector2(124, 124 * 85 / 520.0)
	gbar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gbar_box.add_child(gbar)
	glbl = _hud_lbl(13, TEXT)
	glbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	glbl.position = Vector2(-14, 22)
	glbl.size = Vector2(152, 16)
	glbl.autowrap_mode = TextServer.AUTOWRAP_OFF
	gbar_box.add_child(glbl)
	hud.add_child(gbar_box)

func _hud_lbl(fs: int, col: Color) -> Label:
	var l = lbl("", fs, col, 700, HORIZONTAL_ALIGNMENT_LEFT, false)
	l.add_theme_constant_override("outline_size", 4)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.75))
	return l

func _build_bits() -> void:
	hint = lbl(L("Toca las rocas para picarlas. Mantén presionado para picar seguido. Cuidado con las rocas verdes: tienen gas.", "Tap the rocks to hit them. Hold down to keep swinging. Watch out for green rocks: they hold gas."), 15, MUTED, 600)
	hint.add_theme_constant_override("outline_size", 4)
	hint.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	hint.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	hint.offset_left = 16
	hint.offset_right = -16
	hint.offset_top = -100
	hint.grow_vertical = Control.GROW_DIRECTION_BEGIN
	hint.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	hint.visible = false
	add_child(hint)
	tools_row = hbox(8)
	tools_row.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	tools_row.grow_horizontal = Control.GROW_DIRECTION_BOTH
	tools_row.grow_vertical = Control.GROW_DIRECTION_BEGIN
	tools_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tools_row.visible = false
	add_child(tools_row)
	ot_box = PanelContainer.new()
	var ots = flat(Color(0.078, 0.047, 0.03, 0.94), Color("#b8322c"), 12, 16, 2)
	ots.shadow_color = Color(0.72, 0.2, 0.17, 0.5)
	ots.shadow_size = 18
	ot_box.add_theme_stylebox_override("panel", ots)
	ot_box.visible = false
	add_child(ot_box)
	tut_box = PanelContainer.new()
	var ts = StyleBoxTexture.new()
	ts.texture = Art.tex("ui_burbuja")
	ts.content_margin_left = 20
	ts.content_margin_right = 20
	ts.content_margin_top = 14
	ts.content_margin_bottom = 30
	tut_box.add_theme_stylebox_override("panel", ts)
	tut_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tut_lbl = rich("", 17, Color("#3a240f"), true, Color("#9a3b0c"))
	tut_box.add_child(tut_lbl)
	tut_box.visible = false
	add_child(tut_box)

func _build_hub() -> void:
	hub_root = Control.new()
	hub_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hub_root.visible = false
	add_child(hub_root)
	var g = Gradient.new()
	g.colors = PackedColorArray([Color("#3a2a1e"), Color("#1a120d"), Color("#0f0c0a")])
	g.offsets = PackedFloat32Array([0, 0.7, 1])
	var gt = GradientTexture2D.new()
	gt.gradient = g
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.4)
	gt.fill_to = Vector2(1.1, 0.9)
	var bgr = TextureRect.new()
	bgr.texture = gt
	bgr.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bgr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bgr.stretch_mode = TextureRect.STRETCH_SCALE
	bgr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hub_root.add_child(bgr)
	var col = VBoxContainer.new()
	col.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	col.add_theme_constant_override("separation", 0)
	hub_root.add_child(col)
	hub_scroll = ScrollContainer.new()
	hub_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	hub_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	hub_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var cc = CenterContainer.new()
	cc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cc.use_top_left = false
	hub_body = vbox(14)
	cc.add_child(hub_body)
	hub_scroll.add_child(cc)
	col.add_child(hub_scroll)
	# pie: solo el botón de Continuar (Menú principal y Ajustes se fueron al botón "Más")
	var foot = hbox(12, [], BoxContainer.ALIGNMENT_CENTER)
	var fm = MarginContainer.new()
	fm.add_theme_constant_override("margin_left", 16)
	fm.add_theme_constant_override("margin_right", 16)
	fm.add_theme_constant_override("margin_top", 6)
	fm.add_theme_constant_override("margin_bottom", 6)
	fm.add_child(foot)
	var cb = btn(L("Continuar", "Continue"), "p", _cont, 20)
	cb.custom_minimum_size.x = 220
	foot.add_child(cb)
	col.add_child(fm)
	hub_foot = foot
	# barra de botones con imagen, abajo, a la mano del pulgar
	var bar_bg = PanelContainer.new()
	var bst = flat(Color("#1d130c"), Color("#5a3d22"), 0, 0)
	bst.border_width_left = 0; bst.border_width_right = 0; bst.border_width_bottom = 0
	bst.border_width_top = 2
	bst.content_margin_left = 4; bst.content_margin_right = 4; bst.content_margin_top = 4; bst.content_margin_bottom = 4
	bar_bg.add_theme_stylebox_override("panel", bst)
	tabs_row = HBoxContainer.new()
	tabs_row.add_theme_constant_override("separation", 0)
	tabs_row.alignment = BoxContainer.ALIGNMENT_CENTER
	bar_bg.add_child(tabs_row)
	col.add_child(bar_bg)

var hub_foot: HBoxContainer

func _build_title() -> void:
	title_root = Control.new()
	title_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	title_root.visible = false
	add_child(title_root)
	var dim = ColorRect.new()
	dim.color = Color(0.06, 0.047, 0.04, 0.55)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_root.add_child(dim)
	var sc = ScrollContainer.new()
	sc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	title_root.add_child(sc)
	var cc = CenterContainer.new()
	cc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.add_child(cc)
	title_box = vbox(12)
	cc.add_child(title_box)
	sc.resized.connect(func(): cc.custom_minimum_size = sc.size)

func _build_modal() -> void:
	modal_root = Control.new()
	modal_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	modal_root.mouse_filter = Control.MOUSE_FILTER_STOP
	modal_root.visible = false
	add_child(modal_root)
	var dim = ColorRect.new()
	dim.color = Color(0.03, 0.024, 0.02, 0.94)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	modal_root.add_child(dim)
	modal_scroll = ScrollContainer.new()
	modal_scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	modal_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	modal_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	modal_root.add_child(modal_scroll)
	var m = MarginContainer.new()
	m.add_theme_constant_override("margin_top", 20)
	m.add_theme_constant_override("margin_bottom", 20)
	modal_scroll.add_child(m)
	modal_center = CenterContainer.new()
	m.add_child(modal_center)
	modal_box = vbox(14)
	modal_center.add_child(modal_box)

func _build_toast() -> void:
	toast_box = PanelContainer.new()
	toast_box.add_theme_stylebox_override("panel", flat(Color("#2b1d14"), GOLD, 8, 12))
	toast_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toast_box.visible = false
	add_child(toast_box)

# ---------------- cada cuadro ----------------
func _process(dt: float) -> void:
	if toast_timer > 0:
		toast_timer -= dt
		if toast_timer <= 0:
			toast_box.visible = false
			if toast_q.size():
				var nx = toast_q.pop_front()
				_toast_now(nx[0], nx[1])
	if tut_timer > 0:
		tut_timer -= dt
		if tut_timer <= 0:
			if tut_is_hub or not (G.T and G.T.get("tut")):
				tut_box.visible = false
	if G.mode != "mine" and hud.visible:
		update_hud()
	if gbar_box.visible and G.S:
		_gb_t += dt
		if G.S.money >= G.S.bill.amount:
			gbar.tint = Color(1, 1, 1).lerp(Color(1.4, 1.4, 1.1), 0.5 + 0.5 * sin(_gb_t * 6))
		elif G.S.bill.daysLeft <= 1:
			gbar.tint = Color(1, 0.45, 0.4).lerp(Color(1.3, 0.55, 0.5), 0.5 + 0.5 * sin(_gb_t * 8))
		else:
			gbar.tint = Color.WHITE
		gbar.queue_redraw()

# ---------------- barra de arriba ----------------
func update_hud() -> void:
	var S = G.S
	var T = G.T
	hud.visible = G.mode != "title" and G.mode != "intro"
	pill_lbl.text = D.fmtS(S.money if S else 0)
	var show = G.mode == "mine" and T != null
	if energy_box.visible != show:
		energy_box.visible = show
		_place_chip()
	if show:
		var f = clamp(T.energy / T.st.energyMax, 0.0, 1.0)
		tube.cut = 0.0 if f >= 1 else (80 - 62 * f) / 100.0
		tube.queue_redraw()
		if T.overtime:
			energy_txt.text = L("Sobretiempo · riesgo %d%%", "Overtime · risk %d%%") % round((0.03 + 0.012 * T.otSwings) * 100)
			energy_txt.add_theme_color_override("font_color", SOFT_RED)
		else:
			energy_txt.text = L("Energía: %d/%d · extra %d/%d", "Energy: %d/%d · extra %d/%d") % [floor(T.energy), T.st.energyMax, T.regen, T.regenCap]
			energy_txt.add_theme_color_override("font_color", TEXT)
		var bits = []
		if T.streak >= 8: bits.append(L("Racha %d · dinero x%s", "Streak %d · money x%s") % [T.streak, str(snapped(G.streak_mult(), 0.01))])
		if T.armed: bits.append(L("Dinamita lista", "Dynamite ready"))
		if T.glowT > 0: bits.append(L("Veta brillante %d s", "Glowing vein %d s") % ceil(T.glowT))
		if T.magnetT > 0: bits.append(L("Imán %d s", "Magnet %d s") % ceil(T.magnetT))
		streak_txt.text = " · ".join(bits)
		streak_txt.visible = bits.size() > 0
		var gt = ""
		if S.get("ch"):
			gt = L("Reto: ", "Challenge: ") + D.challenge_t(S.ch.id, S.ch.n) + " (" + D.challenge_prog(S.ch.id) + ")"
		if gt != _goal_cache:
			_goal_cache = gt
			goal_txt.text = gt
			goal_row.visible = gt != ""
			var rk = "rt_" + S.ch.id if S.get("ch") else ""
			goal_ic.texture = Art.tex(rk) if Art.has(rk) else Art.tex("ic_reto")
	var html = ""
	if S and G.mode != "title":
		var b = S.bill
		var due = ("[color=#ff7a6b]" + L("vence hoy", "due today") + "[/color]") if b.daysLeft <= 0 else (L("vence en %d %s", "due in %d %s") % [b.daysLeft, L("día", "day") if b.daysLeft == 1 else L("días", "days")])
		var head = "%s%s [b]%d[/b] · %s [b]%d[/b]" % [ii("ic_cal", 16), L("Día", "Day"), S.day, L("Zona", "Zone"), G.zone_idx() + 1]
		if G.mode == "mine":
			html = head
			if _chip_narrow():
				html = "%s [b]%d[/b]\n%s [b]%d[/b]" % [L("Día", "Day"), S.day, L("Zona", "Zone"), G.zone_idx() + 1]
			var mk = ""
			if S.get("market"):
				var mu = T.st.marketUp if T else 2
				mk = "[center]%s %s[color=#7ee08f][b]%s ×%s[/b][/color]   %s[color=#ff8a7a][b]%s ×½[/b][/color][/center]" % [L("Precios de hoy:", "Today's prices:"), ii("ic_sube", 14), D.ORES[int(S.market.up)].n, str(snapped(mu, 0.1)), ii("ic_baja", 14), D.ORES[int(S.market.down)].n]
			if mkt_lbl.text != mk:
				mkt_lbl.text = mk
			mkt_lbl.visible = mk != ""
		else:
			html = head + "\n%s [b]%s[/b] · %s" % [L("Factura", "Bill"), D.fmtS(b.amount), due]
	if G.mode != "mine" and mkt_lbl.visible: mkt_lbl.visible = false
	if html != _chip_cache:
		_chip_cache = html
		_chip_lines = html.count("\n") + 1
		_place_chip()
		hud_chip.text = "[center]" + html2bb(html, TEXT) + "[/center]"
	if S and G.mode == "mine":
		gbar_box.visible = true
		var c = S.bill.amount
		var full = S.money >= c
		var last = not full and S.bill.daysLeft <= 1
		var f = min(1.0, S.money / c)
		gbar.cut = 0.0 if f >= 1 else (93 - 72 * f) / 100.0
		var dl = L("hoy", "today") if S.bill.daysLeft <= 0 else "%d d" % S.bill.daysLeft
		var l = L("¡Ya alcanza!", "Enough!") if full else ((L("¡Hoy! Faltan %s", "Today! %s to go") % D.fmtS(c - S.money)) if last else "%s / %s · %s" % [D.fmtS(S.money), D.fmtS(c), dl])
		if glbl.text != l: glbl.text = l
		glbl.add_theme_color_override("font_color", Color("#ffb4a8") if last else (Color("#9dffb8") if full else TEXT))
		if T and full and not T.get("billReady", false):
			T.billReady = true
			G.banner(L("¡Ya alcanza!", "Enough!"), 1.6, true)
			G.confetti(50)
			Snd.sfx("jackpot")
	else:
		gbar_box.visible = false

func bump_pill() -> void:
	pill.scale = Vector2(1.12, 1.12)
	pill.modulate = Color(1.3, 1.2, 1.0)
	var tw = pill.create_tween().set_parallel(true)
	tw.tween_property(pill, "scale", Vector2.ONE, 0.12)
	tw.tween_property(pill, "modulate", Color.WHITE, 0.2)

func money_target() -> Vector2:
	return pill.position + Vector2(24, 19)

func hud_bottom() -> float:
	return safe_top + (114 if mkt_lbl and mkt_lbl.visible else 92)

func hide_hint() -> void:
	hint.visible = false

func tools_visible() -> bool:
	return tools_row.visible

# ---------------- herramientas ----------------
func render_tools() -> void:
	clear(tools_row)
	var T = G.T
	if not T or G.mode != "mine":
		tools_row.visible = false
		return
	var list = D.TOOLS.filter(func(t): return G.S.tools.get(t.id, 0) > 0 or T.used.get(t.id, false))
	tools_row.visible = list.size() > 0
	for t in list:
		var on = (t.id == "dinamita" and T.armed) or (t.id == "iman" and T.magnetT > 0) or (t.id == "canario" and T.canary)
		var n = G.S.tools.get(t.id, 0)
		var b = Button.new()
		b.text = str(n)
		b.focus_mode = Control.FOCUS_NONE
		b.icon = Art.tex("tool_" + t.id) if Art.has("tool_" + t.id) else Art.icon(t.icon)
		b.expand_icon = false
		b.add_theme_constant_override("icon_max_width", 30)
		b.add_theme_font_override("font", Art.font(800))
		b.add_theme_font_size_override("font_size", 17)
		for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
			b.add_theme_color_override(c, TEXT)
		var st = flat(Color(0.157, 0.118, 0.094, 0.92), GOLD if on else LINE, 999, 8)
		st.content_margin_top = 3
		st.content_margin_bottom = 3
		if on:
			st.shadow_color = Color(0.91, 0.7, 0.29, 0.6)
			st.shadow_size = 8
		for s in ["normal", "hover", "pressed", "focus", "hover_pressed", "disabled"]:
			b.add_theme_stylebox_override(s, st)
		b.disabled = T.used.get(t.id, false) or n <= 0
		if b.disabled: b.modulate.a = 0.4
		b.pressed.connect(func(): G.use_tool(t.id))
		tools_row.add_child(b)

# ---------------- sobretiempo ----------------
func show_ot() -> void:
	clear(ot_box)
	var v = vbox(10)
	v.add_child(lbl(L("Se acabó tu energía", "You're out of energy"), 24, SOFT_RED, 800))
	v.add_child(rich(L("Puedes seguir picando: cada roca paga <b>50% más</b>, pero en cualquier golpe puede venir un <b>derrumbe</b> y pierdes 40% de lo que ganaste hoy.", "You can keep digging: every rock pays <b>50% more</b>, but any swing can bring a <b>cave-in</b> and you lose 40% of what you earned today."), 16, TEXT))
	v.add_child(center_btns([btn(L("Salir con %s", "Leave with %s") % D.fmt(G.T.loot), "s", func(): G.ot_exit(), 16), btn(L("Arriesgarme", "Risk it"), "d", func(): G.ot_go(), 16)]))
	ot_box.add_child(v)
	var w = min(330, vw() - 32)
	ot_box.custom_minimum_size = Vector2(w, 0)
	ot_box.visible = true
	await get_tree().process_frame
	ot_box.size = Vector2(w, 0)
	ot_box.position = (get_viewport_rect().size - ot_box.size) / 2

func show_ot_mini() -> void:
	clear(ot_box)
	ot_box.add_child(btn(L("Salir con lo que llevo", "Leave with what I have"), "s", func(): G.ot_exit(), 16))
	ot_box.custom_minimum_size = Vector2.ZERO
	ot_box.visible = true
	await get_tree().process_frame
	ot_box.size = Vector2.ZERO
	ot_box.position = Vector2((vw() - ot_box.size.x) / 2, vh() - safe_bot - 54 - ot_box.size.y)

func hide_ot() -> void:
	ot_box.visible = false

# ---------------- globito del tutorial ----------------
func _tut(html: String, hub_mode: bool) -> void:
	tut_is_hub = hub_mode
	tut_lbl.text = "[center]" + html2bb(html, Color("#9a3b0c")) + "[/center]"
	tut_box.visible = true
	_place_tut()
	call_deferred("_place_tut")
	get_tree().process_frame.connect(_place_tut, CONNECT_ONE_SHOT)
	tut_box.pivot_offset = Vector2(tut_box.size.x / 2, 0)
	tut_box.scale = Vector2(0.85, 0.85)
	tut_box.modulate.a = 0
	var tw = tut_box.create_tween().set_parallel(true)
	tw.tween_property(tut_box, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(tut_box, "modulate:a", 1.0, 0.15)

func _place_tut() -> void:
	if not tut_box or not tut_box.visible: return
	var w = min(360, vw() - 32)
	tut_box.custom_minimum_size = Vector2(w, 0)
	tut_lbl.custom_minimum_size = Vector2(w - 40, 0)
	tut_lbl.size = Vector2(w - 40, 0)
	tut_box.size = Vector2(w, 0)
	var h = tut_box.get_combined_minimum_size().y
	tut_box.size = Vector2(w, h)
	var y = safe_top + 112
	if tut_is_hub:
		# encima del botón Continuar y de la barra de abajo
		var fy = hub_foot.get_parent().global_position.y if hub_foot and hub_foot.get_parent().size.y > 0 else vh() - safe_bot - 130
		y = fy - h - 6
	tut_box.position = Vector2((vw() - w) / 2, y)

func show_tut(html: String) -> void:
	hint.visible = false
	tut_timer = 0
	_tut(html, false)

func show_tip(html: String) -> void:
	if G.promo: return
	_tut(html, false)
	tut_timer = 5.5

func hub_tut(html: String) -> void:
	_tut(html, true)
	tut_timer = 7.0

func hide_tut_mine() -> void:
	tut_box.visible = false

# ---------------- avisos ----------------
func toast(t: String, k := "") -> void:
	if G.promo: return
	if toast_box.visible and toast_timer > 0:
		if toast_q.size() < 4: toast_q.append([t, k])
		return
	_toast_now(t, k)

func _toast_now(t: String, k: String) -> void:
	clear(toast_box)
	var has_pen = k != "" and Art.has(k)
	var tw_ = Art.font(700).get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
	var w = min(vw() - 32, tw_ + 28 + (50 if has_pen else 0))
	var l = lbl(t, 17, GOLD, 700)
	l.custom_minimum_size.x = w - 24 - (50 if has_pen else 0)
	if has_pen:
		var pen = Control.new()
		pen.custom_minimum_size = Vector2(40, 60)
		pen.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pen.add_child(img("ui_banderin", 40, 60))
		var ic = img(k, 30)
		ic.position = Vector2(5, 6)
		pen.add_child(ic)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		toast_box.add_child(hbox(10, [pen, l], BoxContainer.ALIGNMENT_BEGIN))
		toast_box.pivot_offset = Vector2(w / 2, 0)
		toast_box.scale = Vector2(0.6, 0.6)
		toast_box.create_tween().tween_property(toast_box, "scale", Vector2.ONE, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	else:
		toast_box.scale = Vector2.ONE
		toast_box.add_child(l)
	toast_box.custom_minimum_size = Vector2(w, 0)
	toast_box.size = Vector2(w, 0)
	toast_box.size = Vector2(w, toast_box.get_combined_minimum_size().y)
	var ty = safe_top + 74
	# si el globito del tutorial está arriba, el aviso va debajo de él para no encimarse
	if tut_box.visible and not tut_is_hub and G.mode == "mine":
		ty = tut_box.position.y + tut_box.size.y + 8
	toast_box.position = Vector2((vw() - w) / 2, ty)
	toast_box.visible = true
	toast_timer = 2.8
	Snd.sfx("pay")

# ---------------- flujo ----------------
func on_start_turn() -> void:
	hide_ot()
	hub_root.visible = false
	title_root.visible = false
	hide_modal()
	tut_box.visible = false
	hint.visible = G.S.day <= 2 and not G.promo
	render_tools()
	update_hud()

func open_hub(t := "") -> void:
	if t != "": tab = t
	if not tut_is_hub: tut_box.visible = false
	G.ensure_save()
	G.mode = "hub"
	hide_modal()
	hub_root.visible = true
	title_root.visible = false
	hint.visible = false
	tools_row.visible = false
	hide_ot()
	render_hub()
	update_hud()
	G.save()
	if not G.META.get("tutHub", false) and G.S.day >= 2:
		G.META.tutHub = true
		G.save_meta()
		hub_tut(L("Esta es tu <b>factura</b>. Cuando te alcance, págala. Toca <b>Continuar</b> para volver a la mina.", "This is your <b>bill</b>. When you have enough, pay it. Tap <b>Continue</b> to go back down."))

func _cont() -> void:
	if G.gamble_busy(): return
	if demo_over(): return
	var S = G.S
	if S.bill.daysLeft <= 0:
		if S.money >= S.bill.amount:
			tab = "facturas"
			render_hub()
			if bill_note and is_instance_valid(bill_note):
				bill_note.text = "[center][color=#ff7a6b]" + L("Esta factura vence hoy. Págala para poder bajar a la mina.", "This bill is due today. Pay it to go back down the mine.") + "[/color][/center]"
			return
		show_modal([h2(L("La factura vence hoy", "The bill is due today")), note(L("No te alcanza para pagar %s. Si sigues, %s se cobra con la mina.", "You can't afford %s. If you go on, %s takes the mine.") % [D.fmt(S.bill.amount), S.bill.from]),
			center_btns([btn(L("Volver", "Back"), "s", func(): hide_modal(); render_hub()), btn(L("Aceptar el embargo", "Accept the seizure"), "d", game_over)])], 460)
		return
	G.gamble = null
	G.save()
	tut_box.visible = false
	G.start_turn()

func new_run(ch := "") -> void:
	G.new_game(ch if ch != "" else "tomas")
	G.clear_save()
	title_root.visible = false
	hide_modal()
	G.start_turn()

func menu_new() -> void:
	if D.CHARS.any(func(c): return c.has("ok") and G.META.chars.get(c.id, false)):
		show_char_select()
	elif not G.META.get("intro", false):
		play_intro(func(): new_run())
	else:
		new_run()

func play_intro(done: Callable) -> void:
	title_root.visible = false
	hide_modal()
	hud.visible = false
	G.mode = "intro"
	intro_v = load("res://scripts/intro_view.gd").new()
	intro_v.done = done
	add_child(intro_v)
	move_child(intro_v, get_child_count() - 1)

var _logo_taps := 0
func title_screen() -> void:
	G.mode = "title"
	G.T = null
	G.S = null
	hide_modal()
	hub_root.visible = false
	hint.visible = false
	tools_row.visible = false
	tut_box.visible = false
	hide_ot()
	G.aim.show = false
	mv.reset_demo()
	clear(title_box)
	var sv = G.load_save()
	var w = min(520, vw() - 32)
	title_box.custom_minimum_size = Vector2(w, 0)
	var hero_k = G.char_key(sv.get("char") if sv else G.last_char)
	if not Art.has(hero_k): hero_k = "minero"
	var hero = img(hero_k, 160, min(220, vh() * 0.26))
	title_box.add_child(hero)
	var logo = lbl("LUCKY PICKAXE", 62 if vw() < 420 else 80, TEXT, 800)
	logo.add_theme_constant_override("outline_size", 0)
	logo.add_theme_constant_override("shadow_offset_y", 4)
	logo.add_theme_color_override("font_shadow_color", Color.BLACK)
	logo.add_theme_constant_override("line_spacing", -10)
	if D.DEMO and D.PLAY:
		# acceso para los revisores de Google Play: 7 toques al título desbloquean el juego completo
		logo.mouse_filter = Control.MOUSE_FILTER_STOP
		logo.gui_input.connect(func(ev):
			if (ev is InputEventMouseButton or ev is InputEventScreenTouch) and ev.pressed:
				_logo_taps += 1
				if _logo_taps >= 7:
					_logo_taps = 0
					Store._unlock())
	title_box.add_child(logo)
	var stamp_l = lbl(L("LAS DEUDAS SE PAGAN", "DEBTS GET PAID"), 30, Color("#d0392f"), 800, HORIZONTAL_ALIGNMENT_CENTER, false)
	var stamp = panel(stamp_l, flat(Color(0, 0, 0, 0), Color("#d0392f"), 2, 10, 5))
	var sw = Control.new()
	sw.custom_minimum_size = Vector2(0, 56)
	sw.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sw.add_child(stamp)
	title_box.add_child(sw)
	sw.resized.connect(func():
		var ms = stamp.get_combined_minimum_size()
		stamp.size = ms
		stamp.position = Vector2((sw.size.x - ms.x) / 2, (sw.size.y - ms.y) / 2)
		stamp.pivot_offset = ms / 2
		stamp.rotation = -0.05)
	title_box.add_child(rich(L("Heredaste la mina del abuelo y todas sus deudas. Pica las rocas, junta lo que sueltan y paga cada factura antes de que venza, o te embargan la mina.", "You inherited grandpa's mine and all of his debts. Break the rocks, collect what they drop and pay every bill before it's due, or they seize the mine."), 19, TEXT))
	var row = hbox(10)
	if sv:
		row.add_child(btn(L("Continuar · día %d", "Continue · day %d") % sv.day, "p", func():
			G.S = G.load_save()
			title_root.visible = false
			open_hub("facturas")
			demo_over(), 18))
	row.add_child(btn(L("Nueva partida", "New game"), "s" if sv else "p", menu_new, 18))
	title_box.add_child(row)
	if D.DEMO:
		title_box.add_child(lbl(L("Versión demo: juega hasta la factura %d", "Demo version: play up to bill %d") % D.DEMO_BILLS, 17, GOLD, 700))
		if D.PLAY:
			title_box.add_child(center_btns([link(L("Desbloquear el juego completo", "Unlock the full game"), func(): show_demo_end(), GOLD, 17)]))
	var langb = btn(L("English", "Español"), "s", func(): switch_lang(), 17)
	langb.icon = Art.tex("ic_lang")
	langb.add_theme_constant_override("icon_max_width", 22)
	title_box.add_child(center_btns([btn("%s · %s" % [L("Tienda de la abuela", "Grandma's shop"), D.fmt(G.META.get("ah", 0))], "s", func(): show_cofre(false), 17), langb]))
	title_box.add_child(center_btns([link(L("Ajustes", "Settings"), func(): show_cfg(), MUTED, 17, "ic_ajustes"), link(L("Ver la historia", "Watch the story"), func(): play_intro(title_screen), MUTED, 17)]))
	if G.best:
		title_box.add_child(lbl(L("Récord: %d %s", "Record: %d %s") % [G.best, L("factura pagada", "bill paid") if G.best == 1 else L("facturas pagadas", "bills paid")], 16, MUTED, 600))
	title_root.visible = true
	update_hud()

func switch_lang() -> void:
	D.load_lang("en" if D.lang == "es" else "es")
	D.save_lang()
	_rebuild_static()
	hide_modal()
	if G.mode == "hub":
		G.save()
		render_hub()
	elif G.mode == "title":
		title_screen()

## los textos fijos (pie de la superficie, pista) se arman otra vez en el idioma nuevo
func _rebuild_static() -> void:
	hint.text = L("Toca las rocas para picarlas. Mantén presionado para picar seguido. Cuidado con las rocas verdes: tienen gas.", "Tap the rocks to hit them. Hold down to keep swinging. Watch out for green rocks: they hold gas.")
	hub_foot.get_child(0).text = L("Continuar", "Continue")
	_chip_cache = "-"
	_goal_cache = "-"

# ---------------- sistema ----------------
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if intro_v and is_instance_valid(intro_v):
			intro_v.end = 0.01
		elif modal_open():
			pass
		elif G.mode == "hub":
			G.save()
			title_screen()
		elif G.mode == "title":
			get_tree().quit()
	elif what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_CLOSE_REQUEST:
		if G.S and G.mode == "hub": G.save()
		G.save_meta()
