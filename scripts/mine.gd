extends "res://scripts/state.gd"
## La mina: rocas, golpes, botín, sorpresas y jefes. El dibujo está en mine_view.gd.

var V = {"w": 360.0, "h": 640.0, "u": 1.0, "fx": 18.0, "fy": 77.0, "fw": 324.0, "fh": 518.0}
var clock = 0.0
var FX = {}
var motes = []
var hit_stop = 0.0
var aim = {"x": 0.0, "y": 0.0, "show": false}
var pressing = false
var swing_t = 1.0
var auto_t = 0.0
var vein_id = 0

func _ready() -> void:
	super._ready()
	reset_fx()

func reset_fx() -> void:
	FX = {"beams": [], "sp": [], "parts": [], "texts": [], "coins": [], "rings": [], "holes": [], "lights": [], "twinkles": [], "shake": 0.0, "banner": null, "flash": null, "gain": null, "relic": null, "skull": null, "legCine": null}

func set_view(w: float, h: float) -> void:
	var old = [V.get("fx", 0.0), V.get("fy", 0.0), V.get("fw", 0.0), V.get("fh", 0.0), V.get("u", 0.0)]
	V.w = w
	V.h = h
	# pantalla ancha (PC): la mina va en una columna al centro con la forma del fondo (720x1080)
	V.wide = w > h * 0.8
	V.u = min(min(w, h * 0.6667), h) / 360.0 if V.wide else min(w, h) / 360.0
	var top: float = max(64, h * 0.12)
	var side: float = max(16, w * 0.05)
	var bot: float = max(28, h * 0.07)
	V.fx = side; V.fy = top; V.fw = w - side * 2; V.fh = h - top - bot
	fit_floor()
	# si cambias el tamaño de la ventana a media partida, las rocas se acomodan dentro de la mina nueva
	if T and old[2] > 0 and old[3] > 0 and old[4] > 0:
		var ku: float = V.u / old[4]
		for o in T.ores:
			o.x = V.fx + (o.x - old[0]) / old[2] * V.fw
			o.y = V.fy + (o.y - old[1]) / old[3] * V.fh
			o.r *= ku
		for m in T.get("moles", []):
			m.tgt = null; m.dig = 0.0
			m.x = V.fx + (m.x - old[0]) / old[2] * V.fw
			m.y = V.fy + (m.y - old[1]) / old[3] * V.fh

# Dónde está el piso de tierra en cada fondo (fracciones de la altura de la imagen 720x1080):
# arriba = donde acaba la pared, abajo = donde empiezan las rocas del borde, esquina = rocas de los lados.
const FLOOR_BAND = {
	"mina": [0.25, 0.80, 0.70], "alien": [0.25, 0.72, 0.68], "ciudad": [0.28, 0.80, 0.75],
	"cristal": [0.27, 0.80, 0.72], "lava": [0.26, 0.88, 0.86], "luna": [0.23, 0.90, 0.86],
	"nucleo": [0.26, 0.85, 0.80], "vacio": [0.33, 0.93, 0.93]}
var floor_corner := 0.0

var full_floor := false  # pruebas: usar todo el campo como antes
## dónde va el dibujo del fondo: tapando la pantalla, o en pantalla ancha a lo alto en una columna al centro
func bg_rect(aw0: float, ah0: float) -> Rect2:
	var k: float = (V.h / ah0) if V.get("wide", false) else max(V.w / aw0, V.h / ah0)
	var aw: float = aw0 * k
	var ah: float = ah0 * k
	return Rect2((V.w - aw) / 2, (V.h - ah) / 2, aw, ah)

## fondo horizontal para PC (fondo_<paisaje>_pc), si existe y la pantalla es ancha
func pc_bg() -> String:
	if not V.get("wide", false): return ""
	var k: String = "fondo_%s_pc" % (biome() if S else "mina")
	return k if Art.has(k) else ""

## piso de tierra en los fondos de PC (fracciones de la imagen): x0, x1, y0, y1
const PC_FLOOR = {"mina": [0.13, 0.87, 0.50, 0.94],
	"lava": [0.18, 0.82, 0.40, 0.92], "cristal": [0.15, 0.80, 0.40, 0.94], "ciudad": [0.18, 0.82, 0.33, 0.85],
	"alien": [0.18, 0.85, 0.45, 0.80], "nucleo": [0.15, 0.82, 0.32, 0.78], "vacio": [0.07, 0.93, 0.45, 0.95],
	"luna": [0.07, 0.93, 0.28, 0.95]}

func pc_rect(aw0: float, ah0: float) -> Rect2:
	var k: float = max(V.w / aw0, V.h / ah0)
	return Rect2((V.w - aw0 * k) / 2, (V.h - ah0 * k) / 2, aw0 * k, ah0 * k)

func fit_floor() -> void:
	if full_floor:
		return
	var w: float = V.w
	var h: float = V.h
	var bm: String = biome() if S else "mina"
	var pk: String = pc_bg()
	if pk != "":
		var t = Art.tex(pk)
		var r: Rect2 = pc_rect(t.get_width(), t.get_height())
		var fb: Array = FLOOR_BAND.get(bm, FLOOR_BAND.mina)
		var f: Array = PC_FLOOR.get(bm, [0.07, 0.93, fb[0] + 0.02, fb[1]])
		V.fx = max(r.position.x + f[0] * r.size.x, 16.0)
		V.fw = min(r.position.x + f[1] * r.size.x, w - 16.0) - V.fx
		V.fy = max(max(64, h * 0.12), r.position.y + f[2] * r.size.y)
		V.fh = max(120 * V.u, min(h - 20.0, r.position.y + f[3] * r.size.y) - V.fy)
		floor_corner = h * 10.0
		return
	var band: Array = FLOOR_BAND.get(bm, FLOOR_BAND.mina)
	# el fondo se pinta tapando toda la pantalla (como en mine_view); en pantalla ancha, en una columna al centro
	var br: Rect2 = bg_rect(720, 1080)
	var ah: float = br.size.y
	var oy: float = br.position.y
	if V.get("wide", false):
		var side: float = br.size.x * 0.06
		V.fx = br.position.x + side
		V.fw = br.size.x - side * 2
	var top: float = max(max(64, h * 0.12), oy + band[0] * ah)
	var bot_y: float = min(h - max(28, h * 0.07), oy + band[1] * ah)
	V.fy = top
	V.fh = max(120 * V.u, bot_y - top)
	floor_corner = oy + band[2] * ah

# ganchos de las builds de cartas (los llena builds.gd)
func build_day_start() -> void: pass
func build_swing_pre(_x: float, _y: float, _boom: bool) -> Dictionary: return {"r": 1.0, "d": 1.0, "boom": false}
func build_on_hit(_x: float, _y: float, _targets: Array, _direct: Dictionary, _dmg: float) -> void: pass
func build_value(_o: Dictionary, value: float) -> float: return value
func build_on_break(_o: Dictionary, _value: float) -> void: pass
func build_gasproof(_o := {}) -> bool: return false
func build_tick(_dt: float) -> void: pass
func build_weak() -> bool: return false
func build_nocap() -> bool: return false
func build_pierce() -> bool: return false
func build_dmg_mod(_o: Dictionary) -> float: return 1.0
func build_coin_speed() -> float: return 1.0
func build_coins_spawned(_n: int) -> void: pass
func build_coin(_c: Dictionary, _dt: float) -> void: pass

func blast_reset() -> void: pass

func stop_t(t: float) -> void:
	hit_stop = max(hit_stop, t)

func text_fx(x: float, y: float, t: String, c, life: float, size: float, extra := {}) -> void:
	var d = {"x": x, "y": y, "t": t, "c": c if c is Color else Color(c), "life": life, "max": life, "size": size}
	d.merge(extra)
	FX.texts.append(d)

func banner(t: String, life: float, big := false) -> void:
	FX.banner = {"t": t, "life": life, "max": life, "big": big}

func flash(c: String, a: float) -> void:
	FX.flash = {"c": D.rgb(c), "a": a}

func part(d: Dictionary) -> void:
	if d.has("c") and d.c is String:
		d.c = D.css(d.c)
	d.max = d.life
	FX.parts.append(d)

func fever_col() -> Color:
	if T.streak >= 40:
		return D.hsl(fmod(clock * 200, 360), 90, 60)
	return Color("#ff5a2a") if T.streak >= 24 else Color("#ffa02a")

func hex_rgb(h) -> String:
	var c = Color(h)
	return "%d,%d,%d" % [int(c.r8), int(c.g8), int(c.b8)]

func confetti(n: int) -> void:
	for i in n:
		part({"x": D.rand(V.fx, V.fx + V.fw), "y": D.rand(V.fy - 30 * V.u, V.fy + V.fh * 0.3), "z": 0.0, "vx": D.rand(-40, 40) * V.u, "vy": D.rand(70, 170) * V.u, "vz": 0.0, "float": true, "conf": true, "rot": D.rand(0, 6.28), "c": D.hsl(D.rand(0, 360), 85, 60), "s": D.rand(3, 6) * V.u, "life": D.rand(1.6, 2.6)})

## efecto pintado: k base + número al azar (fx_imp1..4)
func fxs(k: String, x: float, y: float, o := {}) -> void:
	var i = D.randi_r(1, o.get("n", 1))
	var kk = ""
	if Art.has(k + str(i)): kk = k + str(i)
	elif Art.has(k): kk = k
	if kk == "" or FX.sp.size() > 60:
		return
	var life: float = o.get("life", 0.35)
	FX.sp.append({"k": kk, "x": x, "y": y, "s": o.get("s", 60.0), "life": life, "max": life, "rot": o.get("rot", D.rand(0, 6.28)), "vr": o.get("vr", D.rand(-2, 2)), "vy": o.get("vy", 0.0), "col": Color(o.col) if o.has("col") else null, "add": o.get("add", true), "grow": o.get("grow", 0.5)})

func ore_tex_key(o: Dictionary) -> String:
	var ore = D.ORES[o.type]
	if o.get("boss"):
		var bk: String = "jefe_" + D.BOSSES[o.bi].id
		return bk if Art.has(bk) else ore.id
	if o.get("heart"): return "corazon"
	if o.get("rainbow"): return "arcoiris"
	if o.get("golden"): return "dorada"
	if o.get("gas"): return "gas"
	if o.get("cursed"): return "maldita"
	if o.get("lead"): return "plomo"
	if ore.id == "piedra" and o.shape.v:
		return "piedra" + str(o.shape.v + 1)
	return ore.id

## pedazos de roca, destello y pausa al romper
## pedacito pintado del mineral de la roca (ch_ o ch2_), o "" si no hay
func chunk_key(o: Dictionary) -> String:
	var ore = D.ORES[o.type]
	var k: String = "ch_piedra" if (o.get("gas") or o.get("lead")) else ("ch_maldita" if o.get("cursed") else ("ch_oro" if o.get("golden") else ("" if (o.get("rainbow") or o.get("heart")) else "ch_" + ore.id)))
	if k == "": k = ["ch_rubi", "ch_esmeralda", "ch_diamante", "ch_oro", "ch_plata"][randi() % 5]
	var k2 = k.replace("ch_", "ch2_")
	if randf() < 0.5 and Art.has(k2): k = k2
	return k if Art.has(k) else ""

