extends Node
## Estado de la partida (S), lo que se queda entre partidas (META), ajustes (CFG)
## y todas las reglas que no son de la mina.

var S = null          # partida (Dictionary) o null
var T = null          # turno en la mina (Dictionary) o null
var mode = "title"   # title | mine | hub | intro
var best = 0
var META = {}
var CFG = {"music": true, "vib": true, "low": false, "soft": false}
var muted = false
var ui = null          # nodo principal (main.gd), para mostrar cosas en pantalla

func _ready() -> void:
	randomize()
	best = int(_read("lp2_best", 0))
	META = {"notes": 0, "col": {}, "ach": {}, "retos": 0, "chars": {}, "syn": {}, "pep": 0, "up": {}}
	var m = _read("lp2_meta", null)
	if m is Dictionary:
		for k in m.keys():
			META[k] = m[k]
	if not META.has("ah"):
		META.ah = META.get("pep", 0) * 40
		META.pep = 0
		META.open = META.get("open", {})
	for k in ["col", "ach", "chars", "syn", "up", "open", "tro", "leg"]:
		if not (META.get(k) is Dictionary):
			META[k] = {}
	var c = _read("lp2_cfg", null)
	if c is Dictionary:
		for k in c.keys():
			CFG[k] = c[k]
	muted = str(_read("lp2_mute", "0")) == "1"

# ---------------- guardado (archivos en user://) ----------------
func _read(key: String, def):
	var p = "user://%s.json" % key
	if not FileAccess.file_exists(p):
		return def
	var f = FileAccess.open(p, FileAccess.READ)
	var v = JSON.parse_string(f.get_as_text())
	return def if v == null else v

func _write(key: String, v) -> void:
	var f = FileAccess.open("user://%s.json" % key, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(v))

func save() -> void:
	if S:
		_write("lp2_save", S)

func load_save():
	var s = _read("lp2_save", null)
	if s is Dictionary and s.get("bill") is Dictionary:
		return _fix_types(s)
	return null

func clear_save() -> void:
	if FileAccess.file_exists("user://lp2_save.json"):
		DirAccess.remove_absolute("user://lp2_save.json")

func save_meta() -> void:
	_write("lp2_meta", META)

func save_cfg() -> void:
	_write("lp2_cfg", CFG)

func save_best() -> void:
	_write("lp2_best", best)

func save_mute() -> void:
	_write("lp2_mute", "1" if muted else "0")

## el JSON devuelve todo como float; los índices tienen que ser enteros
func _fix_types(s: Dictionary) -> Dictionary:
	for k in ["day", "billsPaid", "pick", "gambleDay", "seenOre", "bossN", "wonAt", "cardPicks", "qSwap"]:
		if s.has(k) and s[k] != null:
			s[k] = int(s[k])
	s.picks = s.get("picks", [0]).map(func(x): return int(x))
	for k in ["skills", "trinkets", "paths", "sealed"]:
		if s.has(k):
			s[k] = s[k].map(func(x): return str(x))
	if s.has("market") and s.market is Dictionary:
		s.market.up = int(s.market.up)
		s.market.down = int(s.market.down)
	s.bill.num = int(s.bill.num)
	s.bill.daysLeft = int(s.bill.daysLeft)
	for q in s.get("quests", []):
		q.g = int(q.g)
	return s

# ---------------- profundidad, zonas y paisajes ----------------
func boss_gate() -> float:
	var n: int = S.get("bossN", 0) if S else 0
	return D.BOSSES[n].d if n < D.BOSSES.size() else INF

func raw_depth() -> int:
	if S and S.get("won", false):
		var w = S.get("wonAt")
		return max(0, S.billsPaid - (S.billsPaid if w == null else int(w)))
	return 0

func depth() -> int:
	if S and S.get("won", false):
		return int(min(boss_gate(), raw_depth()))
	return 0

func zone_idx() -> int:
	var d = depth()
	return 8 + d if d else min(8, S.billsPaid if S else 0)

