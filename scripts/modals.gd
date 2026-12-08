extends "res://scripts/ui_base.gd"
## Ventanas que salen encima de todo: resumen del día, cartas, caminos, factura pagada,
## bancarrota, tienda de la abuela, ajustes, piedras legendarias.

var mv                      # la mina (mine_view.gd)
var modal_root: Control
var modal_scroll: ScrollContainer
var modal_center: CenterContainer
var modal_box: VBoxContainer
var modal_w = 560.0
var card_lock = false
var shop_tab = "cartas"
var leg_cur = {}            # piedra legendaria que se está mostrando
var flash_rect: ColorRect

const RAR_COL = {"": "#9fb0c8", "r1": "#4fa3ff", "r2": "#b46cff", "r3": "#ffd34d"}
const RAR_FRAME = {"": "ui_marco", "r1": "ui_marco_rara", "r2": "ui_marco_epi", "r3": "ui_marco_leg"}

# --- funciones que pone main.gd ---
func open_hub(_t := "") -> void: pass
func title_screen() -> void: pass
func render_hub() -> void: pass
func new_run(_ch := "") -> void: pass
func toast(_t: String, _k := "") -> void: pass
func hide_ot() -> void: pass
func hide_tut_mine() -> void: pass
func render_tools() -> void: pass

func ii(k: String, s := 18) -> String:
	if not Art.has(k):
		return ""
	return "[img=%dx%d]%s[/img]" % [s, s, Art.keys[k]]

func vw() -> float:
	return get_viewport_rect().size.x

func vh() -> float:
	return get_viewport_rect().size.y

