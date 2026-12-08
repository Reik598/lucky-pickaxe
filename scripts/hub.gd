extends "res://scripts/modals.gd"
## La superficie: pestañas de facturas, pueblo, encargos, mapa, habilidades, tienda,
## minerales, vitrina, vagonetas y diario.

var hub_root: Control
var tabs_row: HBoxContainer
var hub_scroll: ScrollContainer
var hub_body: VBoxContainer
var tab = "facturas"
var sel_skill = ""
var sel_shop = ""
var gamble_view = null
var town_view = null

const TAB_ICON = {"facturas": "ic_factura", "encargos": "ic_encargos", "mapa": "ic_mapa", "vitrina": "ic_vitrina",
	"habilidades": "sk_f1", "tienda": "pico1", "minerales": "bt_oro", "vagonetas": "carrito", "diario": "ui_nota", "pueblo": "pb_capilla"}
## los cinco que van siempre en la barra; lo demás va en "Más"
const BAR_TABS = ["facturas", "encargos", "habilidades", "tienda", "mapa"]
const BAR_SHORT = {"habilidades": ["Habilidad", "Skills"]}

func hub_tut(_html: String) -> void: pass
func update_hud() -> void: pass

func body_w() -> float:
	return min(640.0, vw() - 32)

func render_hub() -> void:
	if not G.S or not hub_root: return
	var tabs = G.hub_tabs()
	if (tab == "pueblo" and not G.S.get("won", false)) or not tabs.any(func(t): return t[0] == tab):
		tab = "facturas"
	if not G.S.has("tabSeen"):
		G.S.tabSeen = tabs.map(func(t): return t[0])
	var ann: Array = G.S.get("tabAnn", [])
	var fresh = tabs.filter(func(t): return not G.S.tabSeen.has(t[0]) and not ann.has(t[0]))
	if fresh.size():
		G.S.tabAnn = ann + fresh.map(func(t): return t[0])
		var names = ", ".join(fresh.map(func(t): return t[1]))
		Snd.later(0.4, func(): toast(L("¡Se abrió: %s!", "New: %s!") % names))
	clear(tabs_row)
	var more: Array = []
	var more_alert = false
	for t in tabs:
		var k: String = t[0]
		var nw = not G.S.tabSeen.has(k)
		if not BAR_TABS.has(k):
			more.append(t)
			if nw or G.tab_dot(k): more_alert = true
			continue
		var name: String = L(BAR_SHORT[k][0], BAR_SHORT[k][1]) if BAR_SHORT.has(k) else t[1]
		tabs_row.add_child(_bar_btn(name, TAB_ICON.get(k, ""), tab == k, nw, G.tab_dot(k), func(): _tab_click(k)))
	var more_on = more.any(func(t): return t[0] == tab)
	var mk = TAB_ICON.get(tab, "ic_menu") if more_on else "ic_menu"
	tabs_row.add_child(_bar_btn(L("Más", "More"), mk, more_on, false, more_alert, func(): _show_more(more)))
	clear(hub_body)
	hub_body.custom_minimum_size.x = body_w()
	town_view = null
	gamble_view = null
	match tab:
		"facturas": _page_bill()
		"pueblo": _page_town()
		"encargos": _page_quests()
		"mapa": _page_map()
		"habilidades": _page_tree()
		"tienda": _page_shop()
		"minerales": _page_ores()
		"vitrina": _page_vitrina()
		"vagonetas": _page_gamble()
		"diario": _page_journal()
	hub_body.add_child(spacer(10))
	update_hud()

## un botón de la barra de abajo: dibujo grande y el nombre chiquito debajo
func _bar_btn(name: String, icon_k: String, on: bool, nw: bool, dot: bool, cb: Callable) -> Control:
	var v = vbox(1)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	var holder = Control.new()
	holder.custom_minimum_size = Vector2(36, 34)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	if icon_k != "" and Art.has(icon_k):
		var ic = img(icon_k, 34)
		ic.position = Vector2(1, 0)
		if not on: ic.modulate = Color(0.8, 0.76, 0.7)
		holder.add_child(ic)
	if nw:
		var badge = panel(lbl(L("¡Nuevo!", "New!"), 9, Color("#2a1708"), 800, HORIZONTAL_ALIGNMENT_CENTER, false), flat(GOLD, Color(0, 0, 0, 0), 5, 2))
		badge.rotation = -0.12
		badge.position = Vector2(18, -6)
		holder.add_child(badge)
	elif dot:
		var d = Panel.new()
		d.add_theme_stylebox_override("panel", flat(Color("#e0503e"), Color("#1d130c"), 6, 0, 2))
		d.size = Vector2(12, 12)
		d.position = Vector2(30, -2)
		d.mouse_filter = Control.MOUSE_FILTER_IGNORE
		holder.add_child(d)
	v.add_child(holder)
	var l = lbl(name, 11, GOLD if on else MUTED, 700 if on else 600, HORIZONTAL_ALIGNMENT_CENTER, false)
	l.clip_text = true
	v.add_child(l)
	var st = flat(Color(0.91, 0.7, 0.29, 0.16) if on else Color(0, 0, 0, 0), Color(0.91, 0.7, 0.29, 0.6) if on else Color(0, 0, 0, 0), 10, 4)
	var stp = flat(Color(0.91, 0.7, 0.29, 0.25), Color(0, 0, 0, 0), 10, 4)
	var p = tap_panel(v, st, cb, stp)
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.custom_minimum_size = Vector2(52, 0)
	if nw:
		var tw = p.create_tween().set_loops()
		tw.tween_property(p, "modulate", Color(1.25, 1.15, 0.9), 0.6)
		tw.tween_property(p, "modulate", Color.WHITE, 0.6)
	return p

## la ventanita de "Más": el resto de las secciones, el menú principal y los ajustes
func _show_more(more: Array) -> void:
	if G.gamble_busy(): return
	var grid = GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	var items: Array = []
	for t in more:
		var k: String = t[0]
		items.append([t[1], TAB_ICON.get(k, ""), func(): hide_modal(); _tab_click(k), not G.S.tabSeen.has(k), G.tab_dot(k), tab == k])
	items.append([L("Ajustes", "Settings"), "ic_ajustes", func(): show_cfg(), false, false, false])
	items.append([L("Menú principal", "Main menu"), "ic_menu", func(): hide_modal(); G.save(); title_screen(), false, false, false])
	for it in items:
		var v = vbox(4)
		v.alignment = BoxContainer.ALIGNMENT_CENTER
		var holder = Control.new()
		holder.custom_minimum_size = Vector2(56, 52)
		holder.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if it[1] != "" and Art.has(it[1]):
			var ic = img(it[1], 52)
			ic.position = Vector2(2, 0)
			holder.add_child(ic)
		if it[3] or it[4]:
			var d = Panel.new()
			d.add_theme_stylebox_override("panel", flat(Color("#e0503e"), Color("#1d130c"), 7, 0, 2))
			d.size = Vector2(14, 14)
			d.position = Vector2(48, -2)
			d.mouse_filter = Control.MOUSE_FILTER_IGNORE
			holder.add_child(d)
		v.add_child(holder)
		var l = lbl(it[0], 14, GOLD if it[5] else TEXT, 700, HORIZONTAL_ALIGNMENT_CENTER)
		v.add_child(l)
		var p = tap_panel(v, flat(PANEL, GOLD if it[5] else LINE, 10, 8), it[2], flat(Color(0.91, 0.7, 0.29, 0.2), GOLD, 10, 8))
		p.custom_minimum_size = Vector2(94, 96)
		p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(p)
	show_modal([h2(L("Más", "More")), grid, ok_btn(L("Cerrar", "Close"), hide_modal)], 380)