func zone_name() -> String:
	return D.ZONES[min(D.ZONES.size() - 1, zone_idx())]

func biome() -> String:
	return biome_of_depth(depth())

func biome_of_depth(d: int) -> String:
	if not d: return "mina"
	if d <= 4: return "cristal"
	if d <= 6: return "ciudad"
	if d <= 8: return "lava"
	if d <= 12: return "nucleo"
	if d <= 15: return "luna"
	if d <= 18: return "alien"
	return "vacio"

func zone_biome(i: int) -> String:
	return biome_of_depth(max(0, i - 8))

func cred_of(b: Dictionary) -> Dictionary:
	if b.get("boss"):
		return D.CREDITORS[6]
	return D.CREDITORS[(int(b.num) - 1) % D.CREDITORS.size()]

func ac_key(c: Dictionary) -> String:
	return "ac_" + D.AC_KEYS[D.CREDITORS.find(c)]

func char_key(id) -> String:
	return "minero" if (id == null or id == "" or id == "tomas") else "minero_" + str(id)

# ---------------- amuletos, maestrías, herramientas ----------------
func tr_lv(id: String) -> int:
	return int(S.get("tlv", {}).get(id, 1)) if S else 1

func tr_cost(t: Dictionary) -> float:
	return D.nice_round(t.price * pow(3.5, tr_lv(t.id)))

func m_lv(b: int) -> int:
	if not S or not S.has("mast"):
		return 0
	var m = S.mast
	if m is Array:
		return int(m[b]) if b < m.size() and m[b] != null else 0
	return int(m.get(str(b), 0))

func m_set(b: int, v: int) -> void:
	if not S.has("mast") or S.mast is Array:
		var d = {}
		if S.has("mast"):
			for i in S.mast.size():
				if S.mast[i] != null:
					d[str(i)] = S.mast[i]
		S.mast = d
	S.mast[str(b)] = v

func m_cost(b: int) -> float:
	return D.nice_round(1.2e6 * pow(2.1, m_lv(b)))

func tool_price(t: Dictionary) -> float:
	return D.nice_round(t.base * pow(2.2, S.billsPaid))

func up_lv(id: String) -> int:
	return int(META.get("up", {}).get(id, 0))

func up_cost(u: Dictionary) -> float:
	return u.cost * 25 * pow(2, up_lv(u.id))

# ---------------- evento del día ----------------
func ev_of():
	var e = S.get("event")
	if e == null:
		return null
	if e is String:
		var d0 = D.by_id("EVENTS", e)
		S.event = {"id": e, "v": D.event_roll(e)} if d0 else null
		if not d0:
			return null
	var d = D.by_id("EVENTS", S.event.id)
	if d == null:
		return null
	var r: Dictionary = d.duplicate()
	r.v = S.event.v
	return r

# ---------------- caminos y sinergias ----------------
func path_of_card(id: String):
	var bc = D.by_id("CARDS", id)
	if bc and bc.get("build"):
		var b = D.build_by_id(bc.build)
		return {"id": b.id, "n": b.n, "col": b.col, "ic": b.ic, "build": true}
	for p in D.PATHS:
		if id in p.cards:
			return p
	return null

func path_of_syn(id: String):
	for p in D.PATHS:
		if id in p.syn:
			return p
	return null

## cada build trae los bonos del camino viejo que se le parece (propuesta 0.57)
const BUILD_PATH = {"explosivo": "terremoto", "rayo": "demoledor", "oro": "magnate", "hielo": "demoledor", "topo": "incansable", "estelar": "magnate"}
var path_bonus := true
var promo := false  # solo para grabar el video: sin avisos ni consejos

var build_dmg := 0.5  # daño extra por cada nivel de carta de tu build

func build_levels() -> int:
	var n = 0
	if S and S.get("build"):
		for c in D.CARDS:
			if c.get("build") == S.build: n += int(S.cards.get(c.id, 0))
	return n

