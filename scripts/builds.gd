extends "res://scripts/mine.gd"
## Builds de cartas: Explosivo, Rayo, Oro, Hielo, Topo y Estelar. Aquí van los efectos de sus cartas en la mina.
## mine.gd llama a estos ganchos (build_*) en los momentos clave del golpe, del daño y del botín.

var _blast = 0        # >0 mientras una explosión está haciendo daño
var _arc = 0          # >0 mientras un rayo está haciendo daño
var _coin = 0         # >0 mientras una moneda está haciendo daño
var _ice = 0          # >0 mientras una esquirla o témpano de hielo hace daño
var _mole = 0         # >0 mientras un topo hace daño
var _star = 0         # >0 mientras un agujero negro o meteorito hace daño
var _anti = 0         # >0 mientras la antimateria le pega al jefe (sin tope de daño)
var blast_swing = false

func blast_reset() -> void:
	_blast = 0
	_arc = 0
	_coin = 0
	_ice = 0
	_mole = 0
	_star = 0
	_anti = 0
	blast_swing = false

func bd() -> String:
	return str(S.get("build", "")) if S else ""

func hasc(id: String) -> bool:
	return S != null and S.cards.get(id, 0) > 0

# ---------------- inicio del día ----------------
func build_day_start() -> void:
	T.bSw = 0
	T.bBroken = 0
	T.coinN = 0
	T.coinNext = 100
	T.moles = []
	T.holes = []
	T.star = 0.0
	T.holesN = 0
	T.iceBr = []
	T.moleBr = 0
	T.gasPlugT = 10.0
	var nw = build_check_new()
	for i in nw.size():
		var c = nw[i]
		Snd.later(2.6 + i * 1.8, func():
			if mode != "mine" or not T: return
			banner(D.L("¡Carta nueva: %s!" % c.n, "New card: %s!" % c.n), 1.8, true)
			text_fx(V.w / 2, V.fy + V.fh * 0.3, D.L("Te sale en tus próximas cartas", "It shows up in your next cards"), "#ffe27a", 2.2, 17, {"slow": true})
			Snd.sfx("jackpot"))

# ---------------- antes del golpe ----------------
func build_swing_pre(x: float, y: float, boom: bool) -> Dictionary:
	var r = 1.0
	var d = 1.0
	var bm = false
	var u: float = V.u
	if bd() == "explosivo":
		T.bSw = T.get("bSw", 0) + 1
		if hasc("ex_barril"):
			var every: int = max(8, 16 - int(blv("ex_barril")))
			if T.bSw % every == 0:
				r *= 2.6; d *= 2.0; bm = true
				text_fx(x, y - 50 * u, D.L("¡Barril!", "Barrel!"), "#ff9a4a", 1, 32, {"pop": 1.0})
				Snd.sfx("rumble"); FX.shake = max(FX.shake, 14)
		if bm or boom:
			if hasc("ex_onda"): r *= 1.3 + 0.05 * blv("ex_onda")
			if hasc("ex_carga"): d *= 1.3 + 0.1 * blv("ex_carga")
		if hasc("ex_deto") and T.bSw % 30 == 0:
			Snd.later(0.1, _detonate)
	elif bd() == "rayo":
		T.bSw = T.get("bSw", 0) + 1
		if hasc("ra_trueno"):
			var ev: int = max(6, 10 - int(blv("ra_trueno") / 2))
			if T.bSw % ev == 0:
				Snd.later(0.05, _thunder)
	elif bd() == "hielo":
		T.bSw = T.get("bSw", 0) + 1
		if hasc("hi_ventisca"):
			var ev: int = max(16, 30 - int(blv("hi_ventisca")))
			if T.bSw % ev == 0:
				Snd.later(0.1, _blizzard)
		if hasc("hi_era") and not T.get("eraDone", false) and T.bSw >= 40:
			T.eraDone = true
			Snd.later(0.1, _ice_age)
	elif bd() == "topo":
		T.bSw = T.get("bSw", 0) + 1
		# el topo pica al ritmo de tus golpes: cada golpe le da 2 picadas por topo (guarda hasta 6 por topo)
		var nm: int = max(1, _mole_want())
		T.moleCh = min(6.0 * nm, T.get("moleCh", 0.0) + 2.0 * nm)
		if hasc("to_ejercito") and not T.get("armyDone", false) and T.bSw >= 50:
			T.armyDone = true
			Snd.later(0.1, _mole_army)
	elif bd() == "estelar":
		if hasc("es_polvo"):
			T.star = T.get("star", 0.0) + 7.0 + 0.7 * blv("es_polvo")
			if T.star >= 100:
				T.star = 0.0
				Snd.later(0.12, func(): _open_hole(x, y, true))
	blast_swing = bm or boom
	return {"r": r, "d": d, "boom": bm}

# ---------------- después del golpe ----------------
func build_on_hit(_x: float, _y: float, targets: Array, direct: Dictionary, dmg: float) -> void:
	if targets.size():
		direct.pHit = clock
		match bd():
			"hielo": _ice_on_hit(_x, _y, targets, direct, dmg)
	if bd() == "rayo" and targets.size() and hasc("ra_arco"):
		var n: int = int(round(blv("ra_arco")))
		var mult: float = 0.55 + 0.08 * blv("ra_arco")
		if hasc("ra_torm") and T.streak >= 16:
			n += 2; mult *= 1.5
		if hasc("ra_carga") and T.streak > 0 and T.streak % 5 == 0:
			n += 2 + int(blv("ra_carga")); mult *= 1.5
			text_fx(direct.x, direct.y - direct.r * 2, D.L("¡Carga!", "Charge!"), "#9fe3ff", 0.9, 24, {"pop": 0.8})
		_arc_chain(direct, n, dmg * mult, targets)
		if hasc("ra_eterna"):
			var k = 0
			for o in T.ores.duplicate():
				if k >= 12: break
				if o in targets or o.hp <= 0 or o.pop <= 0.7 or o.type == 0 or o.get("gas") or o.get("boss") or o.get("heart"):
					continue
				k += 1
				_zap(direct, o, dmg * mult * 0.6)
	blast_swing = false

## daño de los efectos de la build: con safe_gas no revientan rocas malditas (eso solo con tu golpe directo)
var safe_gas := true
func bad_rock(o: Dictionary) -> bool:
	# el gas: 50% de que el rayo, la explosión o la moneda lo reviente (riesgo de jugar descuidado); las malditas no
	if not safe_gas: return false
	if o.get("gas", false): return not build_gasproof() and randf() < 0.5
	return o.get("cursed", false)