func break_fx(o: Dictionary, tier: int) -> void:
	var ore = D.ORES[o.type]
	var u: float = V.u
	var col = null if o.get("rainbow") else ("#c9962a" if o.get("golden") else ore.col)
	var chk = "ch_piedra" if (o.get("gas") or o.get("lead")) else ("ch_maldita" if o.get("cursed") else ("ch_oro" if o.get("golden") else (null if (o.get("rainbow") or o.get("heart")) else "ch_" + ore.id)))
	var gems = ["ch_rubi", "ch_esmeralda", "ch_diamante", "ch_oro", "ch_plata"]
	for i in 7:
		var a = D.rand(0, 6.28)
		var sp = D.rand(120, 320) * u
		var ck0: String = chk if chk else gems[i % gems.size()]
		var ck = ck0
		var ck2 = ck0.replace("ch_", "ch2_")
		if randf() < 0.5 and Art.has(ck2): ck = ck2
		if not Art.has(ck): ck = ""
		part({"img": ck, "x": o.x, "y": o.y, "z": o.r * 0.5, "vx": cos(a) * sp, "vy": sin(a) * sp * 0.7, "vz": D.rand(220, 440) * u, "c": D.shade(col, D.rand(0.75, 1.15)) if col else D.hsl(D.rand(0, 360), 70, 60), "life": 1.3, "s": o.r * D.rand(0.2, 0.34), "shard": true, "rot": D.rand(0, 6.28), "vr": D.rand(-12, 12)})
	var lc: String = "255,255,255" if o.get("rainbow") else ("255,210,90" if (o.get("golden") or tier == 2) else (hex_rgb(ore.fleck) if ore.get("fleck") else "255,230,190"))
	FX.lights.append({"x": o.x, "y": o.y, "r": o.r * (6.0 if o.get("rainbow") else (4.5 if (tier == 2 or o.get("golden")) else 2.6)), "life": 0.3, "max": 0.3, "c": D.rgb(lc)})
	FX.rings.append({"x": o.x, "y": o.y, "r": o.r * 2, "life": 0.3, "max": 0.3})
	if o.get("rainbow"):
		stop_t(0.28); flash("255,255,255", 0.7); confetti(70)
	elif o.get("golden") or tier == 2:
		stop_t(0.14); flash("255,210,90", 0.35)
		# pepitas de oro en vez de confeti
		for i in 14:
			var a = D.rand(0, 6.28)
			var sp = D.rand(140, 360) * u
			part({"img": "ch_oro2" if (randf() < 0.5 and Art.has("ch_oro2")) else "ch_oro", "x": o.x, "y": o.y, "z": o.r * 0.5, "vx": cos(a) * sp, "vy": sin(a) * sp * 0.7, "vz": D.rand(260, 520) * u, "c": "#ffd25a", "life": 1.2, "s": D.rand(3, 6) * u, "shard": true, "rot": D.rand(0, 6.28), "vr": D.rand(-14, 14)})
	else:
		stop_t(0.035)

func make_shape() -> Dictionary:
	var clods = []
	for i in 7:
		clods.append({"a": (i / 7.0) * 6.28 + D.rand(-0.3, 0.3), "s": D.rand(0.08, 0.15), "l": randf() < 0.5})
	return {"clods": clods, "v": D.randi_r(0, 5), "cr": D.rand(0, 6.28), "flip": D.randi_r(0, 7)}

func spawn_ore(list: Array, type_idx = null, pop_in := true, delay := 0.0, opt := {}):
	var u: float = V.u
	var in_mine = mode == "mine" and pop_in
	var gas: bool
	if opt.has("gas"):
		gas = opt.gas
	else:
		gas = in_mine and S and S.day >= 2 and not opt.get("vein", 0) and randf() < (T.st.gasChance if T else 0.06)
	var st0: Dictionary = T.st if T else {"bigChance": 0.04, "goldenChance": 0.0}
	var golden: bool = not gas and (opt.golden if opt.has("golden") else (in_mine and randf() < st0.goldenChance))
	var type: int = 0 if gas else (int(type_idx) if type_idx != null else pick_ore_type())
	var rs = randf()
	var sz: Dictionary
	if opt.has("size"):
		sz = opt.size
	else:
		sz = D.SIZES[2] if rs < st0.bigChance else (D.SIZES[0] if rs < st0.bigChance + 0.35 else D.SIZES[1])
	var r: float = (21 + min(type, 8) * 1.6) * u * sz.r * D.rand(0.95, 1.05) * rock_k
	var x = 0.0
	var y = 0.0
	var gap: float = (2 if opt.get("vein", 0) else 10) * u
	var free = func(px: float, py: float) -> bool:
		if not (px > V.fx + r and px < V.fx + V.fw - r and py > V.fy + r * 0.8 and py < V.fy + V.fh - r * 0.6):
			return false
		# en las esquinas de abajo las rocas del borde suben más
		var side_w: float = V.fw * 0.22
		if (px < V.fx + side_w or px > V.fx + V.fw - side_w) and py > floor_corner - r * 0.6:
			return false
		for o in list:
			if Vector2(o.x - px, (o.y - py) * 1.3).length() < o.r + r + gap:
				return false
		return true
	if opt.has("x"):
		x = opt.x; y = opt.y
		if not free.call(x, y):
			return null
	else:
		var tries = 0
		while true:
			x = D.rand(V.fx + r * 1.2, V.fx + V.fw - r * 1.2)
			y = D.rand(V.fy + r, V.fy + V.fh - r * 0.8)
			tries += 1
			if tries >= 40 or free.call(x, y):
				break
		if tries >= 40 and not free.call(x, y):
			return null
	var si: int = D.SIZES.find(sz)
	var hp: float = max(1, round(D.ORES[type].hp * sz.hp))
	var loot: float = sz.loot
	if in_mine and T and T.st and not gas:
		var hits: int = ([1, 2, 3] if type == 0 else [2, 3, 5])[si] + (1 if (type and type == unlocked_count() - 1) else 0)
		hp = max(hp, T.st.dmg * (hits - 1) + 1)
	if in_mine and not gas and S.bill.get("boss") == "duras": hp = round(hp * 1.4)
	if gas: hp = 2
	if golden:
		hp = round(hp * 1.5)
		loot *= st0.get("goldenLoot", 5)
	var over: int = max(0, depth() + 9 - D.ORES.size()) if in_mine else 0
	if over and not gas:
		hp = round(hp * pow(1.3, over))
		loot *= pow(1.7, over)
	var d: int = depth() if in_mine else 0
	var bad = null
	if d and not gas and not golden:
		if opt.has("bad"):
			bad = opt.bad
		elif not opt.get("vein", 0):
			var pb: float = min(0.2, 0.05 + 0.012 * d)
			var rb := randf()
			if rb < pb * 0.3: bad = "cursed"
			elif rb < pb * 0.8: bad = "lead"
	if bad == "cursed": hp = max(1, round(hp * 0.3))
	if bad == "lead": hp = round(hp * 6)
	var o = {"type": type, "x": x, "y": y, "z": 0.0, "r": r, "hp": hp, "max": hp, "loot": loot, "size": sz.n, "gas": gas, "golden": golden, "vein": opt.get("vein", 0), "shape": make_shape(), "flash": 0.0, "squash": 0.0, "shake": 0.0, "pop": -delay if pop_in else 1.0, "dusted": not pop_in}
	if bad:
		o[bad] = true
	if in_mine and S.get("won", false) and T and not T.get("legDone", false) and not gas and not bad and not golden and not opt.get("vein", 0) and not opt.has("size") and randf() < D.LEG_P:
		T.legDone = true
		o.legend = leg_roll()
		o.r *= 1.2
		o.loot = 60
		o.hp = max(hp, round(T.st.dmg * 6 + 1)); o.max = o.hp
		banner(D.L("✦ Algo legendario brilla ✦", "✦ Something legendary shines ✦"), 2, true)
		FX.flash = {"c": D.rgb(D.LEGENDS[o.legend].glow), "a": 0.45}
		FX.shake = 8
		var fs = [523, 659, 784, 1047, 1319]
		for i in 5:
			Snd.later(0.3 + i * 0.12, func(): Snd.tone(fs[i], 0.22, "triangle", 0.05))
		buzz(30)
	if in_mine and not gas and not bad and not golden and not opt.get("vein", 0) and not o.has("legend"):
		var bm = biome()
		o.ph = D.rand(0, 6.28)
		if bm == "ciudad" and randf() < 0.4: o.glyph = D.randi_r(0, 2)
		if bm == "lava": o.heat = 0.0
		if bm == "vacio": o.vd = true
		if bm == "alien" and not opt.has("size") and randf() < 0.14:
			o.plant = true
			o.hp = 1.0; o.max = 1.0
			o.r *= 0.8
	list.append(o)
	return o

func spawn_rainbow(list: Array) -> void:
	var k = unlocked_count() - 1
	vein_id += 1
	var id = vein_id
	var prev = null
	var made = 0
	for i in 4:
		for t in 10:
			var opt = {"size": D.SIZES[1], "vein": id, "golden": false, "gas": false}
			if prev:
				var a = D.rand(0, 6.28)
				var dd: float = prev.r * 2.3
				opt.x = prev.x + cos(a) * dd
				opt.y = prev.y + sin(a) * dd * 0.75
			var o = spawn_ore(list, k, true, 0.2 + i * 0.2, opt)
			if o:
				o.rainbow = true
				o.hp = 400.0; o.max = 400.0
				o.loot = 1.0
				prev = o
				made += 1
				break
	if made:
		banner(D.L("¡Veta arcoíris!", "Rainbow vein!"), 1.8, true)
		var fs = [784, 988, 1175, 1568]
		for i in 4:
			Snd.later(i * 0.09, func(): Snd.tone(fs[i], 0.4, "sine", 0.06))

func spawn_vein(list: Array, n: int, delay := 0.0) -> void:
	var k = unlocked_count() - 1
	var type: int = D.randi_r(max(1, k - 2), k) if k >= 1 else 0
	vein_id += 1
	var first = spawn_ore(list, type, true, delay, {"size": D.SIZES[1], "vein": vein_id, "golden": false, "gas": false})
	if not first:
		return
	var prev = first
	for i in range(1, n):
		for t in 8:
			var a = D.rand(0, 6.28)
			var dd: float = prev.r * 2.3
			var bad = "cursed" if (depth() and randf() < min(0.25, 0.08 + 0.012 * depth())) else null
			var o = spawn_ore(list, type, true, delay + i * 0.15, {"size": D.SIZES[1], "vein": vein_id, "golden": false, "gas": false, "bad": bad, "x": prev.x + cos(a) * dd, "y": prev.y + sin(a) * dd * 0.75})
			if o:
				prev = o
				break