func build_base_fx(s: Dictionary) -> void:
	if build_dmg <= 0 or not S.get("build"): return
	var n = build_levels()
	s.dmg += build_dmg * n
	s.valueMult += (0.02 if S.build == "oro" else 0.05) * n
	match S.build:
		"explosivo":
			s.radiusMult += 0.03 * n
			s.rocks += 0.15 * n
		"rayo": s.crit += 0.01 * n
		"oro": s.goldenChance += 0.002 * n
		"hielo": s.radiusMult += 0.02 * n
		"topo": s.rocks += 0.1 * n
		"estelar": s.crit += 0.005 * n

func build_path() -> String:
	if not path_bonus or not S or not S.get("build"): return ""
	return BUILD_PATH.get(S.build, "")

func fam_count(p: Dictionary) -> int:
	var a = 0
	if p.id == build_path():
		for c in build_pool():
			a += int(S.cards.get(c.id, 0))
	for id in p.cards:
		a += int(S.cards.get(id, 0))
	return a

func path_tier(p: Dictionary) -> int:
	var n = 0
	for t in p.tiers:
		if fam_count(p) >= t[0]:
			n += 1
	return n

func has_path(id: String) -> bool:
	if S and S.get("build") == id: return true
	if id != "" and id == build_path(): return true
	return S.has("paths") and id in S.paths

func syn_ok(x: Dictionary) -> bool:
	var p = path_of_syn(x.id)
	return p == null or has_path(p.id)

func path_fx(s: Dictionary) -> void:
	for p in D.PATHS:
		if has_path(p.id):
			D.path_now(p.id, s)
			var n = fam_count(p)
			for i in p.tiers.size():
				if n >= p.tiers[i][0]:
					D.path_tier_fx(p.id, i, s)

func need_path() -> bool:
	return false  # los caminos viejos se cambiaron por las builds de cartas

func _req_all(x: Dictionary) -> bool:
	for id in x.req:
		if not S.cards.get(id, 0):
			return false
	return true

func active_syn() -> Array:
	var out = []
	for x in D.SYNERGIES:
		if _req_all(x) and syn_ok(x):
			out.append(x.id)
	return out

func synergy_for(id: String):
	for x in D.SYNERGIES:
		if not syn_ok(x) or not (id in x.req) or _req_all(x):
			continue
		var ok = true
		for q in x.req:
			if q != id and not S.cards.get(q, 0):
				ok = false
		if ok:
			return x
	return null

func is_open(id: String) -> bool:
	return bool(META.get("open", {}).get(id, false))

func card_open(id: String) -> bool:
	return id in D.BASIC_CARDS or is_open("c:" + id)

func path_open(id: String) -> bool:
	return id == "demoledor" or is_open("p:" + id)

# ---------------- builds de cartas ----------------
## nivel (con rendimiento decreciente) de una carta de build; 0 si no la tienes
func blv(id: String) -> float:
	var n = S.cards.get(id, 0) if S else 0
	return D.eff_lv(n) if n else 0.0

## ¿ya se abrió este grupo de cartas de la build? (se abren al LLEGAR a la zona del jefe)
func build_tier_open(tier: int) -> bool:
	if tier <= 1: return true
	if tier == 2: return S.billsPaid >= 10 or S.get("won", false)
	var k = tier - 3
	if not S.get("won", false) or k >= D.BOSSES.size(): return false
	return S.get("bossN", 0) > k or raw_depth() >= int(D.BOSSES[k].d)

func build_pool() -> Array:
	var b = S.get("build")
	if not b: return []
	return D.CARDS.filter(func(c): return c.get("build") == b and build_tier_open(int(c.tier)))

## cartas de la build que se abrieron y todavía no se anuncian
func build_check_new() -> Array:
	if not S.get("build"): return []
	var ann: Array = S.get("bAnn", [])
	var out = []
	for c in build_pool():
		if int(c.tier) >= 2 and not ann.has(c.id):
			out.append(c)
			ann.append(c.id)
			S.bNew = S.get("bNew", []) + [c.id]
	S.bAnn = ann
	return out