func _tab_click(k: String) -> void:
	if G.gamble_busy(): return
	tab = k
	hub_scroll.scroll_vertical = 0
	if G.S.has("tabSeen") and not G.S.tabSeen.has(k):
		G.S.tabSeen.append(k)
		G.save()
		if D.TAB_TIPS.has(k): hub_tut(D.TAB_TIPS[k])
	render_hub()

func add(n: Control) -> Control:
	hub_body.add_child(n)
	return n

func goal_note() -> Control:
	var r = rich(G.next_goal(), 16, GOLD, true)
	return panel(r, flat(Color(0.91, 0.7, 0.29, 0.1), Color(0.91, 0.7, 0.29, 0.35), 8, 10))

func h3(t: String, col := MUTED) -> Label:
	var l = lbl(t.to_upper(), 14, col, 700, HORIZONTAL_ALIGNMENT_LEFT)
	return l

# ---------------- facturas ----------------
var bill_font: FontVariation
func _bill_font() -> FontVariation:
	if not bill_font:
		bill_font = FontVariation.new()
		bill_font.base_font = Art.mono(false)
		bill_font.spacing_glyph = 3
	return bill_font

func _page_bill() -> void:
	var S = G.S
	var b: Dictionary = S.bill
	var can = S.money >= b.amount
	var due = b.daysLeft <= 0
	var ink = Color("#2a1d14")
	var red = Color("#8f2b22")
	var v = vbox(6)
	var from = lbl(str(b.from).to_upper(), 10, Color(ink, 0.75), 600, HORIZONTAL_ALIGNMENT_LEFT)
	from.add_theme_font_override("font", _bill_font())
	v.add_child(from)
	var t1 = lbl(b.title, 19, ink, 700, HORIZONTAL_ALIGNMENT_LEFT)
	t1.add_theme_font_override("font", Art.mono(true))
	t1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var t2 = lbl("····" + str(b.acct), 10, Color(ink, 0.7), 400, HORIZONTAL_ALIGNMENT_RIGHT, false)
	t2.add_theme_font_override("font", Art.mono(false))
	v.add_child(hbox(6, [t1, t2], BoxContainer.ALIGNMENT_BEGIN))
	v.add_child(_bill_rule())
	var msg: String
	if b.get("boss"):
		var rl = D.by_id("SEVERO_RULES", b.boss)
		msg = "%s%s [b]%s[/b]. %s %s" % [ii("rg_" + rl.id, 26), L("Cobro especial:", "Special charge:"), rl.n, rl.d, L("La regla sigue hasta que pagues.", "The rule stays until you pay.")]
	else:
		msg = L("Aviso: las facturas se pagan o la <b>mina se embarga</b>…", "Notice: bills get paid or the <b>mine gets seized</b>…")
	var mr = rich(msg, 13, ink, false, red)
	mr.add_theme_font_override("normal_font", Art.mono(false))
	mr.add_theme_font_override("bold_font", Art.mono(true))
	v.add_child(mr)
	v.add_child(_bill_rule())
	# monto y fecha lado a lado para que la factura quede chaparrita
	var cols = []
	for col in [[L("Monto a pagar", "Amount due"), D.fmt(b.amount), 30], [L("Fecha límite", "Due date"), L("HOY", "TODAY") if due else ("%d %s" % [b.daysLeft, L("día", "day") if b.daysLeft == 1 else L("días", "days")]), 22]]:
		var cv = vbox(0)
		cv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var l1 = lbl(col[0], 12, red, 700, HORIZONTAL_ALIGNMENT_CENTER)
		l1.add_theme_font_override("font", Art.mono(false))
		var l2 = lbl(col[1], col[2], ink, 700, HORIZONTAL_ALIGNMENT_CENTER)
		l2.add_theme_font_override("font", Art.mono(true))
		l2.custom_minimum_size.y = 40
		l2.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		cv.add_child(l1); cv.add_child(l2)
		cols.append(cv)
	v.add_child(hbox(4, cols, BoxContainer.ALIGNMENT_BEGIN))
	v.add_child(_bill_rule())
	var ft = lbl(L("* Favor de pagar a tiempo · factura #%s", "* Please pay on time · bill #%s") % str(b.num), 9, Color(ink, 0.6), 400)
	ft.add_theme_font_override("font", _bill_font())
	v.add_child(ft)
	var st = StyleBoxTexture.new()
	st.texture = Art.tex("ui_papel")
	st.content_margin_left = 26
	st.content_margin_right = 26
	st.content_margin_top = 28
	st.content_margin_bottom = 32
	var paper = panel(v, st)
	paper.custom_minimum_size.x = min(330, body_w())
	if due:
		var over = Control.new()
		over.mouse_filter = Control.MOUSE_FILTER_IGNORE
		paper.add_child(over)
		var stp = img("ui_sello_hoy", 120, 46)
		var sl = lbl(L("VENCE HOY", "DUE TODAY"), 17, Color("#a3261c"), 800)
		sl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		sl.size = Vector2(120, 46)
		stp.add_child(sl)
		stp.rotation = 0.2
		over.add_child(stp)
		over.resized.connect(func(): stp.position = Vector2(over.size.x - 120, 56))
	add(center_btns([paper]))
	# sin el cuadro de Doña Lupe: justo abajo de la factura van el reto, la mina de hoy y el botón de pagar
	_day_info(false)
	add(center_btns([btn(L("Aún no", "Not yet"), "s", func(): tab = "habilidades"; render_hub()), btn(L("Pagar factura", "Pay bill"), "p", do_pay, 18, can)]))
	var n = (L("Puedes pagarla ya. Al pagar bajas a la siguiente zona y desbloqueas un mineral nuevo.", "You can pay it now. Paying takes you down to the next zone and unlocks a new ore.") if can else L("Te faltan %s.", "You need %s more.") % D.fmt(b.amount - S.money))
	if due and not can:
		n += L(" Si continúas sin pagar, te embargan la mina.", " If you continue without paying, they seize the mine.")
	bill_note = add(note(n))
	_day_info(true)
	add(goal_note())

var bill_note = null

func _bill_rule() -> Control:
	var c = ColorRect.new()
	c.color = Color(0.165, 0.114, 0.078, 0.3)
	c.custom_minimum_size = Vector2(0, 1)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c

func _day_info(market: bool) -> void:
	var S = G.S
	var m = S.get("market")
	var ev = G.ev_of()
	if market:
		if not m: return
		var up = D.ORES[int(m.up)]
		var dn = D.ORES[int(m.down)]
		var mult = ev.v if ev and ev.id == "feria" else 2
		var t = "%s\n%s%s[color=#4caf6a][b]%s ×%s[/b][/color]     %s%s[color=#ff7a6b][b]%s ×½[/b][/color]" % [L("Mercado del día %d", "Market for day %d") % S.day, ii("ic_sube", 18), ii("bt_" + up.id, 22), up.n, str(mult), ii("ic_baja", 18), ii("bt_" + dn.id, 22), dn.n]
		add(panel(rich(t, 15, MUTED), flat(PANEL, LINE, 8, 10)))
		return
	if S.get("ch"):
		add(note("%s%s [b]%s[/b] · %s %s" % [ii("rt_" + S.ch.id, 26), L("Reto de hoy:", "Today's challenge:"), D.challenge_t(S.ch.id, S.ch.n), L("premio", "reward"), D.fmt(D.nice_round(S.bill.amount * 0.04))], MUTED, 16, TEXT))
	if ev:
		add(note("%s%s [b]%s[/b]. %s" % [ii("ev_" + ev.id, 26), L("Hoy en la mina:", "Today in the mine:"), ev.n, D.event_d(ev.id, ev.v)], Color("#9fe3ff"), 16, Color.WHITE))