func pick_ore_type() -> int:
	var k = unlocked_count() - 1
	var lo: int = max(0, k - 6) if depth() else 0
	var ws = []
	var tot = 0.0
	for i in range(lo, k + 1):
		var w: float = max(0.5, 3 - (k - i) * 0.8)
		ws.append(w)
		tot += w
	var t = randf() * tot
	for i in ws.size():
		t -= ws[i]
		if t <= 0:
			return lo + i
	return k

func cart_y() -> float:
	return V.fy + V.fh - 2 * V.u

func start_turn() -> void:
	fit_floor()
	blast_reset()
	ensure_save()
	var st = day_stats()
	T = {"used": {}, "armed": false, "canary": false, "magnetT": 0.0, "found": [], "newNote": null, "event": ev_of(), "shield": st.streakShield, "st": st, "energy": st.energyMax, "regen": 0, "regenCap": round(st.energyMax * st.regenCapMult), "regenFrac": 0.0, "capWarned": false, "swings": 0, "hits": 0, "broken": 0, "loot": 0.0, "jackpots": 0, "ores": [], "spawnT": 0.0, "ending": 0.0, "done": false, "swingN": 0, "streak": 0, "bestStreak": 0, "quakeT": D.rand(20, 30) * st.quakeMult, "quaking": 0.0, "quakes": 0, "cart": null, "cartT": D.rand(7, 12), "golden": 0, "glowT": 0.0, "otSwings": 0, "overtime": false, "paused": false, "miner": null, "sur": [], "tipT": 0.0}
	build_day_start()
	mode = "mine"
	if randf() < st.veinChance * 1.5:
		spawn_vein(T.ores, D.randi_r(2, st.veinMax), 0.3)
	var i = 0
	while T.ores.size() < st.rocks and i < st.rocks * 2:
		spawn_ore(T.ores, null, true, 0.5 + i * 0.12)
		i += 1
	reset_fx()
	T.billReady = S.money >= S.bill.amount
	if S.day >= 2 and randf() < 0.3: T.sur.append({"k": "miner", "t": D.rand(6, 22)})
	if S.day >= 2 and randf() < 0.3: T.sur.append({"k": "glow", "t": D.rand(8, 25)})
	if randf() < 0.22: T.sur.append({"k": "chest", "t": D.rand(4, 20)})
	if S.billsPaid >= 10 and not S.get("won", false): spawn_heart()
	if S.get("won", false) and S.get("bossN", 0) < D.BOSSES.size() and raw_depth() >= D.BOSSES[S.get("bossN", 0)].d: spawn_boss()
	banner(D.L("Día %d" % S.day, "Day %d" % S.day), 1.6)
	text_fx(V.w / 2, V.fy + V.fh * 0.35 + 42 * V.u, D.L("Zona %d: %s" % [zone_idx() + 1, zone_name()], "Zone %d: %s" % [zone_idx() + 1, zone_name()]), "#e9b24a", 2, 20, {"slow": true})
	var ty: float = V.fy + V.fh * 0.35 + 70 * V.u
	if T.event:
		var ev: Dictionary = T.event
		text_fx(V.w / 2, ty, "%s: %s" % [ev.n, D.event_d(ev.id, ev.v)], "#9fe3ff", 3.2, 17, {"slow": true})
		ty += 26 * V.u
	var tip = D.BIOME_TIPS.get(biome())
	if tip:
		text_fx(V.w / 2, ty, tip, "#cfe8ff", 4, 16, {"slow": true})
		ty += 26 * V.u
	var ek = "ev_" + T.event.id if (T.event and Art.has("ev_" + T.event.id)) else null
	var rk = "rg_" + S.bill.boss if (S.bill.get("boss") and Art.has("rg_" + str(S.bill.boss))) else null
	if ek:
		FX.relic = {"k": ek, "life": 2.4}
	if rk:
		Snd.later(2.3 if ek else 0.0, func(): if mode == "mine": FX.relic = {"k": rk, "life": 2.4})
	if S.bill.get("boss"):
		var rl = D.by_id("SEVERO_RULES", S.bill.boss)
		text_fx(V.w / 2, ty, "Don Severo: " + rl.n, "#ffb4a8", 3.2, 17, {"slow": true})
	if S.bill.daysLeft <= 1:
		var c = cred_of(S.bill)
		text_fx(V.w / 2, V.fy + V.fh * 0.72, "%s: “%s”" % [c.who, c.urgent], "#ffb4a8", 3.2, 17, {"slow": true})
	if ui: ui.on_start_turn()
	if S.day == 1 and not META.get("tut", false):
		tut_start()

func swing_at(x: float, y: float) -> void:
	if mode != "mine" or not T or T.ending or T.paused or (T.energy <= 0 and not T.overtime):
		return
	var st: Dictionary = T.st
	var u: float = V.u
	if T.miner and Vector2(x - T.miner.x, y - T.miner.y + 10 * u).length() < 34 * u:
		miner_gift()
		return
	var k = 0
	for c in FX.coins:
		if c.get("moon") and not c.get("fly") and c.z > 8 * u and Vector2(c.x - x, c.y - c.z - y).length() < 46 * u:
			c.v = c.v * 1.5
			c.fly = true; c.sx = c.x; c.sy = c.y - c.z; c.ft = 0.0
			k += 1
	if k:
		q_ev("atrapar", k)
		text_fx(x, y - 30 * u, D.L("¡Atrapado! +50%", "Caught! +50%"), "#cfd6ff", 0.8, 19, {"pop": 0.5})
		Snd.tone(1500 + k * 40, 0.08, "sine", 0.04)
		FX.rings.append({"x": x, "y": y, "r": 30 * u, "life": 0.25, "max": 0.25})
		return
	swing_t = 0.0
	T.swings += 1
	T.swingN += 1
	if not T.overtime:
		if randf() >= min(0.3, st.freeHit): T.energy -= 1
		else: text_fx(x, y - 30 * u, D.L("Gratis", "Free"), "#9fe3ff", 0.7, 15)
	var radius: float = 38 * u * st.radiusMult
	var boom = false
	var dyn_mul = 1.0
	if T.armed:
		T.armed = false
		FX.banner = null
		radius *= 3; dyn_mul = 4; boom = true
		text_fx(x, y - 40 * u, D.L("¡BUM!", "BOOM!"), "#ff9a4a", 1, 36)
		Snd.sfx("rumble"); FX.shake = 16.0
		if ui: ui.render_tools()
	if st.seismic and T.swingN % int(st.seismic) == 0:
		radius *= 2; boom = true
	if randf() < st.dynamite:
		radius *= 2; boom = true
		text_fx(x, y - 40 * u, D.L("¡Bum!", "Boom!"), "#ff9a4a", 0.9, 26)
	var bmod = build_swing_pre(x, y, boom)
	radius *= bmod.r; dyn_mul *= bmod.d
	if bmod.boom: boom = true
	FX.rings.append({"x": x, "y": y, "r": radius, "life": 0.45 if boom else 0.25, "max": 0.45 if boom else 0.25})
	fxs("fx_imp", x, y, {"n": 4, "s": 64 * u, "life": 0.2, "col": "#ffe2a8"})
	if boom:
		fxs("fx_boom", x, y, {"n": 3, "s": radius * 2.3, "life": 0.5, "col": "#ffa54a", "vr": 0.5, "grow": 0.4})
		fxs("fx_polvo", x, y + 6 * u, {"n": 3, "s": radius * 2, "life": 0.9, "col": "#b39478", "add": false, "vy": -26 * u, "vr": 0.2})
	var targets = []
	for o in T.ores:
		if o.pop > 0.7 and Vector2(o.x - x, o.y - y).length() < radius + o.r * 0.55:
			targets.append(o)
	var cart_hit = false
	var cy = cart_y()
	if T.cart and T.cart.hits < 2 and abs(x - T.cart.x) < 34 * u + radius * 0.6 and abs(y - cy) < 30 * u + radius * 0.5:
		cart_hit = true
		T.cart.hits += 1
		T.cart.shake = 1.0
		q_ev("carrito")
		var ore = D.ORES[unlocked_count() - 1]
		var val: float = max(2, round(ore.loot[0][0] * st.valueMult * streak_mult()))
		spawn_coins(T.cart.x, cy - 30 * u, val, 7, false, ore.fleck)
		text_fx(T.cart.x, cy - 50 * u, D.L("¡Del carrito! +", "From the cart! +") + D.fmt(val), "#ffd27a", 1.1, 19)
		Snd.sfx("cart"); FX.shake = max(FX.shake, 4)
	if targets.size() or cart_hit:
		T.streak += 1
		T.bestStreak = max(T.bestStreak, T.streak)
		q_ev("racha", T.streak)
		if T.streak == 40: ach("racha")
		if T.streak == 16: banner(D.L("¡En racha!", "On a streak!"), 1.2, true)
		if T.streak == 40:
			banner(D.L("¡IMPARABLE!", "UNSTOPPABLE!"), 1.5, true)
			confetti(40)
		if T.streak >= 8: Snd.tone(300 + min(T.streak, 48) * 18, 0.07, "triangle", 0.025)
		if T.streak % int(st.streakStep) == 0 and T.streak <= st.get("streakCap", 5) * st.streakStep:
			var m = ("%.2f" % streak_mult())
			m = m.trim_suffix("0").trim_suffix(".0")
			text_fx(x, y - 82 * u, D.L("¡Racha x%s!" % m, "Streak x%s!" % m), "#ffd27a", 1, 22)
			Snd.tone(500 + T.streak * 12, 0.15, "triangle", 0.05)
	elif T.shield > 0 and T.streak >= 8:
		T.shield -= 1
		text_fx(x, y - 40 * u, D.L("¡Racha salvada!", "Streak saved!"), "#7cf0ff", 0.9, 18)
	else:
		if T.streak >= 8: text_fx(x, y - 40 * u, D.L("Racha perdida", "Streak lost"), "#ff8f80", 0.9, 18)
		T.streak = 0
	for i in 6:
		part({"x": x, "y": y, "z": 2.0, "vx": D.rand(-90, 90) * u, "vy": D.rand(-60, 60) * u, "vz": D.rand(60, 180) * u, "c": "#6b5444", "life": 0.5, "s": D.rand(1.5, 3) * u})
	if not targets.size():
		blast_reset()
		if not cart_hit:
			Snd.sfx("miss")
			FX.shake = max(FX.shake, 1.5)
		else:
			T.hits += 1
	else:
		T.hits += 1
		var crit = randf() < st.crit
		var dmg: float = st.dmg * (st.critMult if crit else 1.0) * dyn_mul
		if crit:
			q_ev("criticos")
			text_fx(x, y - 46 * u, D.L("¡Crítico!", "Critical!"), "#ffcf5a", 0.8, 22, {"pop": 0.8})
			stop_t(0.06)
			fxs("fx_crit", x, y - 8 * u, {"n": 4, "s": 120 * u, "life": 0.38, "col": "#ffd25a", "vr": 3})
		# el golpe de pico que mandó Ricardo suena en todas las rocas (reemplaza al sonido viejo)
		Snd.sample("pico", -2.0, 0.07)
		FX.shake = max(FX.shake, 9.0 if boom else (6.0 if crit else 3.5))
		var twice = randf() < st.doubleHit
		if twice: text_fx(x, y - 64 * u, D.L("¡Doble!", "Double!"), "#ffcf5a", 0.8, 20)
		var b0: int = T.broken
		var direct = targets[0]
		for o in targets:
			if Vector2(o.x - x, o.y - y).length() < Vector2(direct.x - x, direct.y - y).length():
				direct = o
		for o in targets:
			if o.get("lead") and o != direct:
				if not o.has("leadT") or clock - o.leadT > 1.5:
					o.leadT = clock
					text_fx(o.x, o.y - o.r, D.L("Plomo: solo golpe directo", "Lead: direct hits only"), "#b8c4d6", 0.9, 15)
				continue
			damage_ore(o, max(dmg, ceil(o.max * 0.5)) if (dyn_mul > 1 and not o.get("lead")) else dmg, x, y)
			if twice: damage_ore(o, dmg, x, y)
		if biome() == "cristal" and randf() < 0.3:
			var best_n = null
			var bd = INF
			for n in T.ores:
				if n in targets or n.pop <= 0.7 or n.get("gas") or n.get("boss") or n.get("heart") or n.get("lead"):
					continue
				var dd = Vector2(n.x - direct.x, n.y - direct.y).length()
				if dd < bd:
					bd = dd; best_n = n
			if best_n:
				FX.beams.append({"x1": direct.x, "y1": direct.y - direct.r * 0.3, "x2": best_n.x, "y2": best_n.y - best_n.r * 0.3, "life": 0.4})
				text_fx(best_n.x, best_n.y - best_n.r * 1.3, D.L("¡Rebote!", "Bounce!"), "#9fe3ff", 0.8, 18)
				Snd.tone(1900, 0.12, "sine", 0.04)
				damage_ore(best_n, dmg * 0.7, best_n.x, best_n.y)
				q_ev("rebotes")
		build_on_hit(x, y, targets, direct, dmg)
		var nb: int = T.broken - b0
		if nb >= 3: q_ev("combos")
		if nb >= 2:
			text_fx(x, y - 100 * u, "¡Combo x%d!" % nb if D.lang == "es" else "Combo x%d!" % nb, "#ff6bd6" if nb >= 4 else "#7cf0ff", 1.1, 24 + nb * 3, {"pop": 1.0})
			stop_t(0.05 + nb * 0.02)
			Snd.tone(700 + nb * 120, 0.2, "triangle", 0.06)
	if T.overtime:
		T.otSwings += 1
		if not T.ending and randf() < 0.03 + 0.012 * T.otSwings:
			cave_in()
	elif T.energy <= 0:
		out_of_energy()
	buzz(12 if targets.size() else 4)