func bdmg(o: Dictionary, d: float, x: float, y: float) -> void:
	if bad_rock(o): return
	damage_ore(o, d, x, y)

func _arc_ok(o: Dictionary, hit: Array) -> bool:
	if o in hit or o.pop <= 0.7 or o.hp <= 0 or bad_rock(o):
		return false
	return true

func _arc_dmg(o: Dictionary, base: float) -> float:
	var d = base
	if hasc("ra_cond"):
		d *= (1.8 + 0.2 * blv("ra_cond")) if o.type > 0 else 0.6
	if hasc("ra_iman"):
		d *= 1.0 + 0.1 * blv("ra_iman")
	if hasc("ra_cristal") and biome() == "cristal":
		d *= 2.0
	return max(1.0, d)

func _zap(src: Dictionary, o: Dictionary, base: float) -> void:
	FX.beams.append({"x1": src.x, "y1": src.y - src.r * 0.3, "x2": o.x, "y2": o.y - o.r * 0.3, "life": 0.4})
	var hx: float = o.x
	var hy: float = o.y
	if o.get("boss") and hasc("ra_desc"):
		var p = weak_pos(o)
		hx = p.x; hy = p.y
	if hasc("ra_electro"):
		o.shock = clock + 3.0
	_arc += 1
	bdmg(o, _arc_dmg(o, base), hx, hy)
	_arc -= 1

func _arc_chain(src: Dictionary, n: int, base: float, exclude: Array) -> void:
	var hit: Array = exclude.duplicate()
	var cur = src
	var free_j = 3 if hasc("ra_sobre") else 0
	var rng: float = 125 * V.u * (1.4 + 0.05 * blv("ra_cristal") if hasc("ra_cristal") else 1.0)
	var any = false
	while n > 0:
		var best = null
		var bs = INF
		for o in T.ores:
			if not _arc_ok(o, hit): continue
			var dd = Vector2(o.x - cur.x, o.y - cur.y).length()
			if dd > rng: continue
			var sc = dd
			if hasc("ra_iman") and (o.type > 0 or o.size == "grande"): sc -= 1000
			if sc < bs:
				bs = sc; best = o
		if best == null: break
		hit.append(best)
		_zap(cur, best, base)
		any = true
		if best.hp <= 0 and free_j > 0:
			free_j -= 1
		else:
			n -= 1
		cur = best
	if any:
		Snd.tone(1700 + randf() * 500, 0.1, "sine", 0.045)

func _thunder() -> void:
	if mode != "mine" or not T: return
	var pool = T.ores.filter(func(o): return o.pop > 0.7 and o.hp > 0 and _arc_ok(o, []))
	pool.shuffle()
	var base: float = T.st.dmg * (2.0 + 0.1 * blv("ra_trueno"))
	for o in pool.slice(0, 5):
		FX.beams.append({"x1": o.x + D.rand(-30, 30) * V.u, "y1": V.fy - 30 * V.u, "x2": o.x, "y2": o.y - o.r * 0.3, "life": 0.45})
		var hx = o.x
		var hy = o.y
		if o.get("boss"):
			var p = weak_pos(o); hx = p.x; hy = p.y
		_arc += 1
		bdmg(o, _arc_dmg(o, base), hx, hy)
		_arc -= 1
	if pool.size():
		flash("200,230,255", 0.25)
		FX.shake = max(FX.shake, 8)
		Snd.noise(0.35, 2500, 0.25)
		banner(D.L("¡Trueno!", "Thunder!"), 0.8)

# ---------------- explosiones ----------------
func _explosion(x: float, y: float, r: float, frac: float) -> void:
	if mode != "mine" or not T or _blast > 4: return
	FX.rings.append({"x": x, "y": y, "r": r, "life": 0.4, "max": 0.4, "red": true})
	fxs("fx_boom", x, y, {"n": 3, "s": r * 2.0, "life": 0.45, "col": "#ffa54a", "vr": 0.5, "grow": 0.4})
	FX.shake = max(FX.shake, 9)
	Snd.noise(0.25, 400, 0.3)
	var mult = (1.3 + 0.1 * blv("ex_carga")) if hasc("ex_carga") else 1.0
	_blast += 1
	for n in T.ores.duplicate():
		if n.hp > 0 and n.pop > 0.7 and Vector2(n.x - x, n.y - y).length() < r + n.r * 0.5:
			var dm: float = T.st.dmg * 2 * mult if (n.get("boss") or n.get("heart")) else ceil(n.max * frac * mult)
			bdmg(n, dm, x, y)
	_blast -= 1

func _detonate() -> void:
	if mode != "mine" or not T or T.ending: return
	var best = null
	var bn = -1
	for o in T.ores:
		var k = T.ores.filter(func(n): return Vector2(n.x - o.x, n.y - o.y).length() < 150 * V.u).size()
		if k > bn:
			bn = k; best = o
	if best == null: return
	banner(D.L("¡Detonador!", "Detonator!"), 1.0, true)
	flash("255,170,80", 0.4)
	_explosion(best.x, best.y, 150 * V.u * ((1.3 + 0.05 * blv("ex_onda")) if hasc("ex_onda") else 1.0), 0.55)
	FX.shake = 20.0

func _big_bang() -> void:
	if mode != "mine" or not T or T.ending: return
	banner("¡BIG BANG!", 1.6, true)
	flash("255,255,255", 0.8)
	FX.shake = 30.0
	stop_t(0.2)
	Snd.sfx("rumble"); Snd.sfx("jackpot")
	_blast += 1
	for n in T.ores.duplicate():
		if n.hp > 0 and n.pop > 0.7:
			fxs("fx_boom", n.x, n.y, {"n": 2, "s": n.r * 4, "life": 0.5, "col": "#ffa54a", "vr": 0.5, "grow": 0.4})
			var dm: float = T.st.dmg * 6 if (n.get("boss") or n.get("heart")) else ceil(n.max * (0.6 + 0.05 * blv("ex_bang")))
			bdmg(n, dm, n.x, n.y)
	_blast -= 1