# ---------------- partida nueva, día, facturas ----------------
func new_game(ch := "tomas") -> void:
	S = {"money": 0.0, "day": 1, "billsPaid": 0, "bill": null, "skills": [], "cards": {}, "picks": [0], "pick": 0, "trinkets": [], "gambleDay": 0, "seenOre": 1, "best": 0, "totalLoot": 0.0, "tools": {}, "char": ch if ch else "tomas"}
	S.bill = make_bill(0)
	roll_day()
	S.money += 25 * up_lv("ahorros")
	if up_lv("pico"):
		S.picks.append(1)
		S.pick = 1
	if up_lv("canario"):
		S.tools.canario = S.tools.get("canario", 0) + 1
	if up_lv("plazo"):
		S.bill.daysLeft += 1

func roll_day() -> void:
	var n = unlocked_count()
	var lo: int = max(0, n - 6)
	if n - lo >= 2:
		var up = D.randi_r(lo, n - 1)
		var down = D.randi_r(lo, n - 1)
		while down == up:
			down = D.randi_r(lo, n - 1)
		S.market = {"up": up, "down": down}
	else:
		S.market = null
	var c = D.CHALLENGES[D.randi_r(0, D.CHALLENGES.size() - 1)]
	S.ch = {"id": c.id, "n": D.challenge_n(c.id, min(12, zone_idx()))}
	var ev = null
	if S.day >= 2 and randf() < 0.45:
		var prev = S.event.id if S.get("event") is Dictionary else null
		var pool = D.EVENTS.filter(func(e): return e.id != prev)
		var e = pool[D.randi_r(0, pool.size() - 1)]
		ev = {"id": e.id, "v": D.event_roll(e.id)}
	S.event = ev

func ensure_save() -> void:
	if not S.has("tools") or not (S.tools is Dictionary):
		S.tools = {}
	if not S.has("cardPicks"):
		S.cardPicks = S.get("cards", {}).size()
	if S.get("won", false) and S.get("wonAt") == null:
		S.wonAt = S.billsPaid
	if S.get("won", false) and S.get("bossN") == null:
		var rd = raw_depth()
		S.bossN = D.BOSSES.filter(func(b): return b.d < rd).size()
	fill_quests()
	if not S.has("ch"):
		roll_day()

func make_bill(i: int) -> Dictionary:
	var boss = D.SEVERO_RULES[D.randi_r(0, D.SEVERO_RULES.size() - 1)].id if (i + 1) % 3 == 0 else null
	var from: String
	var title: String
	if boss:
		from = D.CREDITORS[6].from
		title = D.L("Cobro especial", "Special charge")
	else:
		from = D.CREDITORS[i % D.CREDITORS.size()].from
		title = D.CREDITORS[i % D.CREDITORS.size()].title
	var days: int = (3 if i == 0 else 4) + (int(stats().extraDays) if S else 0)
	var deep = 0.0
	if S and S.get("won", false):
		var w = S.get("wonAt")
		deep = min(boss_gate(), max(0, i - (i if w == null else int(w))))
	var amt = D.nice_round(160 * pow(3, min(i, 8)) * pow(1.65, max(0, i - 8)) * pow(1.2, deep))
	return {"num": i + 1, "from": from, "title": title, "boss": boss, "amount": amt, "daysLeft": days, "acct": str(1000 + ((i * 7919) % 9000))}