func damage_ore(o: Dictionary, dmg: float, hx: float, hy: float) -> void:
	if o.hp <= 0:
		return
	dmg *= build_dmg_mod(o)
	if o.get("heart") and not build_nocap(): dmg = min(dmg, T.st.dmg * 4)
	if o.get("boss"): dmg = boss_hit(o, dmg, hx, hy)
	if o.get("boss") or o.get("heart"): q_ev("jefe_golpes")
	o.hp -= dmg
	if o.get("boss"):
		S.bossHp = max(0, o.hp)
		if o.hp > 0:
			boss_guards(o)
			spawn_coins(o.x, o.y, max(1, round(dmg * 8 * T.st.valueMult)), 1, false, D.BOSSES[o.bi].hex)
	if o.get("heart"):
		S.heartHp = max(0, o.hp)
		if o.hp > 0:
			spawn_coins(o.x, o.y, max(1, round(dmg * 8 * T.st.valueMult)), 1, false, "#ff6bd6")
	o.flash = 1.0; o.squash = 1.0; o.shake = 1.0
	var big: bool = dmg > T.st.dmg * 1.5
	text_fx(o.x + D.rand(-8, 8), o.y - o.r, str(int(round(dmg))), "#ffcf5a" if big else "#ffffff", 0.6, 24 if big else 15, {"pop": 0.7 if big else 0.3})
	var ore = D.ORES[o.type]
	for i in 4:
		var c = ore.fleck if (randf() < 0.35 and ore.get("fleck")) else D.shade(ore.col, D.rand(0.7, 1.2))
		part({"img": chunk_key(o), "x": o.x, "y": o.y - o.r * 0.3, "z": o.r * 0.3, "vx": D.rand(-160, 160) * V.u, "vy": D.rand(-100, 100) * V.u, "vz": D.rand(80, 260) * V.u, "c": c, "life": 0.8, "s": D.rand(1.8, 3.2) * V.u, "shard": true, "rot": D.rand(0, 6.28), "vr": D.rand(-12, 12)})
	if ore.get("nugget") and o.hp > 0 and not o.gas and not o.get("rainbow"):
		var v: float = max(1, round(ore.loot[0][0] * 0.08 * T.st.valueMult * streak_mult()))
		spawn_coins(o.x, o.y, v, 1, false, "#f6c843")
	if o.hp <= 0:
		break_ore(o)

func void_bright(o: Dictionary) -> bool:
	return sin(clock * 2.1 + o.get("ph", 0.0)) > 0.45

func fk0(o: Dictionary) -> String:
	if o.get("golden"): return "#fff1a8"
	if D.ORES[o.type].id == "carbon": return "#e0a050"
	var f = D.ORES[o.type].get("fleck")
	return f if f else "#f3e1b5"