# ---------------- pueblo ----------------
func _page_town() -> void:
	var t = G.town_total()
	var all = D.TOWN.size() * D.TOWN_MAX
	var tv = load("res://scripts/town_view.gd").new()
	tv.custom_minimum_size = Vector2(body_w(), body_w() * 420.0 / 720.0)
	tv.clip_contents = true
	town_view = tv
	add(tv)
	var msg = L("Los años de Don Severo dejaron el pueblo en ruinas. Con lo que saques de la mina puedes levantarlo otra vez.", "Don Severo's years left the town in ruins. With what you dig up you can build it again.") if t == 0 else (L("¡El pueblo está como nuevo! Hoy hay fiesta.", "The town is good as new! There's a party tonight.") if t >= all else L("Pueblo reconstruido: %d%%", "Town rebuilt: %d%%") % round(float(t) / all * 100))
	add(note(msg))
	for b in D.TOWN:
		var l = G.town_lv(b.id)
		var c = G.town_cost(b)
		var mx = l >= D.TOWN_MAX
		var ok = G.S.money >= c
		var now = (L("Ahora: ", "Now: ") + D.town_d(b.id, l)) if l else L("En ruinas", "In ruins")
		var nxt = "" if mx else " · " + L("Siguiente: ", "Next: ") + D.town_d(b.id, l + 1)
		var right: Control
		if mx:
			right = lbl(L("Completo", "Done"), 16, GREEN, 800)
			right.custom_minimum_size.x = 100
			right.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		else:
			right = btn("%s\n%s" % [L("Mejorar", "Upgrade") if l else L("Reconstruir", "Rebuild"), D.fmt(c)], "p" if ok else "s", func(): _buy_town(b), 15, ok)
		var stars = "★".repeat(l) + "☆".repeat(D.TOWN_MAX - l)
		add(info("%s [color=#e9b24a][font_size=13]%s[/font_size][/color]" % [b.n, stars], now + nxt, right))

func _buy_town(b: Dictionary) -> void:
	if not G.buy_town(b.id): return
	var fx_at = [b.x, b.row]
	render_hub()
	if town_view: town_view.burst(fx_at[0], fx_at[1])

# ---------------- encargos ----------------
func _page_quests() -> void:
	var S = G.S
	G.fill_quests()
	var tot = int(G.META.get("qTotal", 0))
	var nx = 5 - tot % 5
	var swap = S.get("qSwap") != S.day
	add(h2(L("Encargos del pueblo", "Town jobs")))
	add(goal_note())
	for i in S.quests.size():
		var q = S.quests[i]
		var cr = D.CREDITORS[int(q.g)]
		var rw = G.q_reward(q)
		var t = vbox(4)
		t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		t.add_child(lbl(L("Te lo encarga ", "Requested by ") + cr.who, 13, MUTED, 600, HORIZONTAL_ALIGNMENT_LEFT))
		t.add_child(rich("[b]%s[/b]" % G.q_text(q), 17, TEXT, false))
		var bar = Bar.new()
		bar.frac = min(1.0, float(q.p) / q.n)
		var bt = ((L("Mejor", "Best") + ": ") if G.q_def(q).get("max", false) and not q.done else "")
		bar.text = bt + ((D.fmtS(q.p) + " / " + D.fmtS(q.n)) if q.n >= 1000 else "%d / %d" % [q.p, q.n])
		bar.custom_minimum_size = Vector2(0, 16)
		t.add_child(bar)
		t.add_child(rich("%s: [b]%s[/b] · %s %d %s" % [L("Premio", "Reward"), D.fmt(rw.m), ii("mo_oro_0", 16), rw.ah, L("para la abuela", "for grandma")], 14, MUTED, false, GOLD))
		var right = null
		if q.done:
			right = btn(L("Cobrar", "Claim"), "p", func(): G.claim_quest(i), 15)
		elif swap:
			right = btn(L("Cambiar", "Swap"), "s", func(): G.swap_quest(i); render_hub(), 14)
		if right: right.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var av = avatar(G.ac_key(cr), 56)
		av.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var row = hbox(10, [av, t, right], BoxContainer.ALIGNMENT_BEGIN)
		var st = flat(Color("#231810"), GOLD if q.done else LINE, 10, 10)
		if q.done:
			st.shadow_color = Color(0.91, 0.7, 0.29, 0.35)
			st.shadow_size = 8
		add(panel(row, st))
	var n = L("Encargos cumplidos: <b>%d</b>. Te faltan %d para el regalo del pueblo (una herramienta).", "Jobs done: <b>%d</b>. %d more for the town's gift (a tool).") % [tot, nx]
	if swap: n += " " + L("Puedes cambiar un encargo al día.", "You can swap one job per day.")
	add(note(n, MUTED, 16, TEXT))

class Bar extends Control:
	var frac = 0.0
	var text = ""
	var col = Color("#e9b24a")
	func _draw():
		draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.55))
		draw_rect(Rect2(0, 0, size.x * frac, size.y), col)
		draw_rect(Rect2(Vector2.ZERO, size), Color("#5a4330"), false, 1)
		var f = Art.font(700)
		var fs = int(size.y * 0.78)
		if fs < 6 or text == "": return
		var w = f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var p = Vector2((size.x - w) / 2, size.y * 0.78)
		draw_string_outline(f, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 3, Color(0, 0, 0, 0.8))
		draw_string(f, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE)

# ---------------- mapa ----------------
func _page_map() -> void:
	var S = G.S
	var cur = G.zone_idx()
	add(h2(L("Mapa de la mina", "Mine map")))
	add(goal_note())
	var boss_at = {8: -1}
	for i in D.BOSSES.size():
		boss_at[8 + int(D.BOSSES[i].d)] = i
	var last = ""
	var cur_node = null
	for i in D.ZONES.size():
		var bm = G.zone_biome(i)
		if bm != last:
			last = bm
			var hl = lbl(D.BIOME_NAMES[bm], 20, Color(D.BIOME_COL[bm]), 800)
			add(spacer(4))
			add(hl)
		var st = "past" if i < cur else ("cur" if i == cur else "lock")
		var o = D.ORES[min(i, D.ORES.size() - 1)]
		var nm = D.ZONES[i] if i <= cur else "???"
		var n = _map_node(i % 2 == 1, "bt_" + o.id, L("Zona", "Zone") + " %d" % (i + 1), nm, L("Estás aquí", "You are here") if i == cur else "", st, GOLD)
		add(n)
		if i == cur: cur_node = n
		if boss_at.has(i):
			var bi = boss_at[i]
			var heart = bi < 0
			var B = null if heart else D.BOSSES[bi]
			var beat = S.get("won", false) if heart else S.get("bossN", 0) > bi
			var here = not beat and i == cur and (S.billsPaid >= 10 if heart else (G.boss_now() and S.get("bossN", 0) == bi))
			var k = "corazon" if heart else ("jefe_" + B.id if Art.has("jefe_" + B.id) else D.ORES[int(B.ore)].id)
			var bnm = L("Corazón de la Montaña", "Heart of the Mountain") if heart else B.n
			var small = L("Jefe", "Boss") if (heart or not B.get("final", false)) else L("Jefe final", "Final boss")
			var em = L("Vencido", "Defeated") if beat else (L("Te bloquea el paso", "Blocking your way") if here else "")
			add(_map_node(i % 2 == 0, k, small, bnm if (beat or here or i <= cur) else "???", em, "past" if beat else ("cur" if here else "lock"), Color("#ff6bd6") if heart else Color(B.hex), true))
	if cur_node:
		await get_tree().process_frame
		if is_instance_valid(cur_node):
			hub_scroll.scroll_vertical = int(max(0, cur_node.position.y - hub_scroll.size.y / 2 + 40))

