extends "res://scripts/builds.gd"
## Flujo en la superficie: fin del día, cartas, caminos, compras, facturas y apuestas.
## Aquí solo va la lógica; lo que se ve en pantalla lo arma main.gd (G.ui).

var summary = {}
var offer = null
var path_opts = null
var gamble = null
var last_char = "tomas"

# ---------------- fin del día ----------------
func end_turn() -> void:
	mode = "hub"
	pressing = false
	if T.get("tut"):
		META.tut = true
		save_meta()
	S.day += 1
	S.bill.daysLeft -= 1
	S.totalLoot += T.loot
	var interest = floor(max(0.0, S.money - T.loot) * T.st.interest)
	S.money += interest
	summary = {"acc": round(float(T.hits) / T.swings * 100) if T.swings else 0, "swings": T.swings, "broken": T.broken, "loot": T.loot, "jackpots": T.jackpots, "interest": interest, "streak": T.bestStreak, "golden": T.golden, "rainbows": T.get("rainbows", 0), "quakes": T.quakes, "note": T.newNote, "found": T.found, "chReward": 0.0, "caved": T.get("caved", 0), "ot": T.get("otSwings", 0), "ch": null}
	if T.broken >= 50: ach("rocas")
	q_ev("dia", T.loot)
	if T.swings >= 30: q_ev("precision", summary.acc)
	if T.broken >= 15 and not T.get("gasHit", false): q_ev("limpio")
	if T.get("otSwings", 0) and not T.get("caved", 0): q_ev("sobretiempo", T.otSwings)
	if S.get("ch"):
		var cid: String = S.ch.id
		var ok: bool = D.challenge_check(cid, summary, S.ch.n)
		var rw: float = D.nice_round(S.bill.amount * 0.04) if ok else 0.0
		S.money += rw
		summary.ch = {"t": D.challenge_t(cid, S.ch.n), "ok": ok}
		summary.chReward = rw
		if ok:
			META.retos = int(META.get("retos", 0)) + 1
			save_meta()
			if META.retos >= 5: ach("reto")
	roll_day()
	if ui: ui.after_turn()

# ---------------- pestañas ----------------
func tab_open(k: String) -> bool:
	if k == "vagonetas":
		return false  # Ricardo la quitó (2026-12-04); el código del juego de apuestas sigue en hub.gd por si vuelve
	if best >= 2:
		return true
	match k:
		"encargos", "habilidades", "diario": return S.day >= 2
		"minerales", "mapa", "vitrina": return S.billsPaid >= 1
	return true

func hub_tabs() -> Array:
	var tabs: Array = D.TABS.duplicate()
	if S.get("won", false):
		tabs.insert(1, ["pueblo", D.L("Pueblo", "Town")])
	return tabs.filter(func(t): return tab_open(t[0]))

func tab_dot(k: String) -> bool:
	if k == "facturas": return S.money >= S.bill.amount
	if k == "encargos": return S.get("quests", []).any(func(q): return q.done)
	if k == "pueblo": return D.TOWN.any(func(b): return town_lv(b.id) < D.TOWN_MAX and S.money >= town_cost(b))
	return false

# ---------------- cartas ----------------
func roll_rarity() -> Dictionary:
	var t = randf() * 100
	for x in D.RARITY:
		t -= x.w
		if t <= 0:
			return x
	return D.RARITY[0]

func card_max(c: Dictionary) -> float:
	return c.max if c.get("max") else INF

func roll_cards() -> void:
	offer = []
	# la primera carta de la partida: escoges tu build
	if not S.get("build"):
		for id in starter_cards():
			var o = D.by_id("CARDS", id).duplicate()
			o.r = D.RARITY[0]
			o.lv = 1
			o.starter = true
			offer.append(o)
		return
	# después: 1 carta de tu build y 2 básicas (daño, energía, área, botín, crítico, rocas)
	var bp = build_pool()
	var bc = null
	var fresh: Array = S.get("bNew", []).filter(func(id): return bp.any(func(c): return c.id == id))
	if fresh.size():
		bc = D.by_id("CARDS", fresh[0])
		S.bNew.erase(fresh[0])
	elif bp.size():
		var w = bp.map(func(c): return 3.0 if not S.cards.get(c.id, 0) else 1.0)
		var tot = 0.0
		for v in w: tot += v
		var t = randf() * tot
		var j = 0
		t -= w[0]
		while t > 0 and j < bp.size() - 1:
			j += 1
			t -= w[j]
		bc = bp[j]
	var basics: Array = D.BASIC_POOL.duplicate()
	basics.shuffle()
	var picks = []
	if bc: picks.append(bc)
	for id in basics:
		if picks.size() >= 3: break
		picks.append(D.by_id("CARDS", id))
	picks.shuffle()
	for c in picks:
		var rr = roll_rarity()
		var is_b = c.get("build") != null
		if rr.l == 5 and not is_b:
			rr = D.RARITY[2]
		var o = c.duplicate()
		o.r = rr
		o.lv = int(min(3, rr.l)) if is_b else int(rr.l)
		offer.append(o)