func break_ore(o: Dictionary) -> void:
	var ore = D.ORES[o.type]
	var st: Dictionary = T.st
	T.ores.erase(o)
	T.broken += 1
	FX.holes.append({"x": o.x, "y": o.y + o.r * 0.55, "r": o.r, "life": 2.5})
	if o.get("heart"):
		S.won = true; S.wonAt = S.billsPaid; S.heartHp = 0; T.wonNow = true
		var v = D.nice_round(S.bill.amount * 3)
		spawn_coins(o.x, o.y, v, 60, true, D.hsl(D.rand(0, 360), 90, 60).to_html())
		banner(D.L("¡EL CORAZÓN!", "THE HEART!"), 2.2, true)
		break_fx(o, 2); flash("255,255,255", 0.9); stop_t(0.4); confetti(120); FX.shake = 30.0
		Snd.sfx("jackpot"); Snd.later(0.4, func(): Snd.sfx("jackpot"))
		ach("corazon"); trophy("corazon", v); q_ev("jefes")
		return
	if o.get("boss"):
		var B = D.BOSSES[o.bi]
		var v = D.nice_round(S.bill.amount * (8 if B.get("final") else 2.5))
		S.bossN = o.bi + 1; S.erase("bossHp"); S.wonAt = S.billsPaid - int(B.d); T.bossWon = B
		for g in T.ores:
			g.guard = false
		spawn_coins(o.x, o.y, v, 90 if B.get("final") else 60, true, B.hex)
		banner(D.L("¡LEYENDA!", "LEGEND!") if B.get("final") else D.L("¡VENCIDO!", "DEFEATED!"), 2.4, true)
		break_fx(o, 2); FX.flash = {"c": D.rgb(B.col), "a": 0.9}; stop_t(0.4); confetti(220 if B.get("final") else 110); FX.shake = 30.0
		Snd.sfx("jackpot"); Snd.later(0.4, func(): Snd.sfx("jackpot"))
		ach("jefe"); q_ev("jefes")
		if B.get("final"): ach("leyenda")
		trophy("jefe_" + B.id, v)
		return
	if o.get("chest"):
		if randf() < 0.5:
			var v: float = max(20, D.nice_round(S.bill.amount * D.rand(0.04, 0.08)))
			spawn_coins(o.x, o.y, v, 24, true, "#ffd27a")
			text_fx(o.x, o.y - o.r * 1.4, D.L("¡Cofre! +", "Chest! +") + D.fmt(v), "#ffcf5a", 1.4, 28, {"pop": 1.0})
		else:
			var tl = D.TOOLS[D.randi_r(0, D.TOOLS.size() - 1)]
			S.tools[tl.id] = min(D.TOOL_MAX, S.tools.get(tl.id, 0) + 1)
			text_fx(o.x, o.y - o.r * 1.4, D.L("¡Cofre! +1 ", "Chest! +1 ") + tl.n, "#ffcf5a", 1.4, 26, {"pop": 1.0})
			if ui: ui.render_tools()
		banner(D.L("¡Cofre!", "Chest!"), 1.2, true)
		Snd.sfx("jackpot"); break_fx(o, 2); trophy("cofre"); q_ev("cofres")
		return
	if o.get("cursed"):
		var lost: float = min(S.money, round(T.loot * 0.05))
		S.money -= lost; T.loot -= lost; T.streak = 0; T.energy = max(0, T.energy - 2)
		Snd.sfx("gas"); Snd.tone(110, 0.6, "sawtooth", 0.05, 0.3); FX.shake = 9.0; flash("140,40,220", 0.35)
		for i in 30:
			part({"x": o.x + D.rand(-o.r, o.r), "y": o.y, "z": D.rand(0, o.r), "vx": D.rand(-70, 70) * V.u, "vy": D.rand(-30, 30) * V.u, "vz": D.rand(30, 140) * V.u, "c": Color(0.667, 0.275, 1, 0.75) if randf() < 0.5 else Color(0.235, 0.04, 0.35, 0.7), "life": 1.5, "s": D.rand(5, 12) * V.u, "float": true})
		text_fx(o.x, o.y - o.r, D.L("¡Maldición! -%s y racha perdida" % D.fmt(lost), "Cursed! -%s and streak lost" % D.fmt(lost)), "#d59bff", 1.6, 21)
		if T.energy <= 0 and not T.ending and not T.overtime: out_of_energy()
		buzz(60)
		return
	if o.get("lead"):
		var v: float = max(1, round(D.ORES[o.type].loot[0][0] * T.st.valueMult * o.get("loot", 1)))
		spawn_coins(o.x, o.y, v, 6, false, "#b8c4d6")
		q_ev("rocas"); q_ev("plomo"); q_ev("dinero", v)
		break_fx(o, 0); FX.shake = 7.0
		return
	if o.get("plant"):
		var en = 3
		T.energy = min(T.st.energyMax, T.energy + en)
		q_ev("plantas")
		text_fx(o.x, o.y - o.r * 1.6, D.L("+%d energía" % en, "+%d energy" % en), "#b6ff7a", 1.1, 20, {"pop": 0.5})
		for i in 14:
			part({"x": o.x, "y": o.y - o.r, "z": o.r * 0.4, "vx": D.rand(-120, 120) * V.u, "vy": D.rand(-80, 80) * V.u, "vz": D.rand(80, 220) * V.u, "c": "#c8ff6a" if randf() < 0.5 else "#5aa83a", "life": 0.8, "s": D.rand(2, 4) * V.u})
		Snd.tone(880, 0.1, "sine", 0.05); Snd.later(0.08, func(): Snd.tone(1320, 0.12, "sine", 0.05))
		return
	if o.gas and T.canary:
		text_fx(o.x, o.y - o.r, D.L("El canario te avisó: sin gas", "The canary warned you: no gas"), "#ffe27a", 1.3, 19)
		return
	if o.gas and build_gasproof(o):
		T.energy = min(T.st.energyMax, T.energy + 2)
		text_fx(o.x, o.y - o.r, D.L("Gas quemado: +2 energía", "Gas burned off: +2 energy"), "#ffb070", 1.0, 18)
		fxs("fx_boom", o.x, o.y, {"n": 2, "s": o.r * 3, "life": 0.4, "col": "#a6ff70"})
		return
	if o.gas:
		var lost: float = min(min(4 + 2 * depth(), round(T.st.energyMax * 0.35)), T.energy)
		T.energy -= lost
		Snd.sfx("gas"); FX.shake = 6.0; T.gasHit = true
		for i in 26:
			part({"x": o.x + D.rand(-o.r, o.r), "y": o.y, "z": D.rand(0, o.r), "vx": D.rand(-60, 60) * V.u, "vy": D.rand(-30, 30) * V.u, "vz": D.rand(30, 120) * V.u, "c": Color(0.59, 1, 0.43, 0.7) if randf() < 0.5 else Color(0.43, 0.78, 0.31, 0.6), "life": 1.4, "s": D.rand(5, 11) * V.u, "float": true})
		FX.skull = {"x": o.x, "y": o.y - o.r, "life": 1.6}
		for i in 2:
			fxs("fx_gasn", o.x + D.rand(-o.r, o.r) * 0.5, o.y - o.r * 0.3, {"n": 3, "s": o.r * (3.4 + i), "life": 1.3, "col": "#a6ff70", "add": false, "vy": -28 * V.u, "vr": D.rand(-0.3, 0.3), "grow": 0.6})
		text_fx(o.x, o.y - o.r, D.L("¡Gas! -%d energía" % ceil(lost), "Gas! -%d energy" % ceil(lost)), "#b6ff7a", 1.3, 22)
		if T.energy <= 0 and not T.ending and not T.overtime: out_of_energy()
		buzz(40)
		return
	var p3: float = ore.loot[2][2] + st.jackpot
	var p2: float = ore.loot[1][2]
	var roll = randf()
	var tier = 2 if roll < p3 else (1 if roll < p3 + p2 else 0)
	var mn: int = ore.loot[tier][0]
	var mx: int = ore.loot[tier][1]
	var value: float = max(1, round(D.randi_r(mn, mx) * st.valueMult * o.get("loot", 1) * streak_mult()))
	var mk = S.get("market")
	if o.has("legend"):
		value = D.nice_round(S.bill.amount * D.rand(2.5, 3.5))
	elif o.get("rainbow"):
		value = round(120000 * D.rand(0.85, 1.15) * st.valueMult * st.rainbowValue * streak_mult())
	elif mk and o.type == mk.up:
		value *= st.get("marketUp", 2)
	elif mk and o.type == mk.down:
		value = max(1, round(value / 2))
	if T.magnetT > 0: value = round(value * 1.5)
	if T.glowT > 0 and not o.get("rainbow"): value *= 2
	if T.overtime: value = round(value * 1.5)
	if o.get("burnt"):
		value = max(1, round(value * 0.5))
		text_fx(o.x, o.y - o.r * 1.9, D.L("Quemada: paga la mitad", "Burnt: half pay"), "#ff8a4a", 1, 16)
	if o.get("vd") and void_bright(o):
		value *= 2
		text_fx(o.x, o.y - o.r * 1.9, D.L("¡Brillo del vacío! x2", "Void shine! x2"), "#e6c8ff", 1, 19)
		FX.lights.append({"x": o.x, "y": o.y, "r": o.r * 4, "life": 0.4, "max": 0.4, "c": D.rgb("200,150,255")})
	if o.has("glyph"):
		var run: int = T.gl.n + 1 if (T.get("gl") and T.gl.g == o.glyph) else 1
		T.gl = {"g": o.glyph, "n": run}
		if run >= 3:
			T.gl = null
			q_ev("grabados")
			var b = D.nice_round(max(value * 6, S.bill.amount * 0.02))
			value += b
			T.energy = min(st.energyMax, T.energy + 2)
			banner(D.L("¡Tres grabados!", "Three carvings!"), 1.3, true)
			Snd.sfx("jackpot"); FX.shake = 8.0
		else:
			text_fx(o.x, o.y - o.r * 1.9, "%s %d/3" % [D.GLYPHS[o.glyph], run], "#ffd25a", 1.1, 19)
	value = build_value(o, value)
	if ore.get("lucky") and randf() < ore.lucky:
		value *= 2
		text_fx(o.x, o.y - o.r * 1.9, D.L("¡Brillo doble!", "Double shine!"), "#f1f5fb", 1, 18)
	if o.has("legend"):
		legend_break(o, value)
	elif o.get("rainbow"):
		T.rainbows = T.get("rainbows", 0) + 1
		banner(D.L("¡ARCOÍRIS!", "RAINBOW!"), 1.5, true)
		Snd.sfx("jackpot"); FX.shake = 14.0; ach("arcoiris")
	elif o.golden:
		T.golden += 1
		banner(D.L("¡Roca dorada!", "Golden rock!"), 1.3, true)
		Snd.sfx("jackpot"); FX.shake = 10.0; ach("dorada")
	elif tier == 2:
		T.jackpots += 1
		banner("¡Jackpot!" if D.lang == "es" else "Jackpot!", 1.2, true)
		Snd.sfx("jackpot"); FX.shake = 10.0; ach("jackpot")
	# sin sonido viejo de roca rota: solo el golpe de pico nuevo y las monedas
	break_fx(o, tier)
	find_treasure(o)
	buzz(20 if ore.snd == "metal" else (8 if ore.snd == "crystal" else 15))
	if o.vein:
		var mates = T.ores.filter(func(n): return n.vein == o.vein)
		if mates.size():
			text_fx(o.x, o.y - o.r * 2.4, D.L("¡Veta!", "Vein!"), fk0(o), 1, 22)
			for n in mates:
				damage_ore(n, ceil(n.max * (0.15 if o.get("rainbow") else st.get("veinDmg", 0.3))), o.x, o.y)
	if not o.has("legend"):
		trophy("arcoiris" if o.get("rainbow") else ("dorada" if o.golden else ore.id), value)
	q_ev("rocas"); q_ev("mena", 1, ore.id); q_ev("dinero", value)
	if o.golden: q_ev("doradas")
	if tier == 2: q_ev("jackpots")
	if o.vein: q_ev("vetas")
	if o.size == "grande": q_ev("grandes")
	if mk and o.type == mk.up: q_ev("mercado")
	if o.has("heat") and o.heat < 0.35: q_ev("frescas")
	if o.get("vd") and void_bright(o): q_ev("brillo")
	var n: int = 70 if o.has("legend") else (40 if o.get("rainbow") else int(max(3, min(30 if (tier == 2 or o.golden) else 14, round(sqrt(value) * 1.3)))))
	var big: bool = tier == 2 or o.golden or o.get("rainbow", false)
	spawn_coins(o.x, o.y, value, n, big, D.hsl(D.rand(0, 360), 90, 60).to_html() if o.get("rainbow") else ("#fff1a8" if o.golden else ore.fleck))
	text_fx(o.x, o.y - o.r * 1.2, "+" + D.fmt(value), "#ffcf5a" if big else "#f3e1b5", 1.1, 34.0 if big else 18 + min(10, log(value + 1) / log(10) * 3), {"pop": 0.6})
	fxs("fx_polvo", o.x, o.y + o.r * 0.2, {"n": 3, "s": o.r * 3, "life": 0.75, "col": "#a3846a", "add": false, "vy": -22 * V.u, "vr": D.rand(-0.4, 0.4), "rot": D.rand(-0.3, 0.3)})
	fxs("fx_chispa", o.x, o.y - o.r * 0.2, {"n": 3, "s": o.r * 2.6, "life": 0.3, "col": "#ffd86a" if big else "#fff0d0"})
	if big:
		fxs("fx_crit", o.x, o.y - o.r * 0.3, {"n": 4, "s": o.r * 3.4, "life": 0.5, "col": "#ff9aff" if o.get("rainbow") else "#ffd25a", "vr": 2.5})
	# piedritas pintadas del mismo mineral (antes eran triángulos de color)
	for i in 12:
		var c = ore.fleck if (randf() < 0.35 and ore.get("fleck")) else D.shade(ore.col, D.rand(0.65, 1.15))
		part({"img": chunk_key(o), "x": o.x, "y": o.y, "z": o.r * 0.4, "vx": D.rand(-260, 260) * V.u, "vy": D.rand(-180, 180) * V.u, "vz": D.rand(120, 380) * V.u, "c": c, "life": 1.1, "s": D.rand(2.5, 5) * V.u, "shard": true, "rot": D.rand(0, 6.28), "vr": D.rand(-12, 12)})
	T.regenFrac += (ore.energy + (st.coalBonus if ore.id == "carbon" else 0) if ore.get("energy") else 0) + st.energyPerBreak
	var energy = int(floor(T.regenFrac))
	T.regenFrac -= energy
	energy = int(min(energy, T.regenCap - T.regen))
	if energy > 0:
		T.regen += energy
		T.energy = min(st.energyMax, T.energy + energy)
		text_fx(o.x, o.y + 6, D.L("+%d energía" % energy, "+%d energy" % energy), "#9fe3ff", 1, 15)
	elif T.regen >= T.regenCap and (ore.get("energy") or st.energyPerBreak) and not T.capWarned:
		T.capWarned = true
		text_fx(o.x, o.y + 6, D.L("Ya no recuperas más energía hoy", "No more energy recovery today"), "#9fe3ff", 1.6, 15)
	if ore.get("explode"):
		FX.rings.append({"x": o.x, "y": o.y, "r": o.r * 3, "life": 0.4, "max": 0.4, "red": true})
		FX.shake = 12.0
		for n2 in T.ores.duplicate():
			if Vector2(n2.x - o.x, n2.y - o.y).length() < o.r * 3:
				damage_ore(n2, ceil(n2.max * 0.3), o.x, o.y)
	build_on_break(o, value)
	if st.chain:
		var near = T.ores.filter(func(n2): return Vector2(n2.x - o.x, n2.y - o.y).length() < o.r * 2.8 + n2.r)
		if near.size():
			FX.rings.append({"x": o.x, "y": o.y, "r": o.r * 2.8, "life": 0.35, "max": 0.35, "red": true})
			for n2 in near:
				damage_ore(n2, ceil(n2.max * st.chain), o.x, o.y)