func stats() -> Dictionary:
	var z: int = S.billsPaid if S else 0
	var s = {"bigChance": min(0.3, 0.02 + 0.025 * z), "veinChance": min(0.2, 0.02 + 0.02 * (z - 2)) if z >= 2 else 0.0, "veinMax": 3 if z >= 5 else 2, "goldenChance": 0.003 + 0.001 * z, "rainbow": 0.0, "rainbowValue": 1.0, "dmgMult": 1.0, "gasChance": 0.06, "chain": 0.0, "streakCap": 5, "quakeMult": 1.0, "marketUp": 2.0, "goldenLoot": 5.0, "veinDmg": 0.3, "regenCapMult": 0.5, "streakStep": 8, "streakShield": 0, "dmg": 0.0, "crit": 0.05, "critMult": 2.0, "radiusMult": 1.0, "energyMax": 40.0, "valueMult": 1.0, "rocks": 7.0, "jackpot": 0.0, "coalBonus": 0.0, "freeHit": 0.0, "spawnRate": 1.0, "doubleHit": 0.0, "dynamite": 0.0, "energyPerBreak": 0.0, "interest": 0.0, "seismic": 0, "extraDays": 0}
	var p = D.PICKS[S.pick]
	s.dmg += p.dmg
	s.radiusMult *= p.get("rad", 1.0)
	for id in S.skills:
		D.skill_fx(id, s)
	for id in S.trinkets:
		D.trinket_fx(id, s, tr_lv(id))
	for b in 4:
		if m_lv(b):
			D.mastery_fx(b, s, m_lv(b))
	for id in S.cards.keys():
		D.card_fx(id, s, D.eff_lv(S.cards[id]))
	build_base_fx(s)
	for c in D.COLLECTION:
		if c.items.all(func(it): return META.col.get(it, false)):
			D.col_fx(c.id, s)
	for x in D.SYNERGIES:
		if _req_all(x) and syn_ok(x):
			D.syn_fx(x.id, s)
	path_fx(s)
	D.char_fx(S.get("char", "tomas"), s)
	s.crit = min(s.crit, 0.75); s.doubleHit = min(s.doubleHit, 0.6); s.dynamite = min(s.dynamite, 0.5); s.jackpot = min(s.jackpot, 0.25)
	s.interest = min(s.interest, 0.3); s.energyPerBreak = min(s.energyPerBreak, 1.5); s.goldenChance = min(s.goldenChance, 0.35); s.bigChance = min(s.bigChance, 0.6); s.veinChance = min(s.veinChance, 0.8); s.rocks = min(s.rocks, 22)
	town_fx(s)
	s.energyMax += 3 * up_lv("termo"); s.crit += 0.02 * up_lv("pulso"); s.valueMult += 0.05 * up_lv("ojo")
	s.dmg = round(s.dmg * s.dmgMult)
	return s

func day_stats() -> Dictionary:
	var s = stats()
	var rule = S.bill.get("boss")
	if rule == "lampara": s.energyMax = round(s.energyMax * 0.8)
	if rule == "sinsuerte":
		s.jackpot = -1.0
		s.goldenChance = 0.0
	if rule == "gas": s.gasChance = 0.18
	if depth(): s.gasChance += min(0.08, 0.008 * depth())
	var ev = ev_of()
	if ev:
		D.event_fx(ev.id, s, ev.v)
	return s

func streak_mult() -> float:
	if not T:
		return 1.0
	return 1 + min(T.st.get("streakCap", 5), floor(T.streak / T.st.get("streakStep", 8))) * 0.2

func unlocked_count() -> int:
	var d = depth()
	if d:
		return min(D.ORES.size(), 9 + d)
	return min(9, 1 + S.billsPaid)

# ---------------- el pueblo ----------------
func town_lv(id: String) -> int:
	return int(S.get("town", {}).get(id, 0)) if S else 0

func town_total() -> int:
	var a = 0
	for b in D.TOWN:
		a += town_lv(b.id)
	return a

func town_cost(b: Dictionary) -> float:
	return D.nice_round(S.bill.amount * b.k * pow(1.7, town_lv(b.id)))

func town_fx(s: Dictionary) -> void:
	s.energyMax += 3 * town_lv("casa"); s.crit += 0.02 * town_lv("capilla"); s.valueMult += 0.04 * town_lv("escuela"); s.goldenChance += 0.004 * town_lv("estacion")
	s.dmgMult *= 1 + 0.04 * town_lv("herreria"); s.regenCapMult += 0.04 * town_lv("cantina"); s.jackpot += 0.01 * town_lv("kiosco"); s.marketUp += 0.2 * town_lv("mercado")