# ---------------- ventana ----------------
func show_modal(kids: Array, maxw := 560.0) -> void:
	clear(modal_box)
	modal_w = maxw
	_fit_modal()
	for k in kids:
		if k: modal_box.add_child(k)
	modal_root.visible = true
	modal_scroll.scroll_vertical = 0
	modal_box.modulate.a = 0
	modal_box.scale = Vector2(0.96, 0.96)
	var tw = create_tween().set_parallel(true)
	tw.tween_property(modal_box, "modulate:a", 1.0, 0.18)
	tw.tween_property(modal_box, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_settle_modal()

## los textos largos se miden altísimos el primer cuadro; se vuelve a acomodar unos cuadros después
func _settle_modal() -> void:
	for i in 3:
		await get_tree().process_frame
		if not modal_root.visible: return
		modal_center.reset_size()
		modal_center.get_parent().reset_size()

func hide_modal() -> void:
	modal_root.visible = false
	clear(modal_box)

func modal_open() -> bool:
	return modal_root.visible

func _fit_modal() -> void:
	if not modal_root: return
	var w = min(modal_w, vw() - 32)
	modal_box.custom_minimum_size = Vector2(w, 0)
	modal_box.pivot_offset = Vector2(w / 2, 100)
	modal_center.custom_minimum_size = Vector2(vw(), vh() - 40)

func lflash() -> void:
	flash_rect.visible = true
	flash_rect.color = Color(1, 1, 1, 0.85)
	var tw = create_tween()
	tw.tween_property(flash_rect, "color:a", 0.0, 0.9)
	tw.tween_callback(func(): flash_rect.visible = false)

func center_btns(kids: Array) -> HBoxContainer:
	var h = hbox(10, kids)
	return h

## retrato redondo de quien cobra o encarga
func avatar(k: String, s := 56) -> Control:
	var holder = Panel.new()
	holder.custom_minimum_size = Vector2(s, s)
	holder.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	holder.add_theme_stylebox_override("panel", flat(Color("#3a2a1e"), Color(0, 0, 0, 0), s / 2, 0))
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var t = img(k, s - 2, s - 4)
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	t.position = Vector2(1, 4)
	t.size = Vector2(s - 2, s - 4)
	holder.add_child(t)
	var ring = Panel.new()
	var rs = flat(Color(0, 0, 0, 0), GOLD_DIM, s / 2, 0, 2)
	ring.add_theme_stylebox_override("panel", rs)
	ring.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var wrap = Control.new()
	wrap.custom_minimum_size = Vector2(s, s)
	wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wrap.add_child(holder)
	wrap.add_child(ring)
	return wrap

func quote_box(cr: Dictionary, text: String) -> Control:
	var r = rich("[b][color=#e9b24a]%s:[/color][/b] [i]“%s”[/i]" % [cr.who, text], 17, TEXT, false)
	r.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var row = hbox(10, [avatar(G.ac_key(cr), 60), r], BoxContainer.ALIGNMENT_BEGIN)
	var p = panel(row, flat(PANEL, LINE, 10, 10))
	return p

func summary_box(rows: Array, total = null) -> Control:
	var v = vbox(6)
	for r in rows:
		if r == null: continue
		var a = rich(r[0], 18, MUTED, false)
		var b = rich("[right][b]%s[/b][/right]" % r[1], 18, r[2] if r.size() > 2 else TEXT, false)
		b.size_flags_horizontal = Control.SIZE_SHRINK_END
		b.custom_minimum_size.x = 120
		v.add_child(hbox(10, [a, b], BoxContainer.ALIGNMENT_BEGIN))
	if total:
		var sep = HSeparator.new()
		sep.add_theme_color_override("color", LINE)
		v.add_child(sep)
		var a = lbl(total[0], 22, GOLD, 800, HORIZONTAL_ALIGNMENT_LEFT)
		a.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var b = lbl(total[1], 22, GOLD, 800, HORIZONTAL_ALIGNMENT_RIGHT, false)
		v.add_child(hbox(10, [a, b], BoxContainer.ALIGNMENT_BEGIN))
	return panel(v, flat(Color(0.078, 0.055, 0.04, 0.85), LINE, 8, 16))

func jnote(html: String) -> Control:
	# papel roto del abuelo (sin garabatos). El texto va en la parte lisa, lejos de las orillas,
	# y los márgenes crecen con el ancho del papel para que nunca se salga.
	var st = StyleBoxTexture.new()
	st.texture = Art.tex("ui_nota")
	var p = PanelContainer.new()
	p.add_theme_stylebox_override("panel", st)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m = MarginContainer.new()
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(m)
	var r = rich(html, 15, Color("#24160a"), false, Color("#7a1f08"))
	r.add_theme_font_override("normal_font", Art.mono(false))
	r.add_theme_font_override("bold_font", Art.mono(true))
	for k in ["normal_font_size", "bold_font_size", "italics_font_size", "bold_italics_font_size"]:
		r.add_theme_font_size_override(k, 14)
	r.custom_minimum_size.x = 160
	m.add_child(r)
	var fit = func():
		var w: float = max(200.0, p.size.x)
		m.add_theme_constant_override("margin_left", int(w * 0.17))
		m.add_theme_constant_override("margin_right", int(w * 0.15))
		m.add_theme_constant_override("margin_top", int(w * 0.15))
		m.add_theme_constant_override("margin_bottom", int(w * 0.16))
	p.resized.connect(fit)
	fit.call()
	return p

func pstamp() -> Control:
	var c = Control.new()
	c.custom_minimum_size = Vector2(0, 54)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var t = img("ui_sello_ok", 170, 54)
	t.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	t.position = Vector2(-85, -27)
	t.pivot_offset = Vector2(85, 27)
	t.rotation = -0.08
	c.add_child(t)
	var l = lbl(L("PAGADA", "PAID"), 26, Color("#e8ffe8"), 800)
	l.add_theme_constant_override("outline_size", 3)
	l.add_theme_color_override("font_outline_color", Color("#0c2a14"))
	l.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.rotation = -0.08
	c.add_child(l)
	c.resized.connect(func(): l.pivot_offset = c.size / 2)
	t.scale = Vector2(2.2, 2.2)
	t.modulate.a = 0
	var tw = c.create_tween().set_parallel(true)
	tw.tween_property(t, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).set_delay(0.15)
	tw.tween_property(t, "modulate:a", 1.0, 0.2).set_delay(0.15)
	return c

func ok_btn(text := "", cb = null) -> Control:
	var b = btn(text if text != "" else L("Seguir", "Continue"), "p", cb if cb else func(): hide_modal(); render_hub())
	return center_btns([b])

# ---------------- resumen del día ----------------
func after_turn() -> void:
	hide_ot()
	hide_tut_mine()
	render_tools()
	if G.T.get("wonNow", false):
		show_ending()
	elif G.T.get("bossWon"):
		show_boss_win(G.T.bossWon)
	else:
		show_summary()

func show_summary() -> void:
	var sm = G.summary
	var rows = [
		[L("Precisión", "Accuracy"), "%d%%" % sm.acc],
		[L("Rocas rotas", "Rocks broken"), str(sm.broken)],
		[L("Mejor racha", "Best streak"), str(sm.streak)],
		["Jackpots", str(sm.jackpots)],
		[L("Rocas arcoíris", "Rainbow rocks"), str(sm.rainbows)] if sm.rainbows else null,
		[L("Rocas doradas", "Golden rocks"), str(sm.golden)] if sm.golden else null,
		[L("Temblores", "Quakes"), str(sm.quakes)] if sm.quakes else null,
		[L("Botín", "Loot"), D.fmt(sm.loot)],
		[L("Interés", "Interest"), D.fmt(sm.interest)] if sm.interest else null,
	]
	if sm.ch:
		rows.append([L("Reto: ", "Challenge: ") + sm.ch.t, ("+" + D.fmt(sm.chReward)) if sm.ch.ok else "No", GREEN if sm.ch.ok else SOFT_RED])
	if sm.caved:
		rows.append([L("Derrumbe", "Cave-in"), "-" + D.fmt(sm.caved), SOFT_RED])
	elif sm.ot:
		rows.append([L("Sobretiempo", "Overtime"), L("%d golpes sin derrumbe", "%d swings, no cave-in") % sm.ot, GREEN])
	if sm.found and sm.found.size():
		var arts = ""
		for it in sm.found: arts += ii(G.col_art(it), 22)
		rows.append([L("Encontraste", "You found"), arts + " " + ", ".join(sm.found)])
	var kids = [h2(L("Fin del día %d", "End of day %d") % (G.S.day - 1)), summary_box(rows, [L("Ganancia del día", "Day's earnings"), D.fmt(sm.loot + sm.interest + sm.chReward)])]
	if sm.note != null:
		kids.append(jnote("[b]%s[/b] %s" % [L("Nota del abuelo:", "Grandpa's note:"), D.NOTES[int(sm.note)]]))
	kids.append(ok_btn(L("Continuar", "Continue"), show_cards))
	show_modal(kids, 460)

# ---------------- cartas ----------------
func show_cards() -> void:
	G.roll_cards()
	if G.offer.is_empty():
		if G.need_path(): show_paths()
		else: open_hub("facturas")
		return
	var first = not G.S.get("build")
	var kids = [h2(L("Escoge tu build", "Pick your build") if first else L("Elige una carta", "Pick a card"))]
	if first:
		kids.append(note(L("Decide tu estilo para toda la partida.", "Sets your style for the whole run."), TEXT))
	else:
		var b = D.build_by_id(G.S.build)
		var have = G.build_pool().filter(func(c): return G.S.cards.get(c.id, 0) > 0).size()
		kids.append(rich("[center][color=%s]%s%s · %s[/color][/center]" % [b.col, ii(b.ic, 20), b.n, L("%d de %d cartas", "%d of %d cards") % [have, G.build_pool().size()]], 15, TEXT))
	if not first and not G.META.get("tutCards", false):
		kids.append(note(L("Cada carta te mejora por el resto de la partida. ¡Entre más rara, más fuerte!", "Each card upgrades you for the rest of the run. The rarer, the stronger!")))
	var cw = floor((min(600, vw() - 32) - 16) / 3.0)
	if G.offer.size() > 3: cw = min(cw, floor((vh() - 260) / 2.0 / (1.62 if first else 1.8)))
	var holders = []
	var row = null
	for i in G.offer.size():
		if i % 3 == 0:
			if row and first: kids.append(spacer(6))
			row = hbox(8)
			kids.append(row)
		var h = _card(G.offer[i], i, cw, first)
		holders.append(h)
		row.add_child(h)
	show_modal(kids, 600)
	card_lock = true
	for i in holders.size():
		var c = G.offer[i]
		var h = holders[i]
		Snd.later(0.35 + i * 0.3, func(): _flip(h))
		Snd.later(0.35 + i * 0.3 + 0.3, func():
			var l = c.r.l
			if l >= 5:
				Snd.sfx("jackpot"); lflash(); G.buzz(120)
			elif l >= 3:
				var fs = [523, 784, 1047]
				for k in 3: Snd.later(k * 0.07, func(): Snd.tone(fs[k], 0.25, "triangle", 0.06))
			elif l >= 2: Snd.tone(880, 0.2, "triangle", 0.05)
			else: Snd.tone(420, 0.08, "triangle", 0.04)
			if i == holders.size() - 1: card_lock = false)

func _flip(h: Control) -> void:
	if not is_instance_valid(h): return
	h.pivot_offset = h.size / 2
	var tw = h.create_tween()
	tw.tween_property(h, "scale:x", 0.0, 0.15)
	tw.tween_callback(func(): h.get_child(0).visible = true; h.get_child(1).visible = false)
	tw.tween_property(h, "scale:x", 1.0, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _card(c: Dictionary, i: int, cw: float, compact := false) -> Control:
	var bd = D.build_by_id(c.build) if compact and c.get("build") else null
	var cls: String = c.r.cls
	var rc = Color(RAR_COL[cls])
	var fp = G.path_of_card(c.id)
	if fp and not fp.get("build", false): fp = null  # los caminos viejos ya no se muestran en las cartas básicas
	var fs = ""
	if fp:
		fs = "mine" if G.has_path(fp.id) else ("sealed" if G.S.get("sealed", []).has(fp.id) else "")
	var pc = Color(fp.col) if fp else rc
	var hh = cw * (1.62 if bd else 1.8)
	var holder = Button.new()
	holder.custom_minimum_size = Vector2(cw, hh)
	holder.focus_mode = Control.FOCUS_NONE
	holder.flat = true
	for st in ["normal", "hover", "pressed", "focus", "hover_pressed", "disabled"]:
		holder.add_theme_stylebox_override(st, sb.empty)
	holder.pressed.connect(func(): _pick_card(i, holder))
	# cara de enfrente
	var front_st = flat(Color("#161a25"), rc, 12, 6, 2 if cls != "" else 1)
	if cls == "r3":
		front_st.bg_color = Color("#221f17")
		front_st.shadow_color = Color(rc, 0.6)
		front_st.shadow_size = 10
	elif cls != "":
		front_st.shadow_color = Color(rc, 0.4)
		front_st.shadow_size = 6
	var v = vbox(3)
	var rar = lbl("" if bd else c.r.n.to_upper(), 10, rc, 800, HORIZONTAL_ALIGNMENT_LEFT, false)
	rar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var top = hbox(2, [rar], BoxContainer.ALIGNMENT_BEGIN)
	if fp:
		var fam = img("ui_candado2" if fs == "sealed" else fp.get("ic", "cm_" + fp.id), 18)
		if fs == "sealed": fam.modulate = Color(0.6, 0.6, 0.6)
		top.add_child(fam)
	v.add_child(top)
	var art = Control.new()
	art.custom_minimum_size = Vector2(0, cw * 0.78)
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fr = img(RAR_FRAME[cls], cw * 0.78)
	fr.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	fr.position = Vector2(-cw * 0.39, -cw * 0.39)
	var ca = img("cd_" + c.id if Art.has("cd_" + c.id) else c.icon, cw * 0.4)
	ca.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	ca.position = Vector2(-cw * 0.2, -cw * 0.2)
	art.add_child(ca)
	art.add_child(fr)
	v.add_child(art)
	if bd:
		# escoger build: solo el nombre de la build y una línea corta
		v.add_child(lbl(bd.n, 17 if cw > 100 else 15, Color(bd.col), 800))
		var bdl = rich("[center]%s[/center]" % bd.d, 13 if cw > 100 else 12, Color("#cdd4e2"), true, rc)
		bdl.size_flags_vertical = Control.SIZE_EXPAND_FILL
		v.add_child(bdl)
	var nm = lbl(c.n, 15 if cw > 100 else 13, Color.WHITE, 800)
	if not bd: v.add_child(nm)
	var d = rich(c.d + ((" [b]×%d[/b]" % c.lv) if c.lv > 1 else ""), 13 if cw > 100 else 12, Color("#cdd4e2"), true, rc)
	d.size_flags_vertical = Control.SIZE_EXPAND_FILL
	if not bd: v.add_child(d)
	var have = G.S.cards.get(c.id, 0)
	var lvl = (L("Nv %d → %d", "Lv %d → %d") % [have, have + c.lv]) if have else L("Nueva", "New")
	var lt = ""
	if fp:
		lt = ("[s]%s[/s]" % fp.n if fs == "sealed" else "[color=%s]%s[/color]" % [fp.col, fp.n]) + " · "
	if not bd: v.add_child(rich(lt + lvl.to_upper(), 10, Color("#8fa0b8")))
	var syn = G.synergy_for(c.id)
	if syn:
		v.add_child(rich("[b]%s: %s[/b]" % [L("Sinergia", "Synergy"), syn.n], 11, GOLD))
	var front = panel(v, front_st)
	front.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	front.visible = false
	if fp:
		front_st.border_color = rc
	holder.add_child(front)
	# reverso
	var back = panel(null, flat(Color("#161b2a"), Color("#3a4560"), 12, 6, 2))
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bk = img("ui_dorso", cw - 12, hh - 12)
	bk.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	back.add_child(bk)
	holder.add_child(back)
	holder.modulate.a = 0
	holder.position.y = 40
	var tw = holder.create_tween()
	tw.tween_interval(i * 0.1)
	tw.tween_property(holder, "modulate:a", 1.0, 0.25)
	return holder

func _pick_card(i: int, h: Control) -> void:
	if card_lock or G.offer == null: return
	card_lock = true
	var sibs = []
	for rw in h.get_parent().get_parent().get_children():
		if rw is BoxContainer: sibs.append_array(rw.get_children())
	for ch in sibs:
		ch.pivot_offset = ch.size / 2
		var tw = ch.create_tween().set_parallel(true)
		if ch == h:
			tw.tween_property(ch, "scale", Vector2(1.1, 1.1), 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		else:
			tw.tween_property(ch, "modulate:a", 0.0, 0.3)
			tw.tween_property(ch, "scale", Vector2(0.85, 0.85), 0.3)
	var r = G.pick_card(i)
	Snd.later(0.52, func():
		card_lock = false
		if G.need_path():
			show_paths()
			return
		open_hub("facturas")
		if r.get("build"): build_announce(r.build)
		elif r.path: path_announce(r.path)
		elif r.syn: syn_announce(r.syn))

func build_announce(b: Dictionary) -> void:
	var lst = []
	for c in D.CARDS:
		if c.get("build") == b.id and int(c.tier) == 1: lst.append(c.n)
	show_modal([center_btns([img(b.ic, 84)]), h2(L("Tu build", "Your build") + ": " + b.n, Color(b.col)), note(b.d, TEXT),
		note(L("Ahora te pueden salir: %s. Y al llegar al Corazón y a cada jefe se abre una carta nueva.", "Now you can get: %s. And reaching the Heart and each boss opens a new card.") % ", ".join(lst)),
		note(L("Cada nivel de carta de tu build también te da más daño y más dinero por roca.", "Every level of your build cards also gives you more damage and more money per rock."), MUTED, 15),
		ok_btn(L("¡Vamos!", "Let's go!"))])

# ---------------- caminos ----------------
func show_paths() -> void:
	var res = G.roll_paths()
	if res == "none":
		open_hub("facturas")
		return
	if res == "auto":
		var p = D.by_id("PATHS", G.S.paths[-1])
		G.path_opts = null
		open_hub("facturas")
		show_modal([center_btns([img("cm_" + p.id, 72)]), h2(L("Tu camino", "Your path") + ": " + p.n, Color(p.col)), note(p.d, TEXT), ok_btn(L("¡Vamos!", "Let's go!"))])
		Snd.sfx("jackpot")
		return
	var first = G.S.get("paths", []).is_empty()
	var kids = [h2(L("Elige tu camino", "Choose your path") if first else L("Elige tu segundo camino", "Choose your second path")), note(L("Solo puedes tomar uno. El otro se sella y ya no podrás tomarlo en esta partida.", "You can only take one. The other gets sealed for the rest of this run."))]
	var list = vbox(12)
	for p in G.path_opts:
		list.add_child(_path_card(p))
	kids.append(list)
	kids.append(note(L("Los números son cuántas cartas de ese camino necesitas para cada nivel.", "Numbers show how many cards of that path you need for each tier."), MUTED, 14))
	show_modal(kids, 620)
	Snd.tone(392, 0.3, "triangle", 0.05)
	Snd.later(0.12, func(): Snd.tone(523, 0.3, "triangle", 0.05))

func _path_card(p: Dictionary) -> Control:
	var pc = Color(p.col)
	var v = vbox(4)
	v.add_child(hbox(10, [img("cm_" + p.id, 44), lbl(p.n, 24, pc, 800, HORIZONTAL_ALIGNMENT_LEFT)], BoxContainer.ALIGNMENT_BEGIN))
	v.add_child(rich(p.d, 15, TEXT, false))
	var tiers = ""
	for t in p.tiers:
		tiers += "[b][color=%s]%d[/color][/b]  %s\n" % [p.col, t[0], t[1]]
	v.add_child(rich(tiers.strip_edges(), 14, Color("#d8cbb8"), false))
	var cards = []
	for id in p.cards: cards.append(D.by_id("CARDS", id).n)
	var syns = []
	for id in p.syn: syns.append(D.by_id("SYNERGIES", id).n)
	v.add_child(rich("%s: %s" % [L("Cartas", "Cards"), " · ".join(cards)], 13, MUTED, false))
	v.add_child(rich("%s: %s" % [L("Sinergias", "Synergies"), " · ".join(syns)], 13, GOLD, false))
	var st = flat(Color("#1d140e"), pc, 12, 14, 2)
	st.shadow_color = Color(pc, 0.3)
	st.shadow_size = 8
	var b = tap_panel(v, st, func(): pass)
	b.get_child(1).pressed.connect(func(): _pick_path(p.id, b))
	return b

func _pick_path(id: String, b: Control) -> void:
	if G.path_opts == null or card_lock: return
	card_lock = true
	var list = b.get_parent()
	for ch in list.get_children():
		var tw = ch.create_tween()
		if ch == b:
			ch.pivot_offset = ch.size / 2
			tw.tween_property(ch, "scale", Vector2(1.04, 1.04), 0.3).set_trans(Tween.TRANS_BACK)
		else:
			tw.tween_property(ch, "modulate", Color(0.35, 0.35, 0.35, 0.8), 0.4)
	var fresh = G.pick_path(id)
	Snd.later(1.3, func():
		card_lock = false
		open_hub("facturas")
		if fresh.size(): syn_announce(fresh[0]))

func path_announce(p: Dictionary) -> void:
	var tier = G.path_tier(p)
	var t = p.tiers[tier - 1]
	show_modal([center_btns([img("cm_" + p.id, 80)]), h2("%s · %s %d" % [p.n, L("nivel", "tier"), tier], Color(p.col)), note(t[1], TEXT), ok_btn(L("¡Vamos!", "Let's go!"))])
	Snd.sfx("jackpot")
	lflash()

func syn_announce(id: String) -> void:
	var sy = D.by_id("SYNERGIES", id)
	G.syn_seen(id)
	show_modal([center_btns([img("sg_" + id, 72)]) if Art.has("sg_" + id) else null, h2(L("¡Sinergia: %s!", "Synergy: %s!") % sy.n, Color("#ff9aff")), note(sy.d, TEXT), ok_btn(L("¡Vamos!", "Let's go!"))])
	lflash()
	Snd.sfx("jackpot")

# ---------------- finales ----------------
func show_ending() -> void:
	show_modal([h2(L("¡Encontraste el Corazón de la Montaña!", "You found the Heart of the Mountain!"), Color("#ff9aff")), jnote(D.NOTES[-1]),
		note(L("Con lo que vale el Corazón pagas lo que el abuelo debía. Don Severo rompe el embargo frente a todo el pueblo y se va sin decir nada. La mina es tuya.", "With what the Heart is worth you pay off everything grandpa owed. Don Severo tears up the seizure in front of the whole town and leaves without a word. The mine is yours."), TEXT),
		note(L("Pero el pueblo quedó en ruinas, y debajo del Corazón la mina sigue bajando. Dicen que muy abajo hay piedras que no son de este mundo.", "But the town is in ruins, and below the Heart the mine keeps going down. They say that far below there are stones not from this world.")),
		note(L("Reconstruye el pueblo en la pestaña Pueblo. Cada factura que pagues ahora te baja un nivel más.", "Rebuild the town in the Town tab. Every bill you pay from now on takes you one level deeper.")),
		ok_btn(L("Seguir en modo infinito", "Keep playing in endless mode"), show_summary)])

func show_boss_win(B: Dictionary) -> void:
	var n = G.S.bossN + 1
	var all = D.BOSSES.size() + 1
	if B.get("final", false):
		show_modal([h2(L("¡Derrotaste al Devorador de Estrellas!", "You defeated the Star Devourer!"), Color("#ff9aff")),
			note(L("Llegaste más hondo que nadie. El abuelo decía que su mina no tenía fondo, y tenía razón: bajaste desde la boca de la mina hasta el corazón de una estrella.", "You went deeper than anyone. Grandpa said his mine had no bottom, and he was right: you went from the mouth of the mine to the heart of a star."), TEXT),
			note(L("Derrotaste a los %d jefes. Ahora eres la leyenda de la mina. La mina sigue bajando: ¿hasta dónde llegas?", "You beat all %d bosses. You are now the legend of the mine. The mine keeps going down: how far can you go?") % all),
			ok_btn(L("Seguir bajando", "Keep digging"), show_summary)])
	else:
		show_modal([center_btns([img("jefe_" + B.id, 110)]) if Art.has("jefe_" + B.id) else null, h2(L("¡%s cayó!", "%s is down!") % B.n, Color(B.hex)),
			note(L("El paso quedó libre. Cada factura que pagues te vuelve a bajar un nivel, y al fondo de ese camino te espera algo más fuerte.", "The way is open. Every bill you pay takes you one level deeper again, and something stronger waits at the bottom."), TEXT),
			note(L("Jefes derrotados: %d de %d", "Bosses defeated: %d of %d") % [n, all]),
			ok_btn(L("Seguir", "Continue"), show_summary)], 520)

func show_char_select() -> void:
	var list = vbox(8)
	for c in D.CHARS:
		var on = not c.has("ok") or G.META.chars.get(c.id, false)
		var pic = img(G.char_key(c.id), 54, 64)
		if on:
			var b = _row_btn(c.n, c.d, pic, func(): new_run(c.id))
			list.add_child(b)
		else:
			pic.modulate = Color(0, 0, 0, 0.7)
			var p = info(L("Bloqueado", "Locked"), c.req, null, pic)
			p.modulate.a = 0.6
			list.add_child(p)
	show_modal([h2(L("Elige tu minero", "Choose your miner")), list, center_btns([btn(L("Volver", "Back"), "s", title_screen)])])

## fila tocable con imagen, título y texto
func _row_btn(title: String, desc: String, left: Control, cb: Callable, accent = null) -> PanelContainer:
	var t = vbox(2)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t.add_child(rich("[b]" + title + "[/b]", 18, accent if accent is Color else TEXT, false))
	if desc != "": t.add_child(rich(desc, 15, MUTED, false))
	var row = hbox(12, [left, t], BoxContainer.ALIGNMENT_BEGIN)
	row.custom_minimum_size.y = 44
	return tap_panel(row, flat(PANEL, LINE, 8, 12), cb, flat(Color("#2a1d14"), GOLD_DIM, 8, 12))

# ---------------- facturas ----------------
func do_pay() -> void:
	var r = G.pay_bill()
	if r.is_empty(): return
	var cr = r.cr
	var kids = [pstamp(), quote_box(cr, cr.paid)]
	if r.gift:
		kids.append(note(L("Le ganaste a Don Severo: te llevas 1 dinamita, 1 canario y 1 imán.", "You beat Don Severo: you get 1 dynamite, 1 canary and 1 magnet.")))
	if r.ore >= 0:
		var o = D.ORES[r.ore]
		hub_sel_ore = r.ore
		kids.append(h2(L("¡Desbloqueaste: %s!", "Unlocked: %s!") % o.n))
		if r.deep:
			kids.append(note("%s %s" % [L("Bajaste a", "You reached"), G.zone_name()], Color("#9fe3ff")))
		var rays = Rays.new()
		rays.custom_minimum_size = Vector2(0, 180)
		rays.tex = Art.tex(o.id)
		rays.col = Color(o.fleck if o.get("fleck") else "#ffd27a")
		kids.append(rays)
		var loot = "[b]HP:[/b] %d     [b]%s[/b] " % [o.hp, L("Botín:", "Loot:")]
		var bits = []
		for l in o.loot: bits.append("%s-%s (%d%%)" % [D.fmt(l[0]).substr(1), D.fmt(l[1]).substr(1), round(l[2] * 100)])
		kids.append(rich(loot + ", ".join(bits), 16, TEXT, true, GOLD))
		kids.append(note(o.desc))
	else:
		kids.insert(0, h2(L("Factura pagada", "Bill paid")))
	if D.DEMO and G.S.billsPaid >= D.DEMO_BILLS:
		kids.append(ok_btn("", func(): hide_modal(); render_hub(); show_demo_end()))
	else:
		kids.append(ok_btn())
	show_modal(kids, 560)
	render_hub()

# ---------------- fin de la demo ----------------
func demo_over() -> bool:
	if not D.DEMO or not G.S or G.S.billsPaid < D.DEMO_BILLS: return false
	show_demo_end()
	return true

func show_demo_end() -> void:
	var kids = [h2(L("¡Terminaste la demo!", "You finished the demo!")),
		rich(L("Pagaste %d facturas. La mina sigue mucho más abajo:", "You paid %d bills. The mine goes much deeper:") % G.S.billsPaid, 19, TEXT),
		rich(L("[b]31 zonas[/b] · [b]8 jefes[/b] · [b]6 estilos de juego[/b] (72 cartas)\nel Corazón de la Montaña, Hielo, Topo ayudante y Estelar, piedras legendarias, el pueblo completo y las notas del abuelo.", "[b]31 zones[/b] · [b]8 bosses[/b] · [b]6 play styles[/b] (72 cards)\nthe Heart of the Mountain, Ice, Mole helper and Stellar, legendary stones, the whole town and grandpa's notes."), 18, GOLD)]
	if D.PLAY:
		kids.append(note(L("Tu partida queda guardada. Desbloquea el juego completo y sigues donde te quedaste.", "Your game is saved. Unlock the full game and pick up where you left off.")))
		var pr = (" · " + Store.price) if Store.price != "" else ""
		kids.append(center_btns([btn(L("Desbloquear el juego completo", "Unlock the full game") + pr, "p", func(): _buy_full(), 20)]))
		kids.append(center_btns([link(L("Ya lo compré: restaurar", "I already bought it: restore"), func(): Store.restore(); toast(L("Buscando tu compra…", "Looking for your purchase…")), MUTED, 16)]))
	else:
		kids.append(note(L("Tu partida queda guardada. Instala el juego completo encima de la demo y sigues donde te quedaste.", "Your game is saved. Install the full game over the demo and pick up where you left off.")))
		kids.append(center_btns([btn(L("Comprar el juego completo", "Buy the full game"), "p", func(): OS.shell_open(D.BUY_URL), 20)]))
	kids.append(center_btns([btn(L("Volver al menú", "Back to menu"), "s", func(): hide_modal(); title_screen(), 17)]))
	show_modal(kids, 520)

func _buy_full() -> void:
	if not Store.buy():
		toast(L("No se pudo abrir la tienda de Google. Revisa tu conexión e inténtalo otra vez.", "Couldn't open the Google store. Check your connection and try again."))

## se llama cuando Google confirma la compra (store.gd)
func _on_full_unlocked() -> void:
	hide_modal()
	toast(L("¡Gracias! Ya tienes el juego completo.", "Thank you! You now have the full game."))
	if G.mode == "title": title_screen()
	elif G.S: render_hub()

var hub_sel_ore = 0

class Rays extends Control:
	var tex: Texture2D
	var col = Color.WHITE
	var t = 0.0
	func _process(dt): t += dt; queue_redraw()
	func _draw():
		var c = size / 2
		var rr = min(size.x, size.y) * 0.62
		for i in 14:
			var a = t * 0.4 + i * TAU / 14
			var pts = PackedVector2Array([c, c + Vector2(cos(a - 0.09), sin(a - 0.09)) * rr * 1.6, c + Vector2(cos(a + 0.09), sin(a + 0.09)) * rr * 1.6])
			draw_colored_polygon(pts, Color(col, 0.13))
		if tex:
			var s = min(size.x, size.y) * 0.62 * (1 + 0.03 * sin(t * 3))
			var k = s / max(tex.get_width(), tex.get_height())
			var w = tex.get_size() * k
			draw_texture_rect(tex, Rect2(c - w / 2, w), false)

# ---------------- bancarrota ----------------
func game_over() -> void:
	var S = G.S
	var r = G.game_over_meta()
	var miss = rich("%s [b]%s[/b]" % [L("Te faltaron", "You were short"), D.fmt(r.short)], 22, SOFT_RED, true, Color("#ffb4a8"))
	var rows = [[L("Facturas pagadas", "Bills paid"), str(S.billsPaid)], [L("Días aguantados", "Days survived"), str(S.day - 1)], [L("Botín total", "Total loot"), D.fmt(S.totalLoot)], [L("Récord", "Record"), L("%d facturas", "%d bills") % G.best]]
	var pep = rich("%s +%s %s" % [ii("mo_oro_0", 28), D.fmt(r.pep), L("que guardó la abuela", "saved by grandma")], 20, GOLD)
	show_modal([h2(L("Bancarrota", "Bankrupt"), SOFT_RED), miss,
		note(L("%s se cobró con la escritura. Don Severo Montaño ya está midiendo la entrada de la mina.", "%s took the deed as payment. Don Severo Montaño is already measuring the mine's entrance.") % S.bill.from, TEXT),
		summary_box(rows), pep, center_btns([btn(L("Ir a la tienda de la abuela", "Go to grandma's shop"), "s", func(): show_cofre(true))]),
		center_btns([btn(L("¡Revancha!", "Rematch!"), "p", func(): new_run(G.last_char)), btn(L("Otro minero", "Other miner"), "s", func(): menu_new()), btn(L("Menú", "Menu"), "s", title_screen)])])

func menu_new() -> void: pass

# ---------------- tienda de la abuela ----------------
func show_cofre(from_loss := false) -> void:
	var ah = G.META.get("ah", 0)
	var rows = vbox(8)
	var buy = func(ok: bool, cb: Callable, c: float) -> Button: return btn(D.fmt(c), "p" if ok else "s", cb, 16, ok)
	shop_tab = "mejoras"
	if shop_tab == "mejoras":
		for u in D.UPGRADES:
			var l = G.up_lv(u.id)
			var full = l >= u.max
			var c = G.up_cost(u)
			var right = lbl(L("Completo", "Maxed"), 15, GREEN, 800) if full else buy.call(ah >= c, func(): if G.buy_up(u.id): show_cofre(from_loss), c)
			rows.add_child(info("%s [color=#a8977f][font_size=13]%d/%d[/font_size][/color]" % [u.n, l, u.max], D.upgrade_d(u.id, max(1, l if full else l + 1)), right, img("up_" + u.id, 40) if Art.has("up_" + u.id) else null))
	else:
		if shop_tab == "caminos":
			var p0 = D.PATHS[0]
			rows.add_child(info(p0.n, L("El camino básico. Siempre está abierto.", "The basic path. Always open."), lbl(L("Tuyo", "Yours"), 15, GREEN, 800), img("cm_" + p0.id, 40), Color(p0.col)))
		for x in D.UNLOCKS:
			if (shop_tab == "caminos") != (x.id[0] == "p"): continue
			var k = x.id.substr(2)
			var own = G.is_open(x.id)
			var right = lbl(L("Tuya", "Yours") if x.id[0] == "c" else L("Tuyo", "Yours"), 15, GREEN, 800) if own else buy.call(ah >= x.price, func(): if G.unlock_item(x.id): show_cofre(from_loss), x.price)
			if x.id[0] == "c":
				var c = D.by_id("CARDS", k)
				var fp = G.path_of_card(k)
				var t = c.n + ((" [font_size=12][color=#ffd34d]%s[/color][/font_size]" % L("Legendaria", "Legendary")) if c.get("leg", false) else "")
				var d = c.d + ((" · [color=%s]%s[/color]" % [fp.col, fp.n]) if fp else "")
				rows.add_child(info(t, d, right, img("cd_" + c.id if Art.has("cd_" + c.id) else c.icon, 40)))
			else:
				var p = D.by_id("PATHS", k)
				rows.add_child(info(p.n, p.d, right, img("cm_" + p.id, 40), Color(p.col)))
	var tabs = null
	var acts = [btn(L("¡Revancha!", "Rematch!"), "p", func(): new_run(G.last_char))] if from_loss else []
	acts.append(btn(L("Menú", "Menu"), "s", title_screen))
	show_modal([h2(L("La tienda de la abuela", "Grandma's shop")),
		note(L("Cada vez que pierdes, la abuela guarda el %d%% de todo lo que ganaste. Aquí compras mejoras que te ayudan en tus siguientes partidas.", "Every time you lose, grandma saves %d%% of everything you earned. Here you buy upgrades that help your next runs.") % int(D.SAVE_PCT * 100), TEXT),
		rich("%s %s" % [ii("mo_oro_0", 34), D.fmt(ah)], 30, GOLD), tabs, rows, center_btns(acts)])

func tab_btn(text: String, on: bool, cb: Callable, icon_k := "") -> Button:
	var b = link(text, cb, GOLD if on else MUTED, 19, icon_k)
	var st = StyleBoxFlat.new()
	st.bg_color = Color(0, 0, 0, 0)
	st.border_color = GOLD if on else Color(0, 0, 0, 0)
	st.border_width_bottom = 3
	st.content_margin_bottom = 6
	st.content_margin_top = 4
	for s in ["normal", "hover", "pressed", "focus", "hover_pressed"]:
		b.add_theme_stylebox_override(s, st)
	return b

# ---------------- ajustes ----------------
func show_cfg(confirm := "") -> void:
	if confirm != "":
		var all = confirm == "all"
		show_modal([h2(L("¿Borrar todo?", "Erase everything?") if all else L("¿Borrar la partida?", "Delete this run?")),
			note(L("Se borra la partida, la tienda de la abuela, los logros, la vitrina y el récord. No se puede deshacer.", "This erases your run, grandma's shop, achievements, showcase and record. It can't be undone.") if all else L("Se borra la partida actual. La tienda de la abuela, los logros y la vitrina se quedan.", "Your current run is deleted. Grandma's shop, achievements and showcase stay."), TEXT),
			center_btns([btn(L("Cancelar", "Cancel"), "s", func(): show_cfg()), btn(L("Sí, borrar", "Yes, delete"), "d", func(): _cfg_delete(all))])], 460)
		return
	var yn = func(v): return L("Sí", "On") if v else L("No", "Off")
	var list = vbox(8)
	list.add_child(_cfg_row(L("Efectos de sonido", "Sound effects"), L("Golpes, monedas y avisos", "Hits, coins and alerts"), yn.call(not G.muted), func():
		G.muted = not G.muted; G.save_mute()
		if not G.muted: Snd.sfx("coin")
		show_cfg()))
	list.add_child(_cfg_row(L("Música", "Music"), L("La música de fondo", "Background music"), yn.call(G.CFG.music), func(): _cfg_toggle("music")))
	list.add_child(_cfg_row(L("Vibración", "Vibration"), L("El teléfono vibra al picar", "The phone buzzes when you hit"), yn.call(G.CFG.vib), func():
		_cfg_toggle("vib")
		if G.CFG.vib: Input.vibrate_handheld(30)))
	list.add_child(_cfg_row(L("Calidad gráfica", "Graphics quality"), L("Baja: va más fluido en teléfonos lentos y gasta menos batería", "Low: smoother on slow phones and saves battery"), L("Baja", "Low") if G.CFG.low else L("Alta", "High"), func(): _cfg_toggle("low"), true))
	list.add_child(_cfg_row(L("Efectos de pantalla", "Screen effects"), L("Suaves: casi sin temblor ni destellos", "Gentle: almost no shaking or flashes"), L("Suaves", "Gentle") if G.CFG.soft else L("Normales", "Normal"), func(): _cfg_toggle("soft"), true))
	list.add_child(_cfg_row(L("Idioma", "Language"), L("Cambiar a inglés", "Switch to Spanish"), L("Español", "English"), switch_lang, true))
	list.add_child(_cfg_row(L("Ver los consejos otra vez", "Show tips again"), L("Vuelven a salir los globitos de ayuda", "The help bubbles come back"), "↺", func():
		G.META.tips = {}; G.META.tut = false; G.META.tutHub = false; G.META.tutCards = false; G.save_meta()
		toast(L("Los consejos vuelven a salir", "Tips will show again")); show_cfg(), true))
	var dels = []
	if G.load_save() != null:
		dels.append(btn(L("Borrar partida", "Delete run"), "d", func(): show_cfg("run"), 16))
	dels.append(btn(L("Borrar todo", "Erase all"), "d", func(): show_cfg("all"), 16))
	show_modal([h2(L("Ajustes", "Settings")), list, center_btns(dels), center_btns([btn(L("Listo", "Done"), "p", func():
		hide_modal()
		if G.mode == "hub": render_hub())])], 460)

func _cfg_toggle(k: String) -> void:
	G.CFG[k] = not G.CFG.get(k, false)
	G.save_cfg()
	if k == "low": Engine.max_fps = 30 if G.CFG.low else 60
	show_cfg()

func _cfg_row(title: String, desc: String, val: String, cb: Callable, _neutral := false) -> Control:
	var off = val == L("No", "Off")
	var pill = lbl(val, 15, MUTED if off else Color("#2a1a0c"), 800)
	pill.custom_minimum_size = Vector2(74, 0)
	var pp = panel(pill, flat(Color("#3a2c22") if off else GOLD, Color(0, 0, 0, 0), 16, 6))
	pp.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var b = _row_btn(title, desc, null, cb)
	var row: HBoxContainer = b.get_child(0)
	row.add_child(pp)
	return b

func _cfg_delete(all: bool) -> void:
	if all:
		G.wipe_all()
	else:
		G.clear_save()
	hide_modal()
	title_screen()

func switch_lang() -> void:
	D.load_lang("en" if D.lang == "es" else "es")
	D.save_lang()
	hide_modal()
	if G.mode == "hub":
		G.save()
		render_hub()
		show_cfg()
	elif G.mode == "title":
		title_screen()
		show_cfg()
	else:
		show_cfg()

# ---------------- piedras legendarias ----------------
func show_legend(id: String, val: float, first: bool, in_run: bool) -> void:
	var Lg = D.by_id("LEGENDS", id)
	var e = G.META.get("leg", {}).get(id)
	if not Lg or not e: return
	leg_cur = {"id": id, "val": val, "in_run": in_run}
	var own = G.leg_owned()
	var card = LegCard.new()
	card.setup(Lg, e, val, own, self)
	var w = min(420, vw() - 48)
	card.custom_minimum_size = Vector2(w, w * 1350.0 / 1080.0)
	var t: String
	if in_run and first:
		t = L("¡Tienes las 5! Eres de los poquísimos mineros que lo lograron.", "You have all 5! You are one of the very few miners who did it.") if own >= D.LEGENDS.size() else L("Ya tienes %d de %d. Quedó guardada en tu vitrina para siempre.", "You now have %d of %d. It's kept in your showcase forever.") % [own, D.LEGENDS.size()]
	else:
		t = L("La has encontrado %d %s.", "You've found it %d %s.") % [e.n, L("vez", "time") if e.n == 1 else L("veces", "times")]
	var title = (L("¡Encontraste una piedra legendaria!", "You found a legendary stone!") if first else L("¡Otra vez una legendaria!", "Another legendary!")) if in_run else Lg.n
	show_modal([h2(title, Color(Lg.hex)), center_btns([card]), note(t, TEXT),
		center_btns([btn(L("Guardar imagen", "Save image"), "p", leg_save, 16), btn(L("Seguir picando", "Keep mining") if in_run else L("Cerrar", "Close"), "s", leg_close, 16)])], 520)

func leg_close() -> void:
	hide_modal()
	if leg_cur.get("in_run", false) and G.T and G.mode == "mine":
		G.T.paused = false
		if G.T.energy <= 0 and not G.T.ending and not G.T.overtime:
			G.out_of_energy()

## dibuja la tarjeta a 1080x1350 y la guarda como PNG
func leg_save() -> void:
	var Lg = D.by_id("LEGENDS", leg_cur.id)
	var e = G.META.leg[leg_cur.id]
	var vp = SubViewport.new()
	vp.size = Vector2i(1080, 1350)
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	vp.transparent_bg = false
	var card = LegCard.new()
	card.setup(Lg, e, leg_cur.val, G.leg_owned(), self)
	card.size = Vector2(1080, 1350)
	vp.add_child(card)
	add_child(vp)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var im = vp.get_texture().get_image()
	vp.queue_free()
	var name = "lucky-pickaxe-%s.png" % leg_cur.id
	var dirs = [OS.get_system_dir(OS.SYSTEM_DIR_PICTURES), OS.get_system_dir(OS.SYSTEM_DIR_DOWNLOADS), OS.get_user_data_dir()]
	for d in dirs:
		if d == "": continue
		if im.save_png(d.path_join(name)) == OK:
			toast(L("Imagen guardada en ", "Image saved to ") + d.get_file())
			return
	toast(L("No se pudo guardar la imagen", "Couldn't save the image"))

class LegCard extends Control:
	var Lg = {}
	var e = {}
	var val = 0.0
	var own = 0
	var ui
	var shade: Texture2D
	func setup(lg, ee, v, o, u):
		Lg = lg; e = ee; val = v; own = o; ui = u
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		var g = Gradient.new()
		g.colors = PackedColorArray([Color(0.02, 0.012, 0.03, 0), Color(0.02, 0.012, 0.03, 0.72), Color(0.02, 0.012, 0.03, 0.9)])
		g.offsets = PackedFloat32Array([0, 0.35, 1])
		var t = GradientTexture2D.new()
		t.gradient = g
		t.width = 4
		t.height = 64
		t.fill_from = Vector2(0, 0)
		t.fill_to = Vector2(0, 1)
		shade = t
	func _draw():
		var k = size.x / 1080.0
		draw_set_transform(Vector2.ZERO, 0, Vector2(k, k))
		var art = Art.tex("legc_" + Lg.id)
		if art: draw_texture_rect(art, Rect2(0, 0, 1080, 1350), false)
		else: draw_rect(Rect2(0, 0, 1080, 1350), Color("#07040a"))
		draw_texture_rect(shade, Rect2(0, 760, 1080, 590), false)
		draw_texture_rect(shade, Rect2(0, 200, 1080, -200), false, Color(1, 1, 1, 0.8))
		var fr = Art.tex("leg_marco")
		if fr: draw_texture_rect(fr, Rect2(0, 0, 1080, 1350), false)
		# los textos se dibujan con su propia escala
		var base = Transform2D(0, Vector2(k, k), 0, Vector2.ZERO)
		_t2("LUCKY PICKAXE", 110, 46, Color("#e9b24a"), base)
		_t2(ui.L("· PIEDRA LEGENDARIA ·", "· LEGENDARY STONE ·"), 880, 52, Color("#ffe08a"), base)
		_t2(Lg.n, 985, 112, Color(Lg.hex), base, 800, 12)
		var f: Font = ui.font_i
		var words = Lg.lore.split(" ")
		var lines = []
		var cur = ""
		for w in words:
			var test = (cur + " " + w) if cur != "" else w
			if f.get_string_size(test, HORIZONTAL_ALIGNMENT_LEFT, -1, 38).x > 1080 - 220 and cur != "":
				lines.append(cur); cur = w
			else: cur = test
		lines.append(cur)
		for i in lines.size():
			_t2(lines[i], 1075 + i * 46, 38, Color("#e8dccb"), base, 500, 0, true)
		var times = ui.L("vez", "time") if e.n == 1 else ui.L("veces", "times")
		_t2(ui.L("Pagó %s  ·  Encontrada %d %s", "Paid %s  ·  Found %d %s") % [D.fmtS(val if val else e.get("best", 0)), e.n, times], 1185, 36, Color("#ffcf5a"), base, 700)
		_t2(ui.L("Primera vez: %s · Día %s · %s", "First found: %s · Day %s · %s") % [e.get("date", ""), str(e.get("day", "?")), e.get("zone", "")], 1235, 30, Color("#b9a58e"), base, 600)
		_t2(ui.L("%d de %d legendarias · las piedras más raras de la mina", "%d of %d legendaries · the rarest stones in the mine") % [own, D.LEGENDS.size()], 1278, 30, Color("#b9a58e"), base, 600)
	func _t2(s: String, y: float, fs: int, col: Color, base: Transform2D, w := 800, outline := 0, italic := false) -> void:
		var f: Font = Art.font(w)
		if italic: f = ui.font_i
		var sw = f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var fit = min(1.0, (1080 - 140) / max(1.0, sw))
		draw_set_transform_matrix(base * Transform2D(0, Vector2(fit, fit), 0, Vector2(540, y)))
		var p = Vector2(-sw / 2, fs * 0.35)
		if outline:
			draw_string_outline(f, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, outline, Color(0, 0, 0, 0.8))
		else:
			draw_string(f, p + Vector2(0, 3), s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0, 0, 0, 0.75))
		draw_string(f, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