func col_art(it: String) -> String:
	for c in D.COLLECTION:
		var i: int = c.items.find(it)
		if i >= 0:
			return "col_" + D.COL_ART[c.id][i]
	return ""

## notas del abuelo (una por día como mucho) y piezas de colección
func find_treasure(o: Dictionary) -> void:
	if not T.get("noteFound", false) and META.notes < D.NOTES.size() and S.day >= 2 and randf() < 0.015:
		T.noteFound = true
		T.newNote = int(META.notes)
		META.notes += 1
		save_meta()
		text_fx(o.x, o.y - o.r * 2.6, D.L("¡Una nota del abuelo!", "A note from grandpa!"), "#f0dcc0", 1.6, 22)
		if META.notes >= D.NOTES.size(): ach("notas")
	elif randf() < 0.008:
		var miss = []
		for c in D.COLLECTION:
			for it in c.items:
				if not META.col.get(it, false):
					miss.append(it)
		if not miss.size():
			return
		var it: String = miss[D.randi_r(0, miss.size() - 1)]
		META.col[it] = true
		save_meta()
		T.found.append(it)
		FX.relic = {"k": col_art(it), "life": 2.4}
		text_fx(o.x, o.y - o.r * 2.6, D.L("¡Encontraste: %s!" % it, "You found: %s!" % it), "#ffe27a", 1.8, 22)
		Snd.sfx("jackpot")
		for c in D.COLLECTION:
			if it in c.items and c.items.all(func(x): return META.col.get(x, false)):
				toast(D.L("Colección completa: %s (%s)" % [c.n, c.bonus], "Collection complete: %s (%s)" % [c.n, c.bonus]))
				ach("coleccion")

## sin energía: ofrecer sobretiempo con riesgo de derrumbe
func out_of_energy() -> void:
	if T.ending:
		return
	if promo:
		T.energy = T.st.energyMax
		return
	T.energy = 0
	if not T.get("otAsked", false) and T.loot > 0:
		T.otAsked = true
		pressing = false
		T.paused = true
		if ui: ui.show_ot()
		return
	T.ending = 1.3
	banner(D.L("Sin energía", "Out of energy"), 1.3)

func ot_go() -> void:
	T.paused = false
	T.overtime = true
	T.otSwings = 0
	banner(D.L("¡Sobretiempo!", "Overtime!"), 1.3, true)
	Snd.sfx("rumble")
	if ui: ui.show_ot_mini()

func ot_exit() -> void:
	T.paused = false
	T.overtime = false
	pressing = false
	if ui: ui.hide_ot()
	if not T.ending:
		T.ending = 0.9
		banner(D.L("A la superficie", "To the surface"), 0.9)

func cave_in() -> void:
	var lost: float = min(S.money, round(T.loot * 0.4))
	S.money -= lost; T.loot -= lost; T.caved = lost
	banner(D.L("¡DERRUMBE!", "CAVE-IN!"), 1.8, true)
	FX.shake = 26.0; flash("70,40,20", 0.7); stop_t(0.2); Snd.sfx("rumble"); Snd.noise(1.5, 200, 0.8)
	for i in 80:
		part({"x": D.rand(V.fx, V.fx + V.fw), "y": D.rand(V.fy, V.fy + V.fh), "z": D.rand(200, 500) * V.u, "vx": 0.0, "vy": 0.0, "vz": 0.0, "c": "#7a6250" if randf() < 0.5 else "#4f3d30", "life": 1.8, "s": D.rand(4, 10) * V.u, "rock": true})
	text_fx(V.w / 2, V.fy + V.fh * 0.5, "-" + D.fmt(lost), "#ff7a6b", 1.8, 34, {"pop": 1.0, "slow": true})
	buzz(200)
	T.overtime = false
	pressing = false
	if ui: ui.hide_ot()
	T.ending = 1.8

func surprise(k: String) -> void:
	var u: float = V.u
	if k == "chest":
		var o = spawn_ore(T.ores, unlocked_count() - 1, true, 0, {"size": D.SIZES[1], "golden": false, "gas": false})
		if o:
			o.chest = true
			o.hp = max(6, round(D.ORES[o.type].hp * 1.5)); o.max = o.hp
			text_fx(o.x, o.y - o.r * 2, D.L("¡Un cofre!", "A chest!"), "#ffcf5a", 1.6, 22, {"pop": 0.8})
	if k == "miner":
		var ks = ["minero"]
		for c in D.CHARS:
			ks.append(char_key(c.id))
		ks = ks.filter(func(kk): return Art.has(kk) and kk != char_key(S.get("char", "tomas")))
		var mk: String = ks[D.randi_r(0, ks.size() - 1)] if ks.size() else "minero"
		T.miner = {"x": D.rand(V.fx + 40 * u, V.fx + V.fw - 40 * u), "y": D.rand(V.fy + 70 * u, V.fy + V.fh - 40 * u), "t": 7.0, "k": mk}
		text_fx(T.miner.x, T.miner.y - 56 * u, D.L("¡Un minero perdido! Tócalo", "A lost miner! Tap him"), "#ffe27a", 2, 18)
		Snd.tone(660, 0.15, "triangle", 0.05)
	if k == "glow":
		T.glowT = 8.0
		banner(D.L("¡La veta brilla!", "The vein glows!"), 1.4, true)
		var fs = [659, 880, 1175]
		for i in 3:
			Snd.later(i * 0.09, func(): Snd.tone(fs[i], 0.3, "sine", 0.05))

func miner_gift() -> void:
	q_ev("minero")
	var m: Dictionary = T.miner
	T.miner = null
	var t: String
	var rr = randf()
	if rr < 0.4:
		T.energy = min(T.st.energyMax + 15, T.energy + 12)
		t = D.L("+12 de energía", "+12 energy")
	elif rr < 0.75:
		var tl = D.TOOLS[D.randi_r(0, D.TOOLS.size() - 1)]
		S.tools[tl.id] = min(D.TOOL_MAX, S.tools.get(tl.id, 0) + 1)
		t = "+1 " + tl.n
		if ui: ui.render_tools()
	else:
		var v: float = max(15, D.nice_round(S.bill.amount * 0.03))
		spawn_coins(m.x, m.y, v, 14, true, "#ffd27a")
		t = "+" + D.fmt(v)
	text_fx(m.x, m.y - 50 * V.u, D.L("¡Gracias! ", "Thanks! ") + t, "#ffe27a", 1.8, 20, {"pop": 0.8})
	Snd.sfx("jackpot")
	FX.lights.append({"x": m.x, "y": m.y, "r": 90 * V.u, "life": 0.4, "max": 0.4, "c": D.rgb("255,230,150")})

# ---------------- corazón y jefes ----------------
func spawn_heart() -> void:
	if S.get("heartHp") == null:
		S.heartHp = D.HEART_HP
	var r: float = 62 * V.u
	var x: float = V.fx + V.fw / 2
	var y: float = V.fy + V.fh * 0.5
	T.ores = T.ores.filter(func(o): return Vector2(o.x - x, (o.y - y) * 1.3).length() > o.r + r + 10 * V.u)
	T.ores.append({"type": 8, "x": x, "y": y, "z": 0.0, "r": r, "hp": float(S.heartHp), "max": float(D.HEART_HP), "loot": 1.0, "size": "grande", "heart": true, "gas": false, "golden": false, "vein": 0, "shape": make_shape(), "flash": 0.0, "squash": 0.0, "shake": 0.0, "pop": -0.3, "dusted": false})
	text_fx(x, y + r * 1.5, D.L("El Corazón de la Montaña late aquí", "The Heart of the Mountain beats here"), "#ff6bd6", 3.2, 19, {"slow": true})

func boss_mech(o: Dictionary) -> Array:
	var B = D.BOSSES[o.bi]
	if not B.get("final"):
		return B.m
	var f: float = o.hp / o.max
	if f > 0.66: return ["punto"]
	if f > 0.33: return ["escudo", "guardias"]
	return ["calor", "regen", "gas"]

func weak_pos(o: Dictionary) -> Vector2:
	var wa: float = o.get("wa", 0.0)
	return Vector2(o.x + cos(wa) * o.r * 0.55, o.y - o.r * 0.15 + sin(wa) * o.r * 0.42)

func spawn_boss() -> void:
	var i: int = S.get("bossN", 0)
	var B = D.BOSSES[i]
	var mx: float = B.hp
	var bh = S.get("bossHp")
	if not (bh != null and bh > 0):
		S.bossHp = mx
	var u: float = V.u
	var r: float = (76 if B.get("final") else 66) * u
	var x: float = V.fx + V.fw / 2
	var y: float = V.fy + V.fh * 0.52
	T.ores = T.ores.filter(func(o): return Vector2(o.x - x, (o.y - y) * 1.3).length() > o.r + r + 10 * u)
	T.ores.append({"type": int(B.ore), "x": x, "y": y, "z": 0.0, "r": r, "hp": min(S.bossHp, mx), "max": mx, "loot": 1.0, "size": "grande", "boss": true, "bi": i, "gas": false, "golden": false, "vein": 0, "shape": make_shape(), "flash": 0.0, "squash": 0.0, "shake": 0.0, "pop": -0.6, "dusted": false, "wa": D.rand(0, 6.28), "lastHit": clock})
	text_fx(x, y + r * 1.4, B.n, B.hex, 3.6, 23, {"slow": true})
	text_fx(x, y + r * 1.4 + 26 * u, B.h, "#f3e1b5", 5, 15, {"slow": true})
	var fin: bool = B.get("final", false)
	Snd.later(1.7, func():
		if mode != "mine" or not T:
			return
		banner(D.L("¡JEFE FINAL!", "FINAL BOSS!") if fin else D.L("¡JEFE!", "BOSS!"), 1.8, true)
		FX.shake = 14.0
		Snd.sfx("rumble")
		buzz(120))