## devuelve {"path": null, "syn": null, "build": build escogida o null}
func pick_card(i: int) -> Dictionary:
	var c = offer[i]
	META.tutCards = true
	save_meta()
	Snd.sfx("buy")
	var nb = null
	if c.get("starter"):
		S.build = c.build
		S.bAnn = []
		S.bNew = []
		build_check_new()
		nb = D.build_by_id(c.build)
	S.cards[c.id] = S.cards.get(c.id, 0) + c.lv
	offer = null
	S.cardPicks = S.get("cardPicks", 0) + 1
	save()
	return {"path": null, "syn": null, "build": nb}

# ---------------- caminos ----------------
## prepara las opciones; devuelve "none", "auto" (solo había uno y ya se tomó) o "choose"
func roll_paths() -> String:
	var sealed: Array = S.get("sealed", [])
	var free = D.PATHS.filter(func(p): return path_open(p.id) and not has_path(p.id) and not sealed.has(p.id))
	free.shuffle()
	path_opts = free.slice(0, 2)
	if path_opts.size() < 2:
		if path_opts.is_empty():
			path_opts = null
			return "none"
		S.paths = S.get("paths", []) + [path_opts[0].id]
		save()
		return "auto"
	return "choose"

func pick_path(id: String) -> Array:
	var other = path_opts.filter(func(p): return p.id != id)[0]
	S.paths = S.get("paths", []) + [id]
	S.sealed = S.get("sealed", []) + [other.id]
	path_opts = null
	save()
	Snd.sfx("jackpot")
	Snd.tone(110, 0.5, "sawtooth", 0.04, 0.3)
	return active_syn().filter(func(x): return not META.syn.get(x, false))

func syn_seen(id: String) -> void:
	META.syn[id] = true
	save_meta()

# ---------------- facturas ----------------
## paga; devuelve lo que hace falta mostrar
func pay_bill() -> Dictionary:
	var b: Dictionary = S.bill
	if S.money < b.amount:
		return {}
	var cr = cred_of(b)
	S.money -= b.amount
	S.billsPaid += 1
	S.best = max(S.get("best", 0), S.billsPaid)
	q_ev("facturas")
	if S.billsPaid == 1: ach("f1")
	if S.billsPaid == 5: ach("f5")
	if S.billsPaid == 10: ach("f10")
	var gift = false
	if b.get("boss"):
		ach("severo")
		for t in D.TOOLS:
			S.tools[t.id] = min(D.TOOL_MAX, S.tools.get(t.id, 0) + 1)
		gift = true
	if S.billsPaid > best:
		best = S.billsPaid
		save_best()
	check_chars()
	S.bill = make_bill(S.billsPaid)
	Snd.sfx("pay")
	save()
	var dd = depth()
	var idx = 8 + dd if dd else S.billsPaid
	var unlocked = idx if ((idx < D.ORES.size()) if dd else (idx < 9)) else -1
	return {"cr": cr, "gift": gift, "ore": unlocked, "deep": dd > 0}

func game_over_meta() -> Dictionary:
	clear_save()
	mode = "title"
	last_char = S.get("char", "tomas")
	check_chars()
	var short = max(0.0, S.bill.amount - S.money)
	var pep = max(10, round(S.totalLoot * D.SAVE_PCT))
	META.ah = META.get("ah", 0) + pep
	save_meta()
	return {"short": short, "pep": pep}

# ---------------- compras ----------------
func buy_town(id: String) -> bool:
	var b = D.by_id("TOWN", id)
	if not b: return false
	var c = town_cost(b)
	if town_lv(id) >= D.TOWN_MAX or S.money < c: return false
	S.money -= c
	if not S.has("town"): S.town = {}
	S.town[id] = town_lv(id) + 1
	save()
	Snd.sfx("pay")
	Snd.later(0.18, func(): Snd.sfx("jackpot"))
	return true