func _shards(o: Dictionary) -> void:
	var near = T.ores.filter(func(n): return n.hp > 0 and n.pop > 0.7 and not n.get("boss") and not n.get("heart"))
	near.sort_custom(func(a, b): return Vector2(a.x - o.x, a.y - o.y).length() < Vector2(b.x - o.x, b.y - o.y).length())
	_blast += 1
	for n in near.slice(0, 3):
		for i in 5:
			part({"x": o.x, "y": o.y, "z": o.r * 0.4, "vx": (n.x - o.x) * 2.2 + D.rand(-30, 30), "vy": (n.y - o.y) * 2.2 + D.rand(-30, 30), "vz": D.rand(60, 160) * V.u, "c": "#ffb070", "life": 0.5, "s": D.rand(2, 3.5) * V.u, "shard": true, "img": chunk_key(o), "rot": D.rand(0, 6.28), "vr": D.rand(-12, 12)})
		bdmg(n, ceil(n.max * (0.2 + 0.05 * blv("ex_frag"))), n.x, n.y)
	_blast -= 1

# ---------------- botín y romper ----------------
func build_value(o: Dictionary, value: float) -> float:
	var blasted = _blast > 0 or blast_swing
	match bd():
		"explosivo":
			if blasted and hasc("ex_oro"):
				value *= 2.0 + 0.25 * (blv("ex_oro") - 1)
		"rayo":
			if _arc > 0 and hasc("ra_dorado"):
				value *= 1.3 + 0.1 * blv("ra_dorado")
		"oro":
			if o.golden and hasc("or_midas"):
				value *= 1.5
			if _coin > 0:
				if hasc("or_interes"): value *= 1.25 + 0.05 * blv("or_interes")
				if hasc("or_rey"):
					value *= 5.0 + 0.5 * (blv("or_rey") - 1)
					text_fx(o.x, o.y - o.r * 2.2, D.L("¡Rey Midas!", "King Midas!"), "#ffe27a", 1, 20)
		"hielo":
			if frozen(o):
				if o.golden and hasc("hi_dorado"): value *= 2.0 + 0.1 * (blv("hi_dorado") - 1)
				if o.get("statue"):
					value *= 3.0 + 0.25 * (blv("hi_estatua") - 1)
					text_fx(o.x, o.y - o.r * 2.2, D.L("¡Estatua de hielo! x3", "Ice statue! x3"), "#bff0ff", 1.1, 21)
		"topo":
			if _mole > 0 and hasc("to_minero"): value *= 1.2 + 0.05 * (blv("to_minero") - 1)
		"estelar":
			if _star > 0 and hasc("es_horizonte"): value *= 1.3 + 0.05 * (blv("es_horizonte") - 1)
	return round(value)

func build_on_break(o: Dictionary, value: float) -> void:
	match bd():
		"explosivo":
			T.bBroken = T.get("bBroken", 0) + 1
			var blasted = _blast > 0 or blast_swing
			var boom = hasc("ex_polvora") and randf() < min(0.5, 0.12 + 0.06 * blv("ex_polvora"))
			if not boom and blasted and hasc("ex_cadena") and randf() < min(0.7, 0.3 + 0.08 * blv("ex_cadena")):
				boom = true
			if boom:
				var r: float = o.r * 2.8 * ((1.3 + 0.05 * blv("ex_onda")) if hasc("ex_onda") else 1.0)
				var fr: float = 0.3 + 0.05 * max(blv("ex_polvora"), blv("ex_cadena"))
				var ox = o.x
				var oy = o.y
				Snd.later(0.12, func(): _explosion(ox, oy, r, fr))
			if blasted and hasc("ex_frag"):
				_shards(o)
			if hasc("ex_bang"):
				var every: int = max(30, 50 - int(2 * blv("ex_bang")))
				if T.bBroken % every == 0:
					Snd.later(0.25, _big_bang)
		"oro":
			if hasc("or_lluvia") and randf() < min(0.45, 0.12 + 0.04 * blv("or_lluvia")):
				text_fx(o.x, o.y - o.r * 2.4, D.L("¡Lluvia de monedas!", "Coin shower!"), "#ffd27a", 1, 20)
				spawn_coins(o.x, o.y, value, int(max(4, min(16, round(sqrt(value) * 1.3)))), false, "#ffd27a")
			if hasc("or_meteoro") and randf() < min(0.15, 0.03 + 0.01 * blv("or_meteoro")):
				var u: float = V.u
				FX.coins.append({"x": o.x, "y": o.y, "z": 10 * u, "vx": D.rand(-1, 1) * 260 * u, "vy": D.rand(-1, 1) * 180 * u, "vz": 300 * u, "v": max(1.0, round(value * 2)), "age": 0.0, "wait": 2.2, "fly": false, "kind": "gold", "col": null, "spin": 0.0, "moon": false, "giant": true})
				text_fx(o.x, o.y - o.r * 2.6, D.L("¡Moneda meteoro!", "Meteor coin!"), "#ffe27a", 1.1, 24, {"pop": 1.0})
				Snd.sfx("jackpot")

		"hielo":
			if frozen(o):
				if hasc("hi_anicos"): _ice_shards(o)
				if hasc("hi_avalancha"):
					var br: Array = T.get("iceBr", []).filter(func(t): return clock - t < 1.0)
					br.append(clock)
					if br.size() >= 3:
						br = []
						var ox = o.x
						var oy = o.y
						Snd.later(0.2, func(): _icicle(ox, oy))
					T.iceBr = br
		"topo":
			if _mole > 0 and hasc("to_gigante"):
				T.moleBr = T.get("moleBr", 0) + 1
				if T.moleBr % max(25, 40 - int(2 * blv("to_gigante"))) == 0:
					Snd.later(0.2, _giant_mole)

func build_gasproof(o := {}) -> bool:
	if bd() == "explosivo": return hasc("ex_gas") and (_blast > 0 or blast_swing)
	if bd() == "hielo": return hasc("hi_escudo") and not o.is_empty() and frozen(o)
	return false

func build_pierce() -> bool:
	if bd() == "explosivo": return hasc("ex_escudos") and (_blast > 0 or blast_swing)
	if bd() == "estelar": return hasc("es_escudos") and T and not T.get("holes", []).is_empty()
	return false

func build_weak() -> bool:
	if bd() == "estelar": return hasc("es_ojo") and T and not T.get("holes", []).is_empty()
	if bd() == "topo": return _mole > 0 and hasc("to_valiente")
	return false

func build_nocap() -> bool:
	return _anti > 0