# ---------------- encargos ----------------
func boss_now() -> bool:
	if not S.get("won", false):
		return S.billsPaid >= 10
	var n: int = S.get("bossN", 0)
	return n < D.BOSSES.size() and raw_depth() >= D.BOSSES[n].d

func new_quest() -> Dictionary:
	var have = S.get("quests", []).map(func(q): return q.id)
	var pool = D.QUESTS.filter(func(q): return not (q.id in have) and D.quest_ok(q.id))
	var Q = pool[D.randi_r(0, pool.size() - 1)]
	var arg = D.ore_arg() if Q.id == "mena" else null
	return {"id": Q.id, "arg": arg, "n": D.quest_n(Q.id), "p": 0, "done": false, "g": D.QGIVERS[D.randi_r(0, D.QGIVERS.size() - 1)]}

func fill_quests() -> void:
	if not S.has("quests"):
		S.quests = []
	S.quests = S.quests.filter(func(q): return q.id != "carrito")
	while S.quests.size() < 3:
		S.quests.append(new_quest())

func q_def(q: Dictionary) -> Dictionary:
	return D.by_id("QUESTS", q.id)

func q_text(q: Dictionary) -> String:
	return D.quest_t(q.id, q.n, q.get("arg"))

func q_reward(q: Dictionary) -> Dictionary:
	var w: float = q_def(q).w
	return {"m": D.nice_round(S.bill.amount * 0.025 * w), "ah": int(10 * w + 3 * D.qz())}

func q_ev(k: String, amt := 1.0, arg = null) -> void:
	if not S or not S.has("quests"):
		return
	for q in S.quests:
		if q.done or q.id != k or (q.get("arg") != null and q.arg != arg):
			continue
		q.p = max(q.p, amt) if q_def(q).get("max", false) else q.p + amt
		if q.p >= q.n:
			q.p = q.n
			q.done = true
			toast(D.L("¡Encargo cumplido! %s" % q_text(q), "Job done! %s" % q_text(q)))
			var fs = [784, 988, 1175]
			for i in 3:
				Snd.later(i * 0.09, func(): Snd.tone(fs[i], 0.12, "triangle", 0.05))

func claim_quest(i: int) -> void:
	if i >= S.quests.size():
		return
	var q: Dictionary = S.quests[i]
	if not q.done:
		return
	var rw = q_reward(q)
	S.money += rw.m
	META.ah = META.get("ah", 0) + rw.ah
	META.qTotal = int(META.get("qTotal", 0)) + 1
	var gift = ""
	if META.qTotal % 5 == 0:
		var tl = D.TOOLS[D.randi_r(0, D.TOOLS.size() - 1)]
		S.tools[tl.id] = min(D.TOOL_MAX, S.tools.get(tl.id, 0) + 1)
		gift = " · +1 " + tl.n
	if META.qTotal >= 5: ach("encargos")
	if META.qTotal >= 25: ach("heroe")
	S.quests[i] = new_quest()
	save_meta(); save(); Snd.sfx("pay")
	toast(D.L("Cobraste %s y %d para la abuela%s" % [D.fmt(rw.m), rw.ah, gift], "You got %s and %d for grandma%s" % [D.fmt(rw.m), rw.ah, gift]))
	if ui: ui.render_hub()