func _map_node(right: bool, k: String, small: String, name: String, em: String, st: String, col: Color, boss := false) -> Control:
	var s = 58 if boss else 46
	var dot = panel(img(k, s - 10), flat(Color("#2a1d14") if st != "lock" else Color("#15100c"), col if st == "cur" else (Color(col, 0.6) if boss else LINE), s / 2, 4, 3 if st == "cur" or boss else 1))
	dot.custom_minimum_size = Vector2(s, s)
	if st == "lock": dot.modulate = Color(0.45, 0.45, 0.45)
	if st == "cur":
		var stl: StyleBoxFlat = dot.get_theme_stylebox("panel")
		stl.shadow_color = Color(col, 0.6)
		stl.shadow_size = 10
	var t = vbox(0)
	t.add_child(lbl(small, 12, MUTED, 600, HORIZONTAL_ALIGNMENT_RIGHT if right else HORIZONTAL_ALIGNMENT_LEFT, false))
	t.add_child(lbl(name, 18, (col if boss else TEXT) if st != "lock" else MUTED, 800, HORIZONTAL_ALIGNMENT_RIGHT if right else HORIZONTAL_ALIGNMENT_LEFT, false))
	if em != "":
		t.add_child(lbl(em, 13, GOLD if st == "cur" else GREEN, 700, HORIZONTAL_ALIGNMENT_RIGHT if right else HORIZONTAL_ALIGNMENT_LEFT, false))
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var row = hbox(12, [t, dot] if right else [dot, t], BoxContainer.ALIGNMENT_END if right else BoxContainer.ALIGNMENT_BEGIN)
	var m = MarginContainer.new()
	m.add_theme_constant_override("margin_left", 30 if not right else 0)
	m.add_theme_constant_override("margin_right", 30 if right else 0)
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.add_child(row)
	return m

# ---------------- habilidades ----------------
func skill_state(k: Dictionary) -> String:
	if G.S.skills.has(k.id): return "owned"
	if not k.get("req") or G.S.skills.has(k.req): return "avail"
	return "locked"

func _m_open(b: int) -> bool:
	return D.SKILLS.any(func(k): return int(k.b) == b and int(k.t) == 6 and G.S.skills.has(k.id))

func _page_tree() -> void:
	var tree = TreeView.new()
	tree.ui = self
	var w = body_w()
	var h = min(520.0, w * 1.3)
	tree.custom_minimum_size = Vector2(w, h)
	tree.mouse_filter = Control.MOUSE_FILTER_PASS
	var pos = func(b, t): return Vector2((12.5 + b * 25) / 100.0 * w, (93 - t * 11.6) / 100.0 * (h - 22))
	var ns = 42.0
	for k in D.SKILLS:
		var st = skill_state(k)
		var p = pos.call(int(k.b), int(k.t))
		var nb = _node_btn("ui_candado" if st == "locked" else ("sk_" + k.id if Art.has("sk_" + k.id) else k.icon), st, sel_skill == k.id, ns, func(): sel_skill = k.id; render_hub())
		nb.position = p - Vector2(ns, ns) / 2
		tree.add_child(nb)
		var badge = ""
		if st == "owned": badge = "st_comprada"
		elif st == "avail" and G.S.money >= k.cost: badge = "st_disponible"
		if badge != "" and Art.has(badge):
			var bi = img(badge, 18)
			bi.position = p + Vector2(ns * 0.2, ns * 0.12)
			tree.add_child(bi)
	for b in 4:
		var p = pos.call(b, 7)
		var open = _m_open(b)
		var mk = "ms_" + ["fuerza", "energia", "fortuna", "alcance"][b]
		var nb = _node_btn(mk if Art.has(mk) else D.MASTERY[b].icon, "avail" if open else "locked", sel_skill == "M%d" % b, ns + 6, func(): sel_skill = "M%d" % b; render_hub(), Color("#a77bff"))
		nb.position = p - Vector2(ns + 6, ns + 6) / 2
		tree.add_child(nb)
		var ml = G.m_lv(b)
		if ml:
			var l = panel(lbl(str(ml), 11, Color.WHITE, 800, HORIZONTAL_ALIGNMENT_CENTER, false), flat(Color("#7a4ad8"), Color(0, 0, 0, 0), 8, 3))
			l.position = p + Vector2(ns * 0.25, -ns * 0.62)
			tree.add_child(l)
		var bl = lbl(D.BRANCHES[b], 13, MUTED, 700, HORIZONTAL_ALIGNMENT_CENTER, false)
		bl.position = Vector2(p.x - 45, h - 18)
		bl.size = Vector2(90, 18)
		tree.add_child(bl)
	add(tree)
	# info
	var right = null
	var title = L("Árbol de habilidades", "Skill tree")
	var desc = L("Toca una habilidad para ver qué hace. Se pierden si te embargan la mina.", "Tap a skill to see what it does. You lose them if the mine gets seized.")
	if sel_skill.begins_with("M"):
		var b = int(sel_skill.substr(1))
		var m = D.MASTERY[b]
		var l = G.m_lv(b)
		var c = G.m_cost(b)
		title = "%s · %s %d" % [m.n, L("nivel", "level"), l]
		desc = ((L("Ahora: ", "Now: ") + D.mastery_d(b, l) + " · ") if l else "") + L("Siguiente: ", "Next: ") + D.mastery_d(b, l + 1)
		right = btn(D.fmt(c), "p", func(): G.buy_mast(b); render_hub(), 16, G.S.money >= c) if _m_open(b) else lbl(L("Completa la rama para abrirla", "Finish the branch to open it"), 13, MUTED, 600)
		if not _m_open(b): right.custom_minimum_size.x = 110
	else:
		var k = D.by_id("SKILLS", sel_skill)
		if k:
			var st = skill_state(k)
			title = k.n
			desc = k.d
			if st == "owned": right = lbl(L("Comprada", "Owned"), 16, GREEN, 800)
			elif st == "locked":
				right = lbl(L("Requiere ", "Requires ") + D.by_id("SKILLS", k.req).n, 13, MUTED, 600)
				right.custom_minimum_size.x = 110
			else: right = btn(D.fmt(k.cost), "p", func(): G.buy_skill(k.id); render_hub(), 16, G.S.money >= k.cost)
	add(info(title, desc, right))