func build_dmg_mod(o: Dictionary) -> float:
	var m = 1.0
	if o.get("shock", 0.0) > clock:
		m *= 1.2 + 0.05 * blv("ra_electro")
	match bd():
		"hielo":
			if hasc("hi_escarcha") and frozen(o):
				if o.get("boss") or o.get("heart"): m *= 2.0 + 0.1 * blv("hi_escarcha")
				else: m *= 1.3 + 0.05 * blv("hi_escarcha")
		"topo":
			if hasc("to_ganas"):
				if _mole > 0:
					if clock - o.get("pHit", -9.0) < 1.2: m *= 2.0
				elif _blast == 0 and T and T.get("moles", []).any(func(ml): return ml.get("tgt") == o and ml.dig <= 0):
					m *= 2.0
			if _mole > 0 and hasc("to_valiente") and (o.get("boss") or o.get("heart")): m *= 2.0
	return m

# ---------------- monedas que golpean ----------------
func build_coin_speed() -> float:
	if bd() == "oro" and hasc("or_rebote"):
		return 1.25 + 0.08 * blv("or_rebote")
	return 1.0

func build_coins_spawned(n: int) -> void:
	if bd() != "oro" or not T or not hasc("or_avalancha"):
		return
	T.coinN = T.get("coinN", 0) + n
	if T.coinN >= T.get("coinNext", 100):
		T.coinNext = T.coinN + max(60, 100 - int(5 * blv("or_avalancha")))
		Snd.later(0.3, _avalanche)

func _avalanche() -> void:
	if mode != "mine" or not T or T.ending: return
	banner(D.L("¡Avalancha de oro!", "Gold avalanche!"), 1.2, true)
	Snd.sfx("jackpot")
	var u: float = V.u
	var v: float = max(1.0, round(S.bill.amount * 0.004 / 20.0))
	for i in 20:
		FX.coins.append({"x": D.rand(V.fx + 20 * u, V.fx + V.fw - 20 * u), "y": D.rand(V.fy + 20 * u, V.fy + V.fh - 20 * u), "z": D.rand(260, 420) * u, "vx": 0.0, "vy": 0.0, "vz": 0.0, "v": v, "age": 0.0, "wait": 2.0 + i * 0.02, "fly": false, "kind": "gold", "col": null, "spin": D.rand(0, 6.28), "moon": false, "rain": true})

## qué tanto alcance extra tienen las monedas de Oro gracias al área del pico (prueba de balance)

func build_coin(c: Dictionary, _dt: float) -> void:
	if bd() != "oro" or not T or not hasc("or_pesadas"):
		return
	var u: float = V.u
	if not c.has("hits"):
		c.hits = 6 if c.get("giant") else 1 + (1 + int(blv("or_rebote") / 2) if hasc("or_rebote") else 0)
		c.hitset = []
		if not c.get("rain"):
			# no le pega a la roca de la que salió
			for o in T.ores:
				if Vector2(o.x - c.x, o.y - c.y).length() < o.r * 1.1 and not (o.get("boss") or o.get("heart")):
					c.hitset.append(o)
		if hasc("or_iman"):
			c.wait *= 0.6
	if c.hits <= 0:
		return
	var reach: float = 30 * u if c.get("giant") else 0.0
	if c.fly:
		if not hasc("or_iman"): return
		for o in T.ores:
			if o.pop > 0.7 and o.hp > 0 and not (o in c.hitset) and Vector2(o.x - c.x, o.y - c.y).length() < o.r * 0.8 + reach:
				_coin_hit(c, o, 0.5)
				return
		return
	if c.z > 40 * u:
		return
	if hasc("or_fundido") and c.z <= 0 and not c.get("landed", false):
		c.landed = true
		var hitn = 0
		for o in T.ores.duplicate():
			if o.pop > 0.7 and o.hp > 0 and not (o in c.hitset) and Vector2(o.x - c.x, o.y - c.y).length() < o.r + 26 * u:
				var d: float = T.st.dmg * (0.2 + 0.05 * blv("or_fundido"))
				_coin += 1
				bdmg(o, max(1.0, d), c.x, c.y)
				_coin -= 1
				hitn += 1
		if hitn:
			FX.rings.append({"x": c.x, "y": c.y, "r": 26 * u, "life": 0.3, "max": 0.3})
	for o in T.ores:
		if o.pop > 0.7 and o.hp > 0 and not (o in c.hitset) and Vector2(o.x - c.x, o.y - c.y).length() < o.r * 0.9 + reach:
			_coin_hit(c, o, 1.0)
			break

func _coin_hit(c: Dictionary, o: Dictionary, k: float) -> void:
	if c.get("nb") and (o.get("boss") or o.get("heart")):
		c.hitset.append(o)
		return
	c.hits -= 1
	c.hitset.append(o)
	var d: float = T.st.dmg * (0.35 + 0.1 * blv("or_pesadas")) * k
	if o.type > 0 and hasc("or_cristal"): d *= 2.0 + 0.1 * blv("or_cristal")
	if o.get("guard") and hasc("or_soborno"): d *= 3.0
	if (o.get("boss") or o.get("heart")) and hasc("or_soborno"): d *= 2.0
	if c.get("giant"): d *= 4.0
	var u: float = V.u
	fxs("fx_chispa", c.x, c.y - c.z, {"n": 2, "s": 26 * u, "life": 0.2, "col": "#ffe08a"})
	if not c.get("giant"):
		c.vx = -c.vx * 0.7; c.vy = -c.vy * 0.7
	c.vz = max(c.vz, 140 * u)
	var n0: int = FX.coins.size()
	_coin += 1
	bdmg(o, max(1.0, d), c.x, c.y)
	_coin -= 1
	# las monedas que suelta el jefe al recibir una moneda ya no le pegan a él (si no, se hace una cadena sin fin)
	for i in range(n0, FX.coins.size()): FX.coins[i].nb = true

# ---------------- builds que se abren al vencer jefes ----------------
var MOLE_E: float = float(OS.get_environment("LP_MOLE_E")) if OS.get_environment("LP_MOLE_E") != "" else 1.0  # energía por cada picada del topo
const STARTERS = {"explosivo": "ex_mecha", "rayo": "ra_arco", "oro": "or_pesadas", "hielo": "hi_escarcha", "topo": "to_topo", "estelar": "es_polvo"}
const BUILD_UNLOCK = {"hielo": 0, "topo": 1, "estelar": 4}  # jefes vencidos que pide (0 = el Corazón)

func build_unlocked(id: String) -> bool:
	if not BUILD_UNLOCK.has(id) or D.ALL_BUILDS_OPEN: return true
	return META.get("bUnl", []).has(id)

func starter_cards() -> Array:
	var out = []
	for b in D.BUILDS:
		if build_unlocked(b.id): out.append(STARTERS[b.id])
	return out