func boss_hit(o: Dictionary, dmg: float, hx: float, hy: float) -> float:
	var ms = boss_mech(o)
	var tag = null
	if not build_nocap(): dmg = min(dmg, T.st.dmg * 4)
	o.lastHit = clock
	if "punto" in ms:
		var p = weak_pos(o)
		if Vector2(hx - p.x, hy - p.y).length() < o.r * 0.42 or build_weak():
			dmg *= 3
			tag = [D.L("¡Punto débil!", "Weak spot!"), "#ffe27a"]
			o.tagT = 0.0
			o.wa = D.rand(0, 6.28)
			o.waT = 2.2
			stop_t(0.05)
		else:
			dmg *= 0.35
	if o.get("shield", 0) > 0 and not build_pierce():
		dmg *= 0.15
		tag = [D.L("Escudo", "Shield"), "#9fe3ff"]
	if T.ores.any(func(g): return g.get("guard", false)) and not build_pierce():
		dmg *= 0.5
		if not tag: tag = [D.L("Sus guardias lo protegen", "Its guards protect it"), "#b8c4d6"]
	if o.get("hot", 0) > 0 and not T.overtime and get("_mole") == 0:  # al topo no le cobra energía la quemada
		T.energy -= min(2, max(0, T.energy))
		tag = [D.L("¡Quema! -2 energía", "It burns! -2 energy"), "#ff8a4a"]
		o.tagT = 0.0
	if tag and clock - o.get("tagT", 0.0) > 0.8:
		o.tagT = clock
		text_fx(o.x + D.rand(-10, 10), o.y - o.r * 1.25, tag[0], tag[1], 0.9, 18, {"pop": 0.5})
	return dmg

func boss_guards(o: Dictionary) -> void:
	if not ("guardias" in boss_mech(o)):
		return
	var f: float = o.hp / o.max
	var n = 0
	for t in [0.75, 0.5, 0.25]:
		if f < t: n += 1
	if n <= o.get("gN", 0):
		return
	o.gN = n
	var made = 0
	for i in 4:
		var a = i * 1.571 + 0.785
		var opt = {"size": D.SIZES[0], "gas": false, "golden": false, "bad": null}
		var opt2 = opt.duplicate()
		opt2.x = o.x + cos(a) * o.r * 1.7
		opt2.y = o.y + sin(a) * o.r * 1.25
		var g = spawn_ore(T.ores, o.type, true, 0.15 * i, opt2)
		if not g:
			g = spawn_ore(T.ores, o.type, true, 0.15 * i, opt)
		if g:
			g.guard = true
			g.hp = max(g.hp, ceil(T.st.dmg * 3) + 1); g.max = g.hp
			made += 1
	if made:
		banner(D.L("¡Guardias!", "Guards!"), 1.1)
		Snd.sfx("rumble")
		FX.shake = max(FX.shake, 8)

func update_boss(dt: float) -> void:
	var o = null
	for x in T.ores:
		if x.get("boss"): o = x
	if not o or o.pop < 1 or T.ending:
		return
	var ms = boss_mech(o)
	var u: float = V.u
	o.shield = max(0, o.get("shield", 0.0) - dt)
	o.hot = max(0, o.get("hot", 0.0) - dt)
	if "escudo" in ms:
		o.shT = o.get("shT", 4.0) - dt
		if o.shT <= 0 and o.get("ice", 0.0) > clock:
			o.shT = 1.0
		elif o.shT <= 0:
			o.shT = D.rand(6, 8); o.shield = 2.6
			text_fx(o.x, o.y - o.r * 1.3, D.L("¡Se blindó!", "Shield up!"), "#9fe3ff", 1, 19)
			Snd.tone(1300, 0.25, "sine", 0.04)
	if "calor" in ms:
		o.htT = o.get("htT", 3.0) - dt
		if o.htT <= 0:
			o.htT = D.rand(6, 8); o.hot = 2.0
			text_fx(o.x, o.y - o.r * 1.3, D.L("¡Al rojo vivo!", "Red hot!"), "#ff8a4a", 1, 19)
			Snd.noise(0.4, 300, 0.2)
	if o.hot > 0 and randf() < dt * 14:
		part({"x": o.x + D.rand(-o.r, o.r) * 0.7, "y": o.y - D.rand(0, o.r), "z": 0.0, "vx": 0.0, "vy": -30 * u, "vz": 60 * u, "c": "#ff7a1a" if randf() < 0.5 else "#ffd25a", "life": 0.7, "s": D.rand(2, 4) * u, "float": true})
	if "regen" in ms and clock - o.get("lastHit", 0.0) > 2.5 and o.hp < o.max:
		o.hp = min(o.max, o.hp + o.max * 0.0025 * dt)
		S.bossHp = o.hp
		if randf() < dt * 5:
			text_fx(o.x + D.rand(-o.r, o.r) * 0.6, o.y - o.r * 0.8, "+", "#7dff9a", 0.7, 20)
	if "gas" in ms:
		o.gsT = o.get("gsT", 5.0) - dt
		if o.gsT <= 0:
			o.gsT = D.rand(8, 11)
			var k = 0
			for i in 2:
				if spawn_ore(T.ores, 0, true, 0.2 * i, {"gas": true}):
					k += 1
			if k:
				text_fx(o.x, o.y - o.r * 1.3, D.L("¡Suelta gas!", "Gas!"), "#b6ff7a", 1, 18)
	if "punto" in ms:
		o.waT = o.get("waT", 2.2) - dt
		if o.waT <= 0:
			o.wa = D.rand(0, 6.28); o.waT = 2.2

# ---------------- piedras legendarias ----------------
func leg_owned() -> int:
	var n = 0
	for Lg in D.LEGENDS:
		if META.get("leg", {}).has(Lg.id):
			n += 1
	return n

func leg_roll() -> int:
	var M: Dictionary = META.get("leg", {})
	var miss = []
	for i in D.LEGENDS.size():
		if not M.has(D.LEGENDS[i].id):
			miss.append(i)
	if miss.size() and randf() < 0.85:
		return miss[D.randi_r(0, miss.size() - 1)]
	return D.randi_r(0, D.LEGENDS.size() - 1)

func legend_break(o: Dictionary, value: float) -> void:
	var Lg = D.LEGENDS[o.legend]
	if not META.has("leg"): META.leg = {}
	var M: Dictionary = META.leg
	if not M.has(Lg.id): M[Lg.id] = {"n": 0}
	var e: Dictionary = M[Lg.id]
	var first: bool = not e.n
	e.n += 1
	e.last = value
	if first:
		var dt = Time.get_date_dict_from_system()
		e.date = "%d/%d/%d" % [dt.day, dt.month, dt.year]
		e.day = S.day
		e.zone = zone_name()
		e.val = value
	if value > e.get("best", 0):
		e.best = value
	META.legTotal = META.get("legTotal", 0) + 1
	save_meta()
	T.paused = true
	pressing = false
	if ui: ui.hide_tut_mine()
	FX.legCine = {"i": o.legend, "t": 0.0, "x": o.x, "y": o.y, "r": o.r, "val": value, "first": first, "shards": null}
	FX.shake = 16.0
	Snd.sfx("jackpot")
	buzz(60)

func _ach_relic(k: String) -> void:
	if FX.relic and FX.relic.life > 0.6:
		Snd.later(FX.relic.life, func(): if mode == "mine": FX.relic = {"k": k, "life": 2.4})
	else:
		FX.relic = {"k": k, "life": 2.4}

# ---------------- herramientas ----------------
func use_tool(id: String) -> void:
	if not T or T.ending or not (S.tools.get(id, 0) > 0) or T.used.get(id, false):
		return
	S.tools[id] -= 1
	T.used[id] = true
	q_ev("herramientas")
	FX.relic = {"k": "tool_" + id, "life": 2.4}
	if id == "dinamita":
		T.armed = true
		banner(D.L("Dinamita lista", "Dynamite ready"), 1.2)
	if id == "canario":
		T.canary = true
		banner(D.L("El canario canta", "The canary sings"), 1.2)
		var fs = [1568, 1760, 1568, 2093]
		for i in 4:
			Snd.later(i * 0.09, func(): Snd.tone(fs[i], 0.1, "sine", 0.04))
	if id == "iman":
		T.magnetT = 15.0
		banner(D.L("¡Imán!", "Magnet!"), 1.2)
	Snd.sfx("buy")
	if ui: ui.render_tools()

# ---------------- monedas ----------------
func spawn_coins(x: float, y: float, value: float, n: int, jackpot: bool, gem_col) -> void:
	Snd.sample("monedas", -4.0, 0.08, 0.14)
	build_coins_spawned(n)
	var u: float = V.u * build_coin_speed()
	var per: float = value / n
	var moon: bool = mode == "mine" and T and not T.ending and biome() == "luna"
	var mm = 0.6 if moon else 1.0
	for i in n:
		var gem: bool = gem_col != null and per >= 15 and i % 4 == 0
		var kind = "gem" if gem else ("gold" if per >= 12 else ("silver" if per >= 3 else "copper"))
		FX.coins.append({"x": x, "y": y, "z": 10 * u, "vx": D.rand(-1, 1) * D.rand(60, 330 if jackpot else 220) * u * mm, "vy": D.rand(-1, 1) * D.rand(40, 220 if jackpot else 150) * u * mm, "vz": D.rand(160, 320) * u * (0.75 if moon else 1.0), "v": per, "age": 0.0, "wait": D.rand(0.7, 1.1) + i * 0.015 + (2.0 if moon else 0.0), "fly": false, "kind": kind, "col": Color(gem_col) if gem_col else null, "spin": D.rand(0, 6.28), "moon": moon})

var rock_k := 1.0  # tamaño de las rocas (pruebas de balance)
var sim_q = null  # cola de Snd.later cuando juega el bot