func _node_btn(k: String, st: String, sel: bool, s: float, cb: Callable, ring := GOLD) -> Button:
	var b = Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_filter = Control.MOUSE_FILTER_PASS
	b.custom_minimum_size = Vector2(s, s)
	b.size = Vector2(s, s)
	var bc = ring if st == "owned" or sel else (GOLD_DIM if st == "avail" else LINE)
	var stl = flat(Color("#2a1d14") if st != "locked" else Color("#17110c"), bc, int(s / 2), 0, 3 if sel else 2)
	if st == "owned":
		stl.bg_color = Color("#4a3418")
	if sel:
		stl.shadow_color = Color(ring, 0.6)
		stl.shadow_size = 8
	for x in ["normal", "hover", "pressed", "focus", "hover_pressed"]:
		b.add_theme_stylebox_override(x, stl)
	var t = img(k, s - 10)
	t.position = Vector2(5, 5)
	t.size = Vector2(s - 10, s - 10)
	if st == "locked": t.modulate = Color(0.7, 0.7, 0.7)
	b.add_child(t)
	b.pressed.connect(cb)
	return b

class TreeView extends Control:
	var ui
	func _draw():
		var w = size.x
		var h = size.y
		var pos = func(b, t): return Vector2((12.5 + b * 25) / 100.0 * w, (93 - t * 11.6) / 100.0 * (h - 22))
		for k in D.SKILLS:
			if not k.get("req"): continue
			var p = D.by_id("SKILLS", k.req)
			var on = G.S.skills.has(k.req)
			draw_line(pos.call(int(p.b), int(p.t)), pos.call(int(k.b), int(k.t)), Color("#e9b24a") if on else Color("#4a3527"), 3.0 if on else 2.0, true)
		for b in 4:
			var open = ui._m_open(b)
			var a = pos.call(b, 6)
			var c = pos.call(b, 7)
			if open:
				draw_line(a, c, Color("#a77bff"), 3.0, true)
			else:
				draw_dashed_line(a, c, Color("#4a3527"), 2.0, 5.0)

# ---------------- tienda ----------------
func _shelf(title: String, items: Array) -> Array:
	var g = GridContainer.new()
	g.columns = 3
	g.add_theme_constant_override("h_separation", 6)
	g.add_theme_constant_override("v_separation", 6)
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for it in items: g.add_child(it)
	var rule = ColorRect.new()
	rule.color = Color("#4f3828")
	rule.custom_minimum_size = Vector2(0, 8)
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return [h3(title), g, rule]

func _shelf_box(parts: Array) -> Control:
	var v = vbox(4)
	for p in parts:
		for x in p: v.add_child(x)
	var st = flat(Color("#33251a"), Color("#4a3424"), 4, 10, 6)
	return panel(v, st)

func _item(thumb: Control, name: String, tag: String, tag_col: Color, sel: bool, cb: Callable, locked := false) -> Control:
	var v = vbox(2)
	thumb.custom_minimum_size = Vector2(92, 64)
	thumb.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	if locked: thumb.modulate = Color(0, 0, 0, 0.6)
	v.add_child(thumb)
	v.add_child(lbl(name, 14, TEXT, 700))
	var tg = panel(lbl(tag, 12, tag_col, 700, HORIZONTAL_ALIGNMENT_CENTER, false), flat(Color("#1c130c"), tag_col if tag_col != MUTED else LINE, 3, 4))
	tg.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(tg)
	var st = flat(Color(0.91, 0.7, 0.29, 0.14) if sel else Color(0, 0, 0, 0), Color(0, 0, 0, 0), 6, 3)
	var p = tap_panel(v, st, cb, flat(Color(0.91, 0.7, 0.29, 0.22), Color(0, 0, 0, 0), 6, 3))
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return p

class Thumb extends Control:
	var key = ""
	var pick = -1
	var ui
	func _draw():
		var fr = Art.tex("ui_marco")
		if fr: draw_texture_rect(fr, Rect2(Vector2.ZERO, size), false)
		if pick >= 0:
			ui.mv.c = self
			ui.mv.draw_pickaxe(size.x * 0.38, size.y * 0.33, -1.05, 0.48 * size.y / 64.0, pick)
			return
		var t = Art.tex(key) if Art.has(key) else Art.icon(key)
		if not t: return
		var ts = t.get_size()
		var k = min(size.x * 0.8 / ts.x, size.y * 0.86 / ts.y)
		var w = ts * k
		draw_texture_rect(t, Rect2((size - w) / 2, w), false)

func thumb(k: String, pick := -1) -> Thumb:
	var t = Thumb.new()
	t.key = k
	t.pick = pick
	t.ui = self
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t

var shop_sec = ""

## Tienda: primero tres botones grandes (Picos, Amuletos, Herramientas). Cada uno abre su sección
## completa y al tocar un objeto sale una ventanita con lo que hace, el precio y el botón de comprar.
func _page_shop() -> void:
	var S = G.S
	if shop_sec == "":
		add(h2(L("Herrería Bruno", "Bruno's Smithy")))
		var np = S.picks.size()
		var nt = S.trinkets.size()
		var nh = 0
		for t in D.TOOLS: nh += S.tools.get(t.id, 0)
		_shop_big("picos", "pico2", -1, L("Picos", "Pickaxes"), L("Pegan más fuerte. Tienes %d de %d.", "Hit harder. You own %d of %d.") % [np, D.PICKS.size()])
		_shop_big("amuletos", "tr_" + D.TRINKETS[0].id, -1, L("Amuletos", "Charms"), L("Te ayudan siempre. Tienes %d de %d.", "Always help you. You own %d of %d.") % [nt, D.TRINKETS.size()])
		_shop_big("herramientas", "tool_dinamita", -1, L("Herramientas", "Tools"), L("Se usan una vez en la mina. Tienes %d.", "Used once in the mine. You have %d.") % nh)
		return
	var back = link("‹ " + L("Tienda", "Shop"), func(): shop_sec = ""; hub_scroll.scroll_vertical = 0; render_hub(), GOLD, 18)
	back.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	add(back)
	var items = []
	var title = ""
	match shop_sec:
		"picos":
			title = L("Picos", "Pickaxes")
			for i in D.PICKS.size():
				var p = D.PICKS[i]
				var own = S.picks.has(i)
				var eq = S.pick == i
				var open = G.pick_open(i)
				var tag = L("Equipado", "Equipped") if eq else (L("Tuyo", "Yours") if own else (D.fmtS(p.price) if open else L("Zona %d", "Zone %d") % int(p.need)))
				items.append(_item(thumb("", i), p.n, tag, GREEN if eq else (MUTED if own or not open else GOLD), eq, func(): _shop_pop("p%d" % i), not open))
		"amuletos":
			title = L("Amuletos", "Charms")
			for t in D.TRINKETS:
				var own = S.trinkets.has(t.id)
				items.append(_item(thumb("tr_" + t.id if Art.has("tr_" + t.id) else t.icon), t.n, (L("Nivel ", "Level ") + str(G.tr_lv(t.id))) if own else D.fmt(t.price), GREEN if own else GOLD, false, func(): _shop_pop(t.id)))
		_:
			title = L("Herramientas", "Tools")
			for t in D.TOOLS:
				var n = S.tools.get(t.id, 0)
				items.append(_item(thumb("tool_" + t.id if Art.has("tool_" + t.id) else t.icon), t.n, (L("Tienes %d", "You have %d") % n) if n else D.fmt(G.tool_price(t)), GREEN if n else GOLD, false, func(): _shop_pop("t:" + t.id)))
	add(_shelf_box([_shelf(title, items)]))
	add(note(L("Toca un objeto para ver qué hace y comprarlo.", "Tap an item to see what it does and buy it.")))