## al vencer al Corazón o a un jefe se abre la build que toca (para la siguiente partida)
func _check_build_unlocks() -> void:
	if not S or not S.get("won", false): return
	var have: Array = META.get("bUnl", [])
	var beaten: int = int(S.get("bossN", 0))
	for id in BUILD_UNLOCK:
		if have.has(id) or beaten < BUILD_UNLOCK[id]: continue
		have.append(id)
		META.bUnl = have
		save_meta()
		var b = D.build_by_id(id)
		Snd.later(3.0, func():
			if mode != "mine" or not T: return
			banner(D.L("¡Build nueva: %s!" % b.n, "New build: %s!" % b.n), 2.2, true)
			text_fx(V.w / 2, V.fy + V.fh * 0.3, D.L("Escógela al empezar tu próxima partida", "Pick it when you start your next run"), b.col, 2.6, 17, {"slow": true})
			Snd.sfx("jackpot"))

# ---------------- cada cuadro ----------------
func build_tick(dt: float) -> void:
	if T.get("unlT", 0.0) <= 0:
		T.unlT = 1.0
		_check_build_unlocks()
	T.unlT -= dt
	match bd():
		"hielo": _ice_tick(dt)
		"topo": _mole_tick_all(dt)
		"estelar": _hole_tick(dt)
	if T.get("lampT", 0.0) > 0:
		T.lampT -= dt
		if T.lampT <= 0:
			T.lampT = 0.0
			super.out_of_energy()

func out_of_energy() -> void:
	if T and not T.ending and not promo and bd() == "topo" and hasc("to_lampara") and not T.get("lampUsed", false) and not T.get("moles", []).is_empty():
		T.lampUsed = true
		T.energy = 0
		T.lampT = 5.0 + blv("to_lampara") - 1
		banner(D.L("¡El topo sigue picando!", "The mole keeps digging!"), 1.4, true)
		return
	if T and T.get("lampT", 0.0) > 0: return
	super.out_of_energy()

# ================= HIELO =================
func frozen(o: Dictionary) -> bool:
	return o.get("ice", 0.0) > clock

func freeze(o: Dictionary, secs: float) -> void:
	if o.hp <= 0 or o.get("plant") or o.has("legend"): return
	if (o.get("boss") or o.get("heart")) and not hasc("hi_escarcha"): return
	if not frozen(o): o.iceSince = clock
	o.ice = max(o.get("ice", 0.0), clock + secs)

func ice_secs() -> float:
	return 4.0 + 0.4 * blv("hi_escarcha")

func _ice_on_hit(x: float, y: float, targets: Array, direct: Dictionary, dmg: float) -> void:
	var u: float = V.u
	if hasc("hi_escarcha"):
		for o in targets:
			if o.hp > 0: freeze(o, ice_secs())
	if hasc("hi_frio") and T.streak > 0 and T.streak % 4 == 0:
		var rr: float = 110 * u * (1 + 0.05 * blv("hi_frio"))
		for o in T.ores:
			if o.pop > 0.7 and Vector2(o.x - x, o.y - y).length() < rr + o.r * 0.5: freeze(o, ice_secs())
		FX.rings.append({"x": x, "y": y, "r": rr, "life": 0.45, "max": 0.45})
		text_fx(x, y - 60 * u, D.L("¡Frío!", "Chill!"), "#bff0ff", 0.8, 22, {"pop": 0.6})
		Snd.tone(1760, 0.18, "sine", 0.04)
	if T.get("eraT", 0.0) > clock and direct.hp > 0:
		_ice += 1
		if direct.get("boss") or direct.get("heart"):
			bdmg(direct, dmg * 2, x, y)
		else:
			bdmg(direct, direct.hp + 1, x, y)
			var others = T.ores.filter(func(n): return n != direct and n.hp > 0 and n.pop > 0.7 and not n.get("boss") and not n.get("heart") and not n.get("cursed") and not n.get("gas"))
			if others.size():
				var n = others[D.randi_r(0, others.size() - 1)]
				FX.beams.append({"x1": direct.x, "y1": direct.y - direct.r * 0.3, "x2": n.x, "y2": n.y - n.r * 0.3, "life": 0.35})
				bdmg(n, n.hp + 1, n.x, n.y)
		_ice -= 1

func _ice_tick(_dt: float) -> void:
	var stat_t: float = max(5.0, 9.0 - 0.4 * blv("hi_estatua"))
	for o in T.ores:
		if hasc("hi_congelador") and not o.has("iceIn"):
			o.iceIn = true
			if not o.get("boss") and not o.get("heart"): freeze(o, ice_secs())
		if frozen(o):
			if o.get("boss") and hasc("hi_cero"):
				o.hot = 0.0
				o.lastHit = clock  # congelado no regenera
			if hasc("hi_estatua") and not o.get("statue") and not o.get("boss") and not o.get("heart") and clock - o.get("iceSince", clock) >= stat_t:
				o.statue = true
				o.ice = clock + 9999.0
				text_fx(o.x, o.y - o.r * 1.4, D.L("¡Estatua!", "Statue!"), "#e6fbff", 1, 18, {"pop": 0.6})
				Snd.tone(2093, 0.2, "sine", 0.04)
			if randf() < 0.04:
				part({"x": o.x + D.rand(-o.r, o.r) * 0.7, "y": o.y - D.rand(0, o.r), "z": 0.0, "vx": 0.0, "vy": -10 * V.u, "vz": 0.0, "c": "#e6fbff", "life": 0.6, "s": D.rand(1.5, 2.5) * V.u, "float": true})

func _ice_shards(o: Dictionary) -> void:
	if _ice > 3: return
	var n: int = 3 + (1 if hasc("hi_cristal") else 0)
	var mult: float = (2.0 if hasc("hi_cristal") and biome() == "cristal" else 1.0)
	var near = T.ores.filter(func(m): return m.hp > 0 and m.pop > 0.7 and m != o)
	near.sort_custom(func(a, b): return Vector2(a.x - o.x, a.y - o.y).length() < Vector2(b.x - o.x, b.y - o.y).length())
	_ice += 1
	for m in near.slice(0, n):
		for i in 3:
			part({"img": "ch_diamante", "x": o.x, "y": o.y, "z": o.r * 0.4, "vx": (m.x - o.x) * 2.4 + D.rand(-30, 30), "vy": (m.y - o.y) * 2.4 + D.rand(-30, 30), "vz": D.rand(60, 160) * V.u, "c": "#bff0ff", "life": 0.5, "s": D.rand(2.2, 3.5) * V.u, "shard": true, "rot": D.rand(0, 6.28), "vr": D.rand(-12, 12)})
		var d: float = (T.st.dmg * 1.0 if (m.get("boss") or m.get("heart")) else ceil(m.max * (0.15 + 0.04 * blv("hi_anicos")))) * mult
		freeze(m, ice_secs())
		bdmg(m, d, m.x, m.y)
	_ice -= 1
	Snd.tone(2400, 0.08, "sine", 0.03)