func next_goal() -> String:
	var pc = func(a, b): return max(1, ceil(float(a) / b * 100))
	if not S.get("won", false):
		var n: int = 10 - S.billsPaid
		if n > 0:
			return D.L("Meta: paga %d %s más para llegar al Corazón de la Montaña." % [n, "factura" if n == 1 else "facturas"], "Goal: pay %d more %s to reach the Heart of the Mountain." % [n, "bill" if n == 1 else "bills"])
		var hh = S.get("heartHp", D.HEART_HP)
		if hh == null: hh = D.HEART_HP
		return D.L("Meta: rompe el Corazón de la Montaña. Le queda %d%% de vida." % pc.call(hh, D.HEART_HP), "Goal: break the Heart of the Mountain. It has %d%% health left." % pc.call(hh, D.HEART_HP))
	var i: int = S.get("bossN", 0)
	if i >= D.BOSSES.size():
		return D.L("Venciste a todos los jefes. Baja lo más que puedas: vas en la zona %d." % (zone_idx() + 1), "You beat every boss. Dig as deep as you can: you're in zone %d." % (zone_idx() + 1))
	var B = D.BOSSES[i]
	var left: int = int(B.d) - raw_depth()
	if left > 0:
		return D.L("Meta: paga %d %s más para llegar a %s." % [left, "factura" if left == 1 else "facturas", B.n], "Goal: pay %d more %s to reach %s." % [left, "bill" if left == 1 else "bills", B.n])
	var bh = S.get("bossHp", B.hp)
	if bh == null: bh = B.hp
	return D.L("Meta: vence a %s para seguir bajando. Le queda %d%% de vida." % [B.n, pc.call(bh, B.hp)], "Goal: defeat %s to keep going down. It has %d%% health left." % [B.n, pc.call(bh, B.hp)])

# ---------------- vitrina, logros, mineros ----------------
var _tro_t = 0.0

func trophy(k: String, v := 0.0) -> void:
	if not META.has("tro"):
		META.tro = {}
	var t: Dictionary = META.tro
	if not t.has(k):
		t[k] = {"n": 0, "best": 0}
	var e: Dictionary = t[k]
	var first: bool = not e.n
	e.n += 1
	if v > e.best:
		e.best = v
	if first:
		save_meta()
		var o = D.by_id("ORES", k)
		var sp = null
		for x in D.TRO_SPECIAL:
			if x[0] == k: sp = x
		var bb = null
		for b in D.BOSSES:
			if "jefe_" + b.id == k: bb = b
		var nm: String = o.n if o else (sp[1] if sp else (bb.n if bb else k))
		var ik: String = "bt_" + k if o else (D.ORES[bb.ore].id if bb and not Art.has(k) else k)
		Snd.later(2.6 if bb else 0.9, func(): toast(D.L("¡Nuevo trofeo en la vitrina: %s!" % nm, "New trophy in the showcase: %s!" % nm), ik))
	else:
		_tro_t = 1.5

func _process(dt: float) -> void:
	if _tro_t > 0:
		_tro_t -= dt
		if _tro_t <= 0:
			save_meta()

func ach(id: String) -> void:
	if META.ach.get(id, false):
		return
	META.ach[id] = true
	save_meta()
	var a = D.by_id("ACHIEVEMENTS", id)
	var rw: float = D.nice_round(S.bill.amount * 0.03) if S else 0.0
	if S:
		S.money += rw
	toast(D.L("Logro: ", "Achievement: ") + a.n + ((" · +" + D.fmt(rw)) if rw else ""), "lg_" + id)
	if mode == "mine" and Art.has("lg_" + id):
		_ach_relic("lg_" + id)
	check_chars()

func _ach_relic(k: String) -> void:
	pass  # lo implementa la mina

func check_chars() -> void:
	for c in D.CHARS:
		if c.has("req") and D.char_ok(c.id) and not META.chars.get(c.id, false):
			META.chars[c.id] = true
			save_meta()
			var nm: String = c.n
			Snd.later(1.6, func(): toast(D.L("¡Nuevo minero desbloqueado: %s!" % nm, "New miner unlocked: %s!" % nm)))

func toast(t: String, k := "") -> void:
	if ui:
		ui.toast(t, k)
	Snd.sfx("pay")

func buzz(o) -> void:
	if CFG.get("vib", true) and OS.has_feature("mobile"):
		if o is Array:
			Input.vibrate_handheld(int(o[0]))
		else:
			Input.vibrate_handheld(int(o))