func _shop_big(sec: String, icon_k: String, pick: int, name: String, sub: String) -> void:
	var th = thumb(icon_k, pick)
	th.custom_minimum_size = Vector2(110, 78)
	var t = vbox(4)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t.alignment = BoxContainer.ALIGNMENT_CENTER
	t.add_child(lbl(name, 24, GOLD, 800, HORIZONTAL_ALIGNMENT_LEFT))
	t.add_child(lbl(sub, 14, MUTED, 600, HORIZONTAL_ALIGNMENT_LEFT))
	var arrow = lbl("›", 34, GOLD, 800)
	arrow.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var row = hbox(12, [th, t, arrow], BoxContainer.ALIGNMENT_BEGIN)
	var p = tap_panel(row, flat(Color("#33251a"), Color("#6a4a2c"), 10, 12, 2), func(): shop_sec = sec; hub_scroll.scroll_vertical = 0; render_hub(), flat(Color("#45311f"), GOLD, 10, 12, 2))
	add(p)

## la ventanita de un objeto de la tienda
func _shop_pop(id: String) -> void:
	sel_shop = id
	var S = G.S
	var big: Control
	var name = ""
	var desc = ""
	var state = ""
	var action: Control = null
	var refresh = func(): render_hub(); _shop_pop(id)
	if id.begins_with("t:"):
		var t = D.by_id("TOOLS", id.substr(2))
		var n = S.tools.get(t.id, 0)
		var pr = G.tool_price(t)
		big = thumb("tool_" + t.id if Art.has("tool_" + t.id) else t.icon)
		name = t.n
		desc = t.d + L(" Se usa con su botón abajo en la mina, una vez por día.", " Use it with its button at the bottom of the mine, once per day.")
		state = L("Tienes %d de %d", "You have %d of %d") % [n, D.TOOL_MAX]
		action = btn(L("Lleno", "Full") if n >= D.TOOL_MAX else "%s  %s" % [L("Comprar", "Buy"), D.fmt(pr)], "p", func(): G.buy_tool(t.id); refresh.call(), 18, S.money >= pr and n < D.TOOL_MAX)
	elif id.length() == 2 and id[0] == "p" and id[1].is_valid_int():
		var i = int(id.substr(1))
		var p = D.PICKS[i]
		var own = S.picks.has(i)
		big = thumb("", i)
		name = p.n
		desc = L("%d de daño por golpe", "%d damage per hit") % p.dmg + ((L(" · +%d%% de área", " · +%d%% area") % round((p.rad - 1) * 100)) if p.get("rad") else "")
		if S.pick != i and S.pick >= 0 and S.pick < D.PICKS.size():
			desc += "\n" + L("Tu pico de ahora: %d de daño", "Your current pickaxe: %d damage") % D.PICKS[S.pick].dmg
		if S.pick == i:
			state = L("Lo traes equipado", "Equipped")
		elif own:
			state = L("Ya es tuyo", "You own it")
			action = btn(L("Equipar", "Equip"), "p", func(): G.equip(i); refresh.call(), 18)
		elif not G.pick_open(i):
			state = L("Precio: %s", "Price: %s") % D.fmtS(p.price)
			desc += "\n" + L("Es para la mina muy profunda: se abre al llegar a la zona %d.", "Made for the deep mine: unlocks when you reach zone %d.") % int(p.need)
		else:
			state = L("Precio: %s", "Price: %s") % D.fmtS(p.price)
			action = btn("%s  %s" % [L("Comprar", "Buy"), D.fmtS(p.price)], "p", func(): G.buy_pick(i); refresh.call(), 18, S.money >= p.price)
	else:
		var t = D.by_id("TRINKETS", id)
		if not t: return
		var own = S.trinkets.has(t.id)
		var lv = G.tr_lv(t.id)
		var top = own and t.get("max") and lv >= t.max
		var uc = G.tr_cost(t)
		big = thumb("tr_" + t.id if Art.has("tr_" + t.id) else t.icon)
		name = t.n
		if own:
			state = "%s %d%s" % [L("Nivel", "Level"), lv, ("/%d" % t.max) if t.get("max") else ""]
			desc = L("Ahora: ", "Now: ") + D.trinket_dl(t.id, lv) + ("" if top else "\n" + L("Siguiente: ", "Next: ") + D.trinket_dl(t.id, lv + 1))
			if top: state += " · " + L("al máximo", "maxed")
			else: action = btn("%s  %s" % [L("Mejorar", "Upgrade"), D.fmt(uc)], "p", func(): G.up_trinket(t.id); refresh.call(), 18, S.money >= uc)
		else:
			desc = t.d
			state = L("Precio: %s", "Price: %s") % D.fmt(t.price)
			action = btn("%s  %s" % [L("Comprar", "Buy"), D.fmt(t.price)], "p", func(): G.buy_trinket(t.id); refresh.call(), 18, S.money >= t.price)
	big.custom_minimum_size = Vector2(200, 140)
	big.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var kids = [big, h2(name), lbl(state, 16, GOLD, 700), rich("[center]%s[/center]" % desc, 16, TEXT, false)]
	if action:
		if action is Button and action.disabled:
			kids.append(lbl(L("Tienes %s", "You have %s") % D.fmt(S.money), 14, MUTED, 600))
		kids.append(center_btns([btn(L("Cerrar", "Close"), "s", hide_modal, 18), action]))
	else:
		kids.append(ok_btn(L("Cerrar", "Close"), hide_modal))
	show_modal(kids, 400)

# ---------------- minerales ----------------
func _page_ores() -> void:
	var n = G.unlocked_count()
	var st = G.stats()
	var zt = L("Rocas grandes %d%% · vetas %d%% · roca dorada %.1f%%", "Big rocks %d%% · veins %d%% · golden rock %.1f%%") % [round(st.bigChance * 100), round(st.veinChance * 100), st.goldenChance * 100]
	if st.get("rainbow", 0): zt += L(" · veta arcoíris %.1f%%", " · rainbow vein %.1f%%") % (st.rainbow * 100)
	zt += L(". Paga facturas para bajar de zona.", ". Pay bills to go down a zone.")
	add(info(L("Zona %d: %s", "Zone %d: %s") % [G.zone_idx() + 1, G.zone_name()], zt))
	var items = []
	for i in min(D.ORES.size(), max(9, n + 2)):
		var o = D.ORES[i]
		var open = i < n
		var tag = ("HP %d" % o.hp) if open else ((L("Factura #%d", "Bill #%d") % i) if i < 9 else L("Más hondo", "Deeper"))
		items.append(_item(thumb(o.id), o.n if open else "???", tag, MUTED, hub_sel_ore == i, func(): hub_sel_ore = i; render_hub(), not open))
	add(_shelf_box([_shelf(L("Minerales de la mina", "Ores in the mine"), items)]))
	var o = D.ORES[hub_sel_ore]
	if hub_sel_ore < n:
		var bits = []
		for l in o.loot: bits.append("%s-%s (%d%%)" % [str(l[0]), str(l[1]), round(l[2] * 100)])
		add(info("%s · %d HP" % [o.n, o.hp], o.desc + " " + L("Botín: ", "Loot: ") + ", ".join(bits), null, img("bt_" + o.id, 44)))
	else:
		add(info(L("Bloqueado", "Locked"), (L("Paga la factura #%d para que este mineral aparezca en la mina.", "Pay bill #%d so this ore shows up in the mine.") % hub_sel_ore) if hub_sel_ore < 9 else L("Rompe el corazón de la montaña y sigue pagando facturas para bajar más hondo.", "Break the heart of the mountain and keep paying bills to dig deeper.")))