func _blizzard() -> void:
	if mode != "mine" or not T or T.ending: return
	banner(D.L("¡Ventisca!", "Blizzard!"), 1.1, true)
	flash("200,240,255", 0.3)
	Snd.noise(0.8, 3000, 0.12)
	var os: Array = T.ores.filter(func(o): return o.pop > 0.7 and o.hp > 0)
	os.shuffle()
	for o in os.slice(0, int(ceil(os.size() * 0.5))):
		freeze(o, 5.0 + 0.3 * blv("hi_ventisca"))
	for i in 50:
		part({"x": D.rand(V.fx, V.fx + V.fw), "y": D.rand(V.fy, V.fy + V.fh * 0.6), "z": 0.0, "vx": D.rand(80, 200) * V.u, "vy": D.rand(60, 140) * V.u, "vz": 0.0, "c": "#ffffff", "life": D.rand(0.8, 1.6), "s": D.rand(1.5, 3) * V.u, "float": true})

func _icicle(x: float, y: float) -> void:
	if mode != "mine" or not T or T.ending: return
	var u: float = V.u
	var best = null
	var bn = -1
	for o in T.ores:
		var k = T.ores.filter(func(n): return Vector2(n.x - o.x, n.y - o.y).length() < 100 * u).size()
		if k > bn:
			bn = k; best = o
	var cx: float = best.x if best else x
	var cy: float = best.y if best else y
	banner(D.L("¡Témpano!", "Icicle!"), 1.0, true)
	FX.beams.append({"x1": cx, "y1": V.fy - 40 * u, "x2": cx, "y2": cy, "life": 0.4})
	FX.rings.append({"x": cx, "y": cy, "r": 100 * u, "life": 0.45, "max": 0.45})
	fxs("fx_boom", cx, cy, {"n": 3, "s": 180 * u, "life": 0.45, "col": "#bff0ff", "vr": 0.5, "grow": 0.4})
	FX.shake = max(FX.shake, 14)
	Snd.sfx("rumble"); Snd.tone(1900, 0.3, "sine", 0.05)
	_ice += 1
	for n in T.ores.duplicate():
		if n.hp > 0 and n.pop > 0.7 and Vector2(n.x - cx, n.y - cy).length() < 100 * u + n.r * 0.5:
			var d: float = T.st.dmg * 4 if (n.get("boss") or n.get("heart")) else ceil(n.max * (0.55 + 0.05 * blv("hi_avalancha")))
			freeze(n, ice_secs())
			bdmg(n, d, cx, cy)
	_ice -= 1

func _ice_age() -> void:
	if mode != "mine" or not T or T.ending: return
	T.eraT = clock + 5.0
	banner(D.L("¡ERA DE HIELO!", "ICE AGE!"), 1.8, true)
	flash("220,250,255", 0.7)
	FX.shake = 18.0
	Snd.sfx("jackpot")
	for o in T.ores:
		freeze(o, 5.5)

# ================= TOPO =================
func _mole_ok(o) -> bool:
	return o != null and o in T.ores and o.hp > 0 and o.pop >= 1

func _mole_want() -> int:
	if not hasc("to_topo"): return 0
	var n = 1
	if hasc("to_familia"): n += 2 if blv("to_familia") >= 4 else 1
	return n

func _mole_new(tmp: float) -> Dictionary:
	var x: float = D.rand(V.fx + 30 * V.u, V.fx + V.fw - 30 * V.u)
	var y: float = D.rand(V.fy + V.fh * 0.3, V.fy + V.fh - 20 * V.u)
	return {"x": x, "y": y, "ax": x, "ay": y, "bx": x, "by": y, "tgt": null, "cd": 0.5, "dig": 0.4, "digMax": 0.4, "sw": 0.0, "tmp": tmp, "side": 1.0 if randf() < 0.5 else -1.0}

func _mole_target(m: Dictionary):
	var taken = T.moles.filter(func(k): return k != m).map(func(k): return k.tgt)
	var cands = T.ores.filter(func(o): return o.pop >= 1 and o.hp > 0 and not o.get("cursed") and not o.get("plant") and not (hasc("to_listo") and o.get("gas")))
	if cands.is_empty(): return null
	var boss = cands.filter(func(o): return o.get("boss") or o.get("heart"))
	if not boss.is_empty():
		return boss[0]  # con jefe o Corazón en pantalla el topo siempre va por él
	if hasc("to_olfato"):
		var good = cands.filter(func(o): return (o.golden or o.vein or o.get("chest") or o.get("rainbow")) and not taken.has(o))
		if not good.is_empty(): cands = good
	var free = cands.filter(func(o): return not taken.has(o))
	if not free.is_empty(): cands = free
	var best = null
	var bd2 = INF
	for o in cands:
		var d2 = Vector2(o.x - m.x, o.y - m.y).length_squared()
		if d2 < bd2:
			bd2 = d2; best = o
	return best

func _mole_tick_all(dt: float) -> void:
	var want = _mole_want()
	var perm = T.moles.filter(func(m): return m.tmp <= 0).size()
	while perm < want:
		T.moles.append(_mole_new(0.0))
		perm += 1
	T.moles = T.moles.filter(func(m): return m.tmp <= 0 or m.tmp > clock)
	for m in T.moles:
		_mole_tick(m, dt)
	if hasc("to_listo"):
		T.gasPlugT = T.get("gasPlugT", 10.0) - dt
		if T.gasPlugT <= 0:
			T.gasPlugT = 10.0
			var gs = T.ores.filter(func(o): return o.gas and o.pop >= 1)
			if gs.size():
				var g = gs[0]
				g.gas = false
				text_fx(g.x, g.y - g.r * 1.3, D.L("¡El topo tapó el gas!", "The mole plugged the gas!"), "#d6a06a", 1.2, 17)
				for i in 10:
					part({"x": g.x + D.rand(-g.r, g.r), "y": g.y, "z": 2.0, "vx": D.rand(-60, 60) * V.u, "vy": D.rand(-20, 20) * V.u, "vz": D.rand(60, 160) * V.u, "c": "#6e5643", "life": 0.6, "s": D.rand(2, 4) * V.u, "rock": true})