func buy_skill(id: String) -> void:
	var k = D.by_id("SKILLS", id)
	if S.money >= k.cost and not S.skills.has(id):
		S.money -= k.cost
		S.skills.append(id)
		Snd.sfx("buy")
		save()

func buy_mast(b: int) -> void:
	var c = m_cost(b)
	if S.money >= c:
		S.money -= c
		m_set(b, m_lv(b) + 1)
		Snd.sfx("buy")
		Snd.later(0.15, func(): Snd.sfx("jackpot"))
		save()

## los picos de la mina profunda se abren al llegar a cierta zona
func pick_open(_i: int) -> bool:
	return true  # el precio es lo que los aparta

func buy_pick(i: int) -> void:
	if S.money >= D.PICKS[i].price and not S.picks.has(i) and pick_open(i):
		S.money -= D.PICKS[i].price
		S.picks.append(i)
		S.pick = i
		Snd.sfx("buy")
		save()

func equip(i: int) -> void:
	S.pick = i
	Snd.sfx("buy")
	save()

func buy_trinket(id: String) -> void:
	var t = D.by_id("TRINKETS", id)
	if S.money >= t.price and not S.trinkets.has(id):
		S.money -= t.price
		S.trinkets.append(id)
		Snd.sfx("buy")
		save()

func up_trinket(id: String) -> void:
	var t = D.by_id("TRINKETS", id)
	var c = tr_cost(t)
	if S.money >= c and (not t.get("max") or tr_lv(id) < t.max):
		S.money -= c
		if not S.has("tlv"): S.tlv = {}
		S.tlv[id] = tr_lv(id) + 1
		Snd.sfx("buy")
		Snd.later(0.15, func(): Snd.sfx("jackpot"))
		save()

func buy_tool(id: String) -> void:
	var t = D.by_id("TOOLS", id)
	var pr = tool_price(t)
	if S.money >= pr and S.tools.get(id, 0) < D.TOOL_MAX:
		S.money -= pr
		S.tools[id] = S.tools.get(id, 0) + 1
		Snd.sfx("buy")
		save()

func swap_quest(i: int) -> void:
	if S.get("qSwap") != S.day and i < S.quests.size():
		S.qSwap = S.day
		var old = S.quests[i].id
		var nq = null
		for t in 8:
			if nq and nq.id != old: break
			nq = new_quest()
		S.quests[i] = nq
		save()

# tienda de la abuela (entre partidas)
func unlock_item(id: String) -> bool:
	var x = D.by_id("UNLOCKS", id)
	if x and not is_open(id) and META.get("ah", 0) >= x.price:
		META.ah -= x.price
		if not META.has("open"): META.open = {}
		META.open[id] = true
		save_meta()
		Snd.sfx("buy")
		Snd.later(0.15, func(): Snd.sfx("jackpot"))
		return true
	return false

func buy_up(id: String) -> bool:
	var u = D.by_id("UPGRADES", id)
	var c = up_cost(u)
	if META.get("ah", 0) >= c and up_lv(id) < u.max:
		META.ah -= c
		if not META.has("up"): META.up = {}
		META.up[id] = up_lv(id) + 1
		save_meta()
		Snd.sfx("buy")
		return true
	return false

# ---------------- vagonetas ----------------
func gamble_start(pct: int) -> bool:
	var bet = floor(S.money * pct / 100.0)
	if bet < 10: return false
	S.money -= bet
	S.gambleDay = S.day
	gamble = {"pct": pct, "bet": bet, "phase": "idle", "slots": [0, 1, 2], "gemCart": 1}
	save()
	return true

func gamble_pick(ci: int) -> void:
	gamble.win = ci == gamble.gemCart
	gamble.phase = "reveal"
	if gamble.win:
		S.money += gamble.bet * 2
		Snd.sfx("jackpot")
	else:
		Snd.tone(160, 0.5, "sine", 0.07, 0.5)
	save()

func gamble_busy() -> bool:
	return gamble != null and gamble.phase != "idle" and gamble.phase != "reveal"

# ---------------- partida nueva ----------------
func wipe_all() -> void:
	for k in ["lp2_save", "lp2_meta", "lp2_best"]:
		var p = "user://%s.json" % k
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)
	S = null
	T = null
	best = 0
	META = {}
	_ready()