# ---------------- vitrina ----------------
func _slot(k: String, nm: String, img_k: String, gl: Color, cb = null, dark_leg := false) -> Control:
	var t = G.META.get("tro", {})
	var e = t.get(k)
	if cb != null:
		e = G.META.get("leg", {}).get(k)
	var v = vbox(1)
	var im = img(img_k, 52)
	if not e:
		im.modulate = Color(0, 0, 0, 0.55) if not dark_leg else Color(0.1, 0.1, 0.15, 0.7)
	v.add_child(im)
	v.add_child(lbl(nm if e else "???", 13, gl.lightened(0.2) if (e and cb != null) else (TEXT if e else MUTED), 800))
	v.add_child(lbl(("×" + D.fmt(e.n).substr(1)) if e else " ", 12, GOLD, 700))
	if e and cb != null:
		v.add_child(lbl(L("Toca para ver", "Tap to view"), 10, MUTED, 600))
	elif e and e.get("best", 0):
		v.add_child(lbl(L("Récord", "Best") + ": " + D.fmtS(e.best), 10, MUTED, 600))
	var st = flat(Color("#1d140e"), Color(gl, 0.7) if e else LINE, 8, 6)
	if e:
		st.shadow_color = Color(gl, 0.25)
		st.shadow_size = 6
	if cb != null and e:
		var tp = tap_panel(v, st, cb)
		tp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		return tp
	var p = panel(v, st)
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return p

func _grid(items: Array, cols := 3) -> GridContainer:
	var g = GridContainer.new()
	g.columns = cols
	g.add_theme_constant_override("h_separation", 8)
	g.add_theme_constant_override("v_separation", 8)
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for it in items: g.add_child(it)
	return g

func _page_vitrina() -> void:
	var t: Dictionary = G.META.get("tro", {})
	var found = 0
	for o in D.ORES: if t.has(o.id): found += 1
	for x in D.TRO_SPECIAL: if t.has(x[0]): found += 1
	for B in D.BOSSES: if t.has("jefe_" + B.id): found += 1
	found += G.leg_owned()
	var all = D.ORES.size() + D.TRO_SPECIAL.size() + D.BOSSES.size() + D.LEGENDS.size()
	var total = 0
	for e in t.values(): total += e.n
	add(h2(L("Sala de trofeos", "Trophy room")))
	add(note(L("%d de %d en la vitrina · %s rocas rotas en total", "%d of %d in the showcase · %s rocks broken in total") % [found, all, D.fmt(total).substr(1)]))
	var bar = Bar.new()
	bar.frac = float(found) / all
	bar.custom_minimum_size = Vector2(0, 10)
	add(bar)
	add(lbl(L("· Piedras legendarias ·", "· Legendary stones ·"), 18, Color("#ffe08a"), 800))
	add(note((L("Tienes %d de %d. Son rarísimas: pueden brotar en cualquier roca de la mina profunda, pero casi nunca pasa.", "You have %d of %d. They are extremely rare: they can appear in any rock of the deep mine, but it almost never happens.") % [G.leg_owned(), D.LEGENDS.size()]) if G.S and G.S.get("won", false) else L("Solo aparecen después de vencer al Corazón de la Montaña, y casi nunca.", "They only appear after you beat the Heart of the Mountain, and almost never."), MUTED, 15))
	var legs = []
	for Lg in D.LEGENDS:
		legs.append(_slot(Lg.id, Lg.n, "leg_" + Lg.id, Color(Lg.hex), func(): show_legend(Lg.id, 0, false, false), true))
	add(_grid(legs))
	add(h3(L("Minerales", "Ores")))
	add(_grid(D.ORES.map(func(o): return _slot(o.id, o.n, "bt_" + o.id, Color(o.fleck if o.get("fleck") else "#d8cbb8")))))
	add(h3(L("Piezas especiales", "Special pieces")))
	add(_grid(D.TRO_SPECIAL.map(func(x): return _slot(x[0], x[1], x[0], Color(x[2])))))
	add(h3(L("Jefes derrotados", "Bosses defeated")))
	add(_grid(D.BOSSES.map(func(B): return _slot("jefe_" + B.id, B.n, "jefe_" + B.id if Art.has("jefe_" + B.id) else D.ORES[int(B.ore)].id, Color(B.hex)))))
	add(note(L("Los trofeos se quedan aunque pierdas la mina. Cada mineral que rompes suma a su vitrina.", "Trophies stay even if you lose the mine. Every ore you break adds to its case.")))

# ---------------- vagonetas ----------------
var bet_pct = 50

func _page_gamble() -> void:
	var gv = load("res://scripts/gamble_view.gd").new()
	gv.ui = self
	gamble_view = gv
	gv.custom_minimum_size = Vector2(body_w(), 150)
	var g = G.gamble
	var used = G.S.get("gambleDay", 0) == G.S.day
	add(gv)
	if g and g.phase != "idle":
		var t = (L("¡Ganaste %s!", "You won %s!") % D.fmt(g.bet * 2) if g.win else L("Perdiste %s", "You lost %s") % D.fmt(g.bet)) if g.phase == "reveal" else (L("¿Dónde quedó la esmeralda?", "Where's the emerald?") if g.phase == "pick" else L("Apuesta: ", "Bet: ") + D.fmt(g.bet))
		add(lbl(t, 28, GOLD, 800))
		if g.phase == "reveal":
			add(center_btns([btn(L("Listo", "Done"), "p", func(): G.gamble = {"pct": g.pct, "phase": "idle"}; render_hub())]))
		gv.sync(g)
		return
	gv.sync(null)
	var pct = bet_pct
	var bet = max(0, floor(G.S.money * pct / 100.0))
	add(note(L("Una esmeralda va dentro de una vagoneta. Las revuelven y tú adivinas dónde quedó. Si aciertas, doblas tu apuesta.", "An emerald goes inside a cart. They get shuffled and you guess where it ended up. Guess right and you double your bet."), TEXT))
	var big = add(lbl(D.fmt(bet), 34, GOLD, 800))
	var sl = HSlider.new()
	sl.min_value = 10
	sl.max_value = 100
	sl.step = 5
	sl.value = pct
	sl.editable = not used
	sl.custom_minimum_size = Vector2(0, 32)
	var gi = Art.icon("gem").get_image()
	gi.resize(26, 26, Image.INTERPOLATE_LANCZOS)
	var gt = ImageTexture.create_from_image(gi)
	sl.add_theme_icon_override("grabber", gt)
	sl.add_theme_icon_override("grabber_highlight", gt)
	var track = flat(Color(0, 0, 0, 0.55), LINE, 6, 0)
	track.content_margin_top = 4
	track.content_margin_bottom = 4
	sl.add_theme_stylebox_override("slider", track)
	var fill = flat(GOLD_DIM, Color(0, 0, 0, 0), 6, 0)
	fill.content_margin_top = 4
	fill.content_margin_bottom = 4
	sl.add_theme_stylebox_override("grabber_area", fill)
	sl.add_theme_stylebox_override("grabber_area_highlight", fill)
	add(sl)
	var prize = add(note(L("Posible premio: %s (%d%% de tus ahorros)", "Possible prize: %s (%d%% of your savings)") % [D.fmt(bet * 2), pct]))
	var go = btn(L("Mañana otra vez", "Again tomorrow") if used else L("Empezar", "Start"), "p", func(): _gamble_go(), 18, not used and bet >= 10)
	sl.value_changed.connect(func(v):
		bet_pct = int(v)
		var bb = max(0, floor(G.S.money * bet_pct / 100.0))
		big.text = D.fmt(bb)
		prize.text = "[center]" + L("Posible premio: %s (%d%% de tus ahorros)", "Possible prize: %s (%d%% of your savings)") % [D.fmt(bb * 2), bet_pct] + "[/center]"
		go.disabled = used or bb < 10)
	add(center_btns([go]))