func _mole_tick(m: Dictionary, dt: float) -> void:
	var u: float = V.u
	m.sw = max(0.0, m.sw - dt)
	if m.dig > 0:
		m.dig -= dt
		var k: float = 1.0 - max(0.0, m.dig) / m.digMax
		m.x = lerp(m.ax, m.bx, k)
		m.y = lerp(m.ay, m.by, k)
		if randf() < 0.5:
			part({"x": m.x, "y": m.y, "z": 2.0, "vx": D.rand(-40, 40) * u, "vy": D.rand(-15, 15) * u, "vz": D.rand(40, 100) * u, "c": "#6e5643" if randf() < 0.5 else "#4f3d30", "life": 0.4, "s": D.rand(1.5, 3) * u, "rock": true})
		return
	if _mole_ok(m.tgt) and not (m.tgt.get("boss") or m.tgt.get("heart")) and T.ores.any(func(o): return (o.get("boss") or o.get("heart")) and o.hp > 0 and o.pop >= 1):
		m.tgt = null  # apareció el jefe: deja la roca y va por él
	if not _mole_ok(m.tgt):
		var nt = _mole_target(m)
		if nt == null: return
		m.tgt = nt
		m.side = 1.0 if nt.x < V.fx + V.fw / 2 else -1.0
		m.ax = m.x; m.ay = m.y
		m.bx = nt.x + m.side * nt.r * 1.0
		m.by = nt.y + nt.r * 0.45
		var dist: float = Vector2(m.bx - m.ax, m.by - m.ay).length()
		m.digMax = clamp(dist / (420 * u), 0.15, 0.6)
		m.dig = m.digMax
		if hasc("to_tunel"):
			_mole += 1
			for o in T.ores.duplicate():
				if o == nt or o.hp <= 0 or o.pop < 1: continue
				var t: float = clamp((Vector2(o.x, o.y) - Vector2(m.ax, m.ay)).dot(Vector2(m.bx - m.ax, m.by - m.ay)) / max(1.0, dist * dist), 0, 1)
				var p = Vector2(m.ax, m.ay).lerp(Vector2(m.bx, m.by), t)
				if p.distance_to(Vector2(o.x, o.y)) < o.r + 10 * u:
					bdmg(o, T.st.dmg * (0.5 + 0.1 * blv("to_tunel")), o.x, o.y)
			_mole -= 1
		return
	m.cd -= dt
	var free: bool = m.tmp > 0 or T.get("lampT", 0.0) > 0
	if m.cd <= 0 and not free and (T.get("moleCh", 0.0) < 1.0 or T.energy < MOLE_E):
		m.cd = 0.0
		return
	if m.cd <= 0:
		if not free:
			T.moleCh -= 1.0
			T.energy -= MOLE_E  # el topo también te cansa: cada picada gasta energía
			if T.energy <= 0 and not T.ending and not T.overtime:
				T.energy = 0
				Snd.later(0.6, func(): if T and T.energy <= 0 and not T.ending and not T.overtime: out_of_energy())
		m.cd = max(0.4, 0.9 - 0.06 * blv("to_topo")) * D.rand(0.9, 1.1)
		m.sw = 0.18
		var o = m.tgt
		var d: float = T.st.dmg * (1.2 + 0.25 * blv("to_garras"))
		var hx: float = o.x
		var hy: float = o.y
		if o.get("boss") and hasc("to_valiente"):
			var p = weak_pos(o); hx = p.x; hy = p.y
		_mole += 1
		bdmg(o, d, hx, hy)
		_mole -= 1
		Snd.tone(D.rand(180, 240), 0.05, "triangle", 0.03)
		for i in 3:
			part({"img": chunk_key(o), "x": o.x - m.side * o.r * 0.6, "y": o.y, "z": o.r * 0.3, "vx": -m.side * D.rand(40, 140) * u, "vy": D.rand(-60, 60) * u, "vz": D.rand(60, 180) * u, "c": "#a3846a", "life": 0.5, "s": D.rand(1.5, 2.5) * u, "shard": true, "rot": D.rand(0, 6.28), "vr": D.rand(-12, 12)})

func _giant_mole() -> void:
	if mode != "mine" or not T or T.ending: return
	var u: float = V.u
	var best = null
	var bn = -1
	for o in T.ores:
		var k = T.ores.filter(func(n): return Vector2(n.x - o.x, n.y - o.y).length() < 110 * u).size()
		if k > bn:
			bn = k; best = o
	if best == null: return
	T.gmole = {"x": best.x, "y": best.y + 30 * u, "t": 1.4}
	banner(D.L("¡Topo gigante!", "Giant mole!"), 1.3, true)
	FX.shake = 20.0
	Snd.sfx("rumble")
	FX.rings.append({"x": best.x, "y": best.y, "r": 110 * u, "life": 0.5, "max": 0.5, "red": true})
	_mole += 1
	for n in T.ores.duplicate():
		if n.hp > 0 and n.pop > 0.7 and Vector2(n.x - best.x, n.y - best.y).length() < 110 * u + n.r * 0.5:
			var d: float = T.st.dmg * 5 if (n.get("boss") or n.get("heart")) else ceil(n.max * 0.75)
			bdmg(n, d, n.x, n.y)
	_mole -= 1

func _mole_army() -> void:
	if mode != "mine" or not T or T.ending: return
	banner(D.L("¡EJÉRCITO DE TOPOS!", "MOLE ARMY!"), 1.6, true)
	Snd.sfx("jackpot")
	for i in 8:
		T.moles.append(_mole_new(clock + 6.0))

# ================= ESTELAR =================
func _cluster_center(r: float, avoid := Vector2(-9999, -9999)):
	var best = null
	var bn = -1.0
	for o in T.ores:
		if o.pop < 0.7: continue
		var k = float(T.ores.filter(func(n): return Vector2(n.x - o.x, n.y - o.y).length() < r).size())
		if Vector2(o.x, o.y).distance_to(avoid) < r * 1.5: k -= 100
		if k > bn:
			bn = k; best = o
	return best