func update_mine(dt: float) -> void:
	var u: float = V.u
	if sim_q != null and sim_q.size():
		var due = []
		for q in sim_q:
			q[0] -= dt
			if q[0] <= 0: due.append(q)
		for q in due:
			sim_q.erase(q)
			q[1].call()
	if T:
		var st: Dictionary = T.st
		T.spawnT -= dt
		if T.magnetT > 0:
			T.magnetT -= dt
			if T.magnetT <= 0 and ui: ui.render_tools()
		if T.glowT > 0: T.glowT -= dt
		if T.miner:
			T.miner.t -= dt
			if T.miner.t <= 0:
				text_fx(T.miner.x, T.miner.y - 40 * u, D.L("El minero se fue…", "The miner left…"), "#a8977f", 1.2, 16)
				T.miner = null
		if not T.ending and not T.paused:
			for sp in T.sur:
				if not sp.get("done", false):
					sp.t -= dt
					if sp.t <= 0:
						sp.done = true
						surprise(sp.k)
		update_boss(dt)
		if not T.ending and not T.paused: build_tick(dt)
		var hrt = null
		for o in T.ores:
			if o.get("heart"): hrt = o
		if hrt and hrt.pop >= 1:
			T.hbT = T.get("hbT", 0.0) - dt
			if T.hbT <= 0:
				T.hbT = 1.1
				Snd.tone(62, 0.25, "sine", 0.14)
				Snd.later(0.17, func(): Snd.tone(55, 0.2, "sine", 0.1))
				FX.lights.append({"x": hrt.x, "y": hrt.y, "r": hrt.r * 3, "life": 0.35, "max": 0.35, "c": D.rgb("255,80,160")})
		if not T.ending and T.ores.size() < st.rocks and T.spawnT <= 0:
			if st.rainbow and randf() < st.rainbow: spawn_rainbow(T.ores)
			elif randf() < st.veinChance: spawn_vein(T.ores, D.randi_r(2, st.veinMax))
			else: spawn_ore(T.ores)
			T.spawnT = 0.7 / st.spawnRate
		if not T.ending:
			T.quakeT -= dt
			if T.quakeT <= 0:
				quake()
				T.quakeT = D.rand(16, 26) * st.quakeMult * (0.55 if biome() == "nucleo" else 1.0)
			# el carrito que pasaba por la mina se quitó (pedido de Ricardo)
		if T.quaking > 0:
			T.quaking -= dt
			FX.shake = max(FX.shake, 7)
			if randf() < dt * 40:
				part({"x": D.rand(V.fx, V.fx + V.fw), "y": D.rand(V.fy, V.fy + V.fh), "z": D.rand(120, 260) * u, "vx": 0.0, "vy": 0.0, "vz": 0.0, "c": "#7a6250" if randf() < 0.5 else "#5a4636", "life": 1.2, "s": D.rand(2, 4) * u, "rock": true})
		if T.cart:
			T.cart.x += V.w / 4.2 * dt
			T.cart.shake = max(0, T.cart.shake - dt * 5)
			if T.cart.x > V.w + 70 * u:
				T.cart = null
				T.cartT = D.rand(14, 22)
		update_ores(T.ores, dt)
		if pressing and mode == "mine":
			auto_t -= dt
			if auto_t <= 0:
				swing_at(aim.x, aim.y)
				auto_t = 0.24
		if T and T.ending:
			T.ending -= dt
			if T.ending <= 0 and not T.done:
				T.done = true
				for c in FX.coins:
					S.money += c.v
					T.loot += c.v
				FX.coins = []
				end_turn()
	var tgt: Vector2 = ui.money_target() if ui else Vector2(V.w - 60, 30)
	for c in FX.coins:
		c.age += dt
		c.spin += dt * 10
		if T and mode == "mine" and not T.ending: build_coin(c, dt)
		if not c.fly:
			c.vz -= (150 if c.moon else 1000) * u * dt
			c.z += c.vz * dt
			c.x += c.vx * dt
			c.y += c.vy * dt
			if c.z <= 0:
				c.z = 0.0
				if abs(c.vz) > 60 * u: c.vz *= -0.38
				else: c.vz = 0.0
				c.vx *= 0.62
				c.vy *= 0.62
			c.x = clamp(c.x, V.fx, V.fx + V.fw)
			c.y = clamp(c.y, V.fy, V.fy + V.fh)
			if c.age > c.wait:
				c.fly = true; c.sx = c.x; c.sy = c.y - c.z; c.ft = 0.0
		else:
			c.ft += dt * 2.2
			var t: float = min(1, c.ft)
			var e = t * t
			if randf() < 0.3:
				part({"x": c.x, "y": c.y, "z": 0.0, "vx": 0.0, "vy": 0.0, "vz": 0.0, "c": "#ffe08a", "life": 0.3, "s": 1.6 * u, "float": true})
			c.x = c.sx + (tgt.x - c.sx) * e
			c.y = c.sy + (tgt.y - c.sy) * e - sin(t * PI) * 60 * u
			c.z = 0.0
			if t >= 1:
				c.dead = true
				if S: S.money += c.v
				if T: T.loot += c.v
				if ui: ui.bump_pill()
				var g0: float = FX.gain.v if (FX.gain and FX.gain.t > 0) else 0.0
				FX.gain = {"v": g0 + c.v, "t": 1.2}
	FX.coins = FX.coins.filter(func(c): return not c.get("dead", false))

func quake() -> void:
	T.quaking = 1.3
	T.quakes += 1
	q_ev("temblores")
	banner(D.L("¡Temblor!", "Quake!"), 1.3)
	Snd.sfx("rumble")
	buzz(80)
	var k = unlocked_count() - 1
	var core = biome() == "nucleo"
	for i in (5 if core else 3):
		spawn_ore(T.ores, min(k, pick_ore_type() + 1), true, 0.5 + i * 0.2, {"size": D.SIZES[2] if randf() < T.st.bigChance + (0.15 if core else 0.05) else D.SIZES[1], "golden": randf() < (0.04 if core else 0.01), "gas": false})
	if core:
		text_fx(V.w / 2, V.fy + V.fh * 0.45, D.L("¡El núcleo escupe minerales!", "The core spits out ore!"), "#ffd27a", 1.4, 19)

func update_ores(list: Array, dt: float) -> void:
	var u: float = V.u
	for o in list:
		if o.golden and o.pop > 0.5 and randf() < dt * 8:
			part({"x": o.x + D.rand(-o.r, o.r), "y": o.y - D.rand(0, o.r), "z": 0.0, "vx": 0.0, "vy": -20 * u, "vz": 40 * u, "c": "#fff1a8", "life": 0.6, "s": 2.5 * u, "float": true})
		if o.gas and o.pop > 0.5 and randf() < dt * 4:
			part({"x": o.x + D.rand(-o.r * 0.6, o.r * 0.6), "y": o.y - o.r * 0.3, "z": 0.0, "vx": 0.0, "vy": -10 * u, "vz": 30 * u, "c": Color(0.667, 1, 0.47, 0.6), "life": 1.0, "s": D.rand(3, 6) * u, "float": true, "bubble": true})
		if ((D.ORES[o.type].get("fleck") and o.type >= 2) or o.golden or o.get("rainbow")) and o.pop >= 1 and randf() < dt * (4 if (o.get("rainbow") or o.golden) else 0.8):
			FX.twinkles.append({"x": o.x + D.rand(-0.45, 0.45) * o.r, "y": o.y + D.rand(-0.5, 0.25) * o.r, "life": 0.45, "s": D.rand(4, 8) * u})
		if o.has("heat") and not o.get("burnt") and o.pop >= 1 and T and mode == "mine" and not T.paused and not T.ending:
			o.heat += dt / 13.0
			if o.heat >= 1:
				o.burnt = true
				text_fx(o.x, o.y - o.r * 1.2, D.L("¡Se quemó!", "Burnt!"), "#ff8a4a", 1, 17)
				for i in 10:
					part({"x": o.x + D.rand(-o.r, o.r) * 0.6, "y": o.y - o.r * 0.4, "z": 0.0, "vx": 0.0, "vy": -16 * u, "vz": 30 * u, "c": Color(0.235, 0.196, 0.176, 0.6), "life": 1.4, "s": D.rand(4, 8) * u, "float": true, "bubble": true})
			elif o.heat > 0.6 and randf() < dt * 6 * o.heat:
				part({"x": o.x + D.rand(-o.r, o.r) * 0.6, "y": o.y - D.rand(0, o.r), "z": 0.0, "vx": 0.0, "vy": -26 * u, "vz": 50 * u, "c": "#ff7a1a" if randf() < 0.5 else "#ffd25a", "life": 0.6, "s": D.rand(2, 3.5) * u, "float": true})
		o.pop = min(1, o.pop + dt * 1.7)
		o.flash = max(0, o.flash - dt * 6)
		o.squash = max(0, o.squash - dt * 6)
		o.shake = max(0, o.shake - dt * 5)
		if not o.dusted and o.pop > 0:
			o.dusted = true
			for i in 12:
				var a = D.rand(0, 6.28)
				part({"x": o.x + cos(a) * o.r, "y": o.y + o.r * 0.55 + sin(a) * o.r * 0.3, "z": 2.0, "vx": cos(a) * D.rand(40, 120) * u, "vy": sin(a) * D.rand(15, 50) * u, "vz": D.rand(80, 220) * u, "c": "#6e5643" if randf() < 0.5 else "#4f3d30", "life": 0.7, "s": D.rand(2, 4.5) * u, "rock": true})

# ---------------- tutorial y consejos en la mina ----------------
func tut_ok(i: int) -> bool:
	match i:
		0: return T.hits > 0
		1: return T.broken > 0
		2: return T.swings >= 14
	return false

func tut_start() -> void:
	T.tut = {"i": 0, "t": 0.0}
	if ui: ui.show_tut(D.TUT[0].t)

func tut_update(dt: float) -> void:
	if not T or not T.get("tut") or T.tut.i >= D.TUT.size():
		return
	var stp: Dictionary = D.TUT[T.tut.i]
	T.tut.t += dt
	var adv: bool = (tut_ok(T.tut.i) and T.tut.t > 0.6) if not stp.has("time") else T.tut.t > stp.time
	if adv:
		T.tut.i += 1
		T.tut.t = 0.0
		if T.tut.i >= D.TUT.size():
			if ui: ui.hide_tut_mine()
			META.tut = true
			save_meta()
		else:
			if ui: ui.show_tut(D.TUT[T.tut.i].t)
			Snd.tone(880, 0.12, "triangle", 0.04)

func _tip_match(id: String, o: Dictionary) -> bool:
	match id:
		"gas": return o.get("gas", false)
		"dorada": return o.get("golden", false)
		"veta": return o.get("vein", 0) and not o.get("rainbow", false)
		"maldita": return o.get("cursed", false)
		"plomo": return o.get("lead", false)
		"cofre": return o.get("chest", false)
		"jefe": return o.get("boss", false) or o.get("heart", false)
	return false

func mine_tips(dt: float) -> void:
	if promo: return
	if not T or T.get("tut") or T.ending or T.paused or mode != "mine":
		return
	T.tipT -= dt
	if T.tipT > 0:
		return
	if not META.has("tips"): META.tips = {}
	var tips: Dictionary = META.tips
	var show = func(id: String, txt: String):
		tips[id] = true
		save_meta()
		T.tipT = 7.0
		if ui: ui.show_tip(txt)
		Snd.tone(880, 0.12, "triangle", 0.04)
	for mt in D.MINE_TIPS:
		if tips.get(mt[0], false):
			continue
		for o in T.ores:
			if o.pop >= 1 and _tip_match(mt[0], o):
				show.call(mt[0], mt[2])
				return
	if not tips.get("carrito", false) and T.cart and T.cart.x > V.w * 0.15:
		show.call("carrito", D.L("¡Pasa un <b>carrito</b>! Pégale para sacarle minerales.", "A <b>cart</b> rolls by! Hit it to knock out some ore."))
		return
	if not tips.get("minero", false) and T.miner:
		show.call("minero", D.L("Un <b>minero perdido</b>: tócalo antes de que se vaya y te deja un regalo.", "A <b>lost miner</b>: tap him before he leaves and he'll give you a gift."))
		return
	if not tips.get("temblor", false) and T.quaking > 0:
		show.call("temblor", D.L("¡<b>Temblor</b>! Salen rocas nuevas de golpe.", "<b>Quake</b>! New rocks burst out."))
		return
	if not tips.get("herr", false) and ui and ui.tools_visible():
		show.call("herr", D.L("Tus <b>herramientas</b> están abajo: tócalas para usarlas.", "Your <b>tools</b> are down below: tap one to use it."))

func end_turn() -> void:
	pass  # game.gd