func _gamble_go() -> void:
	if not G.gamble_start(bet_pct): return
	render_hub()
	_run_gamble()

func _run_gamble() -> void:
	var g = G.gamble
	g.phase = "drop"
	if gamble_view: gamble_view.sync(g)
	await get_tree().create_timer(0.6).timeout
	g.phase = "shuffle"
	if gamble_view: gamble_view.sync(g)
	await get_tree().create_timer(0.3).timeout
	var swaps = 9 + D.randi_r(0, 3)
	for n in swaps:
		var a = D.randi_r(0, 2)
		var b = D.randi_r(0, 2)
		while b == a: b = D.randi_r(0, 2)
		var ca = g.slots.find(a)
		var cb = g.slots.find(b)
		g.slots[ca] = b
		g.slots[cb] = a
		var speed = max(0.14, 0.3 - n * 0.015)
		if tab != "vagonetas" or not gamble_view: return
		gamble_view.move(g, speed)
		Snd.tone(300 + n * 20, 0.05, "square", 0.02)
		await get_tree().create_timer(speed + 0.03).timeout
	if tab != "vagonetas": return
	g.phase = "pick"
	render_hub()

func cart_pick(ci: int) -> void:
	if G.gamble and G.gamble.phase == "pick":
		G.gamble_pick(ci)
		render_hub()

# ---------------- diario ----------------
func _jsec(title: String, sub: String, body: Control) -> Control:
	var v = vbox(6)
	v.add_child(lbl(title, 20, GOLD, 800, HORIZONTAL_ALIGNMENT_LEFT))
	if sub != "": v.add_child(rich(sub, 14, MUTED, false))
	if body: v.add_child(body)
	return panel(v, flat(Color("#1d140e"), LINE, 10, 12))

func chip(html: String, got: bool, ic := "") -> Control:
	var t = (ii(ic, 20) + " " if ic != "" else "") + html
	var r = rich(t, 13, TEXT if got else MUTED, false)
	r.fit_content = true
	r.autowrap_mode = TextServer.AUTOWRAP_OFF if html.length() < 26 else TextServer.AUTOWRAP_WORD_SMART
	r.size_flags_horizontal = Control.SIZE_FILL
	var p = panel(r, flat(Color("#2a1d14") if got else Color("#17110c"), GOLD_DIM if got else LINE, 6, 6))
	return p

func flow(kids: Array) -> HFlowContainer:
	var f = HFlowContainer.new()
	f.add_theme_constant_override("h_separation", 6)
	f.add_theme_constant_override("v_separation", 6)
	f.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for k in kids: f.add_child(k)
	return f

func _page_journal() -> void:
	var M = G.META
	var medals = []
	for a in D.ACHIEVEMENTS:
		var got = M.ach.get(a.id, false)
		var v = vbox(1)
		var im = img("lg_" + a.id if got else "lg_gris", 46)
		v.add_child(im)
		v.add_child(lbl(a.n, 13, TEXT if got else MUTED, 800))
		v.add_child(lbl(a.d, 11, MUTED, 600))
		var p = panel(v, flat(Color("#2a1d14") if got else Color(0, 0, 0, 0), GOLD_DIM if got else Color(0, 0, 0, 0), 8, 4))
		p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if not got: p.modulate.a = 0.7
		medals.append(p)
	add(_jsec(L("Logros · %d de %d", "Achievements · %d of %d") % [M.ach.size(), D.ACHIEVEMENTS.size()], L("Cada logro nuevo te da 3% de la factura actual. Retos diarios cumplidos: ", "Each new achievement gives you 3% of the current bill. Daily challenges done: ") + str(M.get("retos", 0)) + ".", _grid(medals)))
	var syn = vbox(4)
	for x in D.SYNERGIES:
		var got = M.syn.get(x.id, false)
		var req = []
		for id in x.req: req.append(D.by_id("CARDS", id).n)
		syn.add_child(rich("%s %s[b]%s[/b]: %s" % [ii("sg_" + x.id, 22), "✓ " if got else "", x.n, " + ".join(req)], 14, TEXT if got else MUTED, false, GOLD if got else null))
	add(_jsec(L("Sinergias", "Synergies"), L("Junta estas dos cartas y se activa un bonus extra.", "Collect these two cards and an extra bonus kicks in."), syn))
	var ch = vbox(6)
	for c in D.CHARS:
		var on = not c.has("ok") or M.chars.get(c.id, false)
		var pic = img(G.char_key(c.id), 34, 40)
		if not on: pic.modulate = Color(0, 0, 0, 0.7)
		var r = rich(("[b]%s[/b]: %s" % [c.n, c.d]) if on else ("[b]%s[/b]: %s" % [L("Bloqueado", "Locked"), c.req]), 14, TEXT if on else MUTED, false)
		ch.add_child(hbox(8, [pic, r], BoxContainer.ALIGNMENT_BEGIN))
	add(_jsec(L("Mineros", "Miners"), L("Se eligen al empezar una partida nueva.", "You pick one when starting a new run."), ch))
	var col = vbox(10)
	for c in D.COLLECTION:
		var done = c.items.all(func(it): return M.col.get(it, false))
		var head = hbox(8, [], BoxContainer.ALIGNMENT_BEGIN)
		if Art.has("colb_" + c.id):
			var cb = img("colb_" + c.id, 32)
			if not done: cb.modulate = Color(0.3, 0.3, 0.3)
			head.add_child(cb)
		head.add_child(rich("[b]%s[/b] [color=#a8977f]· %s: %s[/color]" % [c.n, L("completa", "complete") if done else L("al completarla", "when complete"), c.bonus], 15, TEXT, false))
		col.add_child(head)
		var chips = []
		for it in c.items:
			var got = M.col.get(it, false)
			chips.append(chip(it if got else "???", got, G.col_art(it)))
		col.add_child(flow(chips))
	add(_jsec(L("Colección", "Collection"), L("Fósiles y monedas salen muy de vez en cuando al romper rocas. Se quedan aunque pierdas la mina.", "Fossils and coins show up once in a while when you break rocks. They stay even if you lose the mine."), col))
	var notes = vbox(8)
	var nn = int(M.get("notes", 0))
	if nn == 0:
		notes.add_child(note(L("Todavía no encuentras notas. A veces salen al romper rocas.", "You haven't found any notes yet. Sometimes they turn up when you break rocks.")))
	for i in range(nn - 1, -1, -1):
		notes.add_child(jnote("[b]%s %d.[/b] %s" % [L("Nota", "Note"), i + 1, D.NOTES[i]]))
	add(_jsec(L("Diario del abuelo · %d de %d", "Grandpa's journal · %d of %d") % [nn, D.NOTES.size()], "", notes))