func _open_hole(x: float, y: float, main: bool) -> void:
	if mode != "mine" or not T or T.ending: return
	var u: float = V.u
	if not main:
		var c = _cluster_center(90 * u, Vector2(x, y))
		if c == null: return
		x = c.x; y = c.y
	var k: int = int(T.get("holesN", 0))
	var mult: float = (1.0 + 0.15 * min(k, 6)) if hasc("es_masa") else 1.0
	var r: float = 70 * u * ((1.35 + 0.05 * blv("es_gravedad")) if hasc("es_gravedad") else 1.0) * sqrt(mult)
	var life: float = 2.5 + (1.0 if hasc("es_gravedad") else 0.0)
	if main: T.holesN = k + 1
	var crunch: bool = main and hasc("es_crunch") and not T.get("crunchDone", false) and T.holesN >= 4
	T.holes.append({"x": x, "y": y, "r": r, "life": life, "max": life, "tick": 0.0, "mult": mult, "crunch": crunch})
	if main:
		banner(D.L("¡Agujero negro!", "Black hole!") if not crunch else "¡BIG CRUNCH!", 1.2 if not crunch else 2.0, true)
	FX.shake = max(FX.shake, 10)
	Snd.tone(70, 0.9, "sine", 0.12, 0.6); Snd.noise(0.6, 200, 0.2)
	flash("120,60,200", 0.25)
	if hasc("es_escudos"):
		for o in T.ores:
			if o.get("boss"): o.shield = 0.0
	if hasc("es_guardias"):
		_star += 1
		for g in T.ores.duplicate():
			if g.get("guard") and g.hp > 0:
				FX.beams.append({"x1": x, "y1": y, "x2": g.x, "y2": g.y, "life": 0.4})
				bdmg(g, g.hp + 1, g.x, g.y)
		_star -= 1
	if hasc("es_meteoros") and main:
		var big = T.ores.filter(func(o): return o.pop >= 1 and o.hp > 0 and not o.get("cursed"))
		big.sort_custom(func(a, b): return a.max > b.max)
		var i = 0
		for o in big.slice(0, 4):
			var oo = o
			Snd.later(0.25 + i * 0.18, func(): _meteor(oo))
			i += 1
	if crunch:
		T.crunchDone = true
		Snd.later(0.6, _big_crunch)
	if main and hasc("es_gemelos"):
		_open_hole(x, y, false)

func _meteor(o: Dictionary) -> void:
	if mode != "mine" or not T or T.ending or not (o in T.ores) or o.hp <= 0: return
	var u: float = V.u
	if Art.has("fx_meteoro"):
		# primero cae (arte de Ricardo: viene de arriba a la derecha) y luego pega
		FX.beams.append({"met": true, "x1": o.x + 120 * u, "y1": o.y - 260 * u, "x2": o.x, "y2": o.y, "life": 0.3, "max": 0.3})
		Snd.later(0.3, func(): _meteor_hit(o))
		return
	_meteor_hit(o)

func _meteor_hit(o: Dictionary) -> void:
	if mode != "mine" or not T or T.ending or not (o in T.ores) or o.hp <= 0: return
	var u: float = V.u
	if not Art.has("fx_meteoro"): FX.beams.append({"x1": o.x - 80 * u, "y1": V.fy - 40 * u, "x2": o.x, "y2": o.y, "life": 0.35})
	fxs("fx_boom", o.x, o.y, {"n": 3, "s": o.r * 3.5, "life": 0.45, "col": "#c08bff", "vr": 0.5, "grow": 0.4})
	FX.shake = max(FX.shake, 8)
	Snd.noise(0.25, 500, 0.25)
	_star += 1
	bdmg(o, T.st.dmg * 3 if (o.get("boss") or o.get("heart")) else ceil(o.max * 0.5), o.x, o.y)
	_star -= 1

func _hole_tick(dt: float) -> void:
	var u: float = V.u
	for h in T.holes:
		h.life -= dt
		h.tick -= dt
		if randf() < 0.8:
			var a = D.rand(0, 6.28)
			var rr: float = h.r * D.rand(0.8, 1.3)
			part({"x": h.x + cos(a) * rr, "y": h.y + sin(a) * rr * 0.6, "z": 0.0, "vx": -cos(a) * rr * 2.2 - sin(a) * 80 * u, "vy": -sin(a) * rr * 1.3 + cos(a) * 50 * u, "vz": 0.0, "c": "#d8b8ff" if randf() < 0.5 else "#7a4cff", "life": 0.45, "s": D.rand(1.5, 3) * u, "float": true})
		if h.tick <= 0:
			h.tick = 0.25
			_star += 1
			for o in T.ores.duplicate():
				if o.hp <= 0 or o.pop < 0.7: continue
				if Vector2(o.x - h.x, o.y - h.y).length() > h.r + o.r * 0.5: continue
				if o.get("boss") or o.get("heart"):
					if hasc("es_anti"):
						_anti += 1
						bdmg(o, o.max * (0.0025 + 0.0003 * blv("es_anti")) * h.mult, h.x, h.y)
						_anti -= 1
					else:
						bdmg(o, T.st.dmg * 1.2 * h.mult, h.x, h.y)
				else:
					bdmg(o, ceil(o.max * 0.07 * (1 + 0.1 * blv("es_polvo")) * h.mult), h.x, h.y)
			_star -= 1
	var closed = T.holes.filter(func(h): return h.life <= 0)
	T.holes = T.holes.filter(func(h): return h.life > 0)
	for h in closed:
		if hasc("es_supernova"): _supernova(h)

func _supernova(h: Dictionary) -> void:
	if mode != "mine" or not T or T.ending: return
	banner(D.L("¡Supernova!", "Supernova!"), 1.0, true)
	flash("230,200,255", 0.55)
	FX.shake = max(FX.shake, 16)
	FX.rings.append({"x": h.x, "y": h.y, "r": V.fw * 0.6, "life": 0.5, "max": 0.5})
	Snd.sfx("rumble")
	_star += 1
	for n in T.ores.duplicate():
		if n.hp > 0 and n.pop > 0.7:
			bdmg(n, T.st.dmg * 3 if (n.get("boss") or n.get("heart")) else ceil(n.max * (0.2 + 0.03 * blv("es_supernova"))), n.x, n.y)
	_star -= 1

func _big_crunch() -> void:
	if mode != "mine" or not T or T.ending: return
	flash("255,255,255", 0.9)
	FX.shake = 30.0
	stop_t(0.25)
	Snd.sfx("jackpot"); Snd.sfx("rumble")
	_star += 1
	for n in T.ores.duplicate():
		if n.hp <= 0 or n.pop < 0.7: continue
		if n.get("boss") or n.get("heart"):
			_anti += 1
			bdmg(n, n.max * (0.06 + 0.005 * (blv("es_crunch") - 1)), n.x, n.y)
			_anti -= 1
		elif not n.get("cursed"):
			bdmg(n, n.hp + 1, n.x, n.y)
	_star -= 1
