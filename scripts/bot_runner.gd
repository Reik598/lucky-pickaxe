extends Node
## Solo para balance: un bot juega partidas completas sin pantalla.
## LP_BOT="build:n:vet" (build = explosivo|rayo|oro|basico, n = partidas, vet = 0/1). Escribe JSON en LP_BOT_OUT.

const DT = 0.05
const SW = 0.24
const MAX_DAYS = 260

var cfg = {}
var avg = []
var qn = 0
var dl = []
var rk_n = 0
var fails = 0
var rk_s = 0

func _ready() -> void:
	var p = OS.get_environment("LP_BOT").split(":")
	cfg = {"build": p[0], "n": int(p[1]), "vet": p.size() > 2 and p[2] == "1", "seed": int(p[3]) if p.size() > 3 else 1}
	seed(cfg.seed * 7919 + hash(cfg.build))
	G.ui = null
	G.muted = true
	G.sim_q = []
	G.set_view(390, 844)
	if OS.get_environment("LP_NOPB") != "": G.path_bonus = false
	if OS.get_environment("LP_SAFE") != "": G.safe_gas = true
	if OS.get_environment("LP_BB") != "": G.build_dmg = float(OS.get_environment("LP_BB"))
	if OS.get_environment("LP_FULL") != "":
		G.full_floor = true
		G.set_view(390, 844)
	if OS.get_environment("LP_ROCK_K") != "": G.rock_k = float(OS.get_environment("LP_ROCK_K"))
	if OS.get_environment("LP_BOT_DUMP") != "":
		reset_meta()
		G.new_game("tomas")
		var st = G.stats()
		var a = [st]
		G.S.cards = {"dmg": 2, "radius": 2, "energy": 2, "value": 2, "crit": 2, "rocks": 2}
		a.append(G.stats())
		G.S.build = "rayo"
		G.S.cards = {"ra_arco": 3, "ra_cond": 3, "ra_carga": 4}
		print("PB rayo ", JSON.stringify(G.stats()), " fam ", G.fam_count(D.by_id("PATHS", "demoledor")), " has ", G.has_path("demoledor"))
		for k in a[0].keys(): print("ST ", k, " ", a[0][k], " ", a[1][k])
		G.start_turn()
		var o = []
		for x in G.T.ores: o.append([D.ORES[x.type].id, x.hp, round(x.r), x.gas])
		print("DUMP ", JSON.stringify({"s": {"dmg": st.dmg, "e": st.energyMax, "rocks": st.rocks, "gas": st.gasChance, "val": st.valueMult, "rad": st.get("radius")}, "V": {"u": G.V.u, "w": G.V.w, "h": G.V.h, "fw": G.V.fw, "fh": G.V.fh}, "ores": o, "bills": [0,1,2,3,4,5].map(func(i): return G.make_bill(i).amount)}))
		get_tree().quit()
		return
	var logs = []
	var t0 = Time.get_ticks_msec()
	for i in cfg.n:
		logs.append(play())
		print("BOT run ", i, " ", JSON.stringify(logs[-1].sum))
	var f = FileAccess.open(OS.get_environment("LP_BOT_OUT"), FileAccess.WRITE)
	f.store_string(JSON.stringify({"cfg": cfg, "runs": logs, "ms": Time.get_ticks_msec() - t0}))
	f.close()
	get_tree().quit()

func reset_meta() -> void:
	G.META = {"notes": 0, "col": {}, "ach": {}, "retos": 0, "chars": {}, "syn": {}, "pep": 0, "up": {}, "ah": 0, "open": {}, "tro": {}, "leg": {}, "tut": true, "tutCards": true, "intro": true, "tutHub": true, "tips": {}}
	if cfg.vet:
		G.META.up = {}
		for u in D.UPGRADES:
			G.META.up[u.id] = int(u.get("max", 5))
	G.best = 5 if cfg.vet else 0

func play() -> Dictionary:
	reset_meta()
	G.new_game("tomas")
	G.mode = "hub"
	if OS.get_environment("LP_SKILLS") != "":
		for k in OS.get_environment("LP_SKILLS").split(","): G.S.skills.append(k)
	avg = []
	qn = 0
	dl = []
	var lg = {"bills": [], "heartDay": null, "bosses": {}, "fight": {}, "lost": false, "death": null, "cards": {}, "errors": 0}
	var boost = float(OS.get_environment("LP_BOOST")) if OS.get_environment("LP_BOOST") != "" else 0.0
	for d in MAX_DAYS:
		if boost > 0: G.S.money += G.S.bill.amount * boost / 3.0
		shop()
		if G.S.bill.daysLeft <= 0 and G.S.money < G.S.bill.amount:
			lg.lost = true
			lg.death = {"bill": G.S.billsPaid, "zone": G.zone_idx() + 1, "boss": G.boss_now()}
			break
		var b0 = G.S.get("bossN", 0)
		var w0 = G.S.get("won", false)
		var fight = G.boss_now()
		var l0 = G.S.totalLoot
		mine_day()
		avg.append(G.S.totalLoot - l0)
		if fight:
			var k = ("b%d" % b0) if w0 else "heart"
			lg.fight[k] = lg.fight.get(k, 0) + 1
		if not w0 and G.S.get("won", false): lg.heartDay = G.S.day
		if G.S.get("bossN", 0) > b0: lg.bosses[D.BOSSES[b0].id] = G.S.day
		cards()
		if G.S.get("bossN", 0) >= D.BOSSES.size(): break
	for c in G.S.cards: lg.cards[c] = G.S.cards[c]
	lg.dl = dl
	lg.sum = {"days": G.S.day, "bills": G.S.billsPaid, "zone": G.zone_idx() + 1, "won": G.S.get("won", false), "bossN": G.S.get("bossN", 0), "lost": lg.lost, "loot": G.S.totalLoot, "q": qn, "rocksOnScreen": snapped(float(rk_s) / max(1, rk_n), 0.1), "heart": lg.heartDay}
	return lg

func avg_loot() -> float:
	var a = avg.slice(-4)
	if a.is_empty(): return 0.0
	var s = 0.0
	for x in a: s += x
	return s / a.size()

func val(o: Dictionary) -> float:
	var T = G.T
	if o.get("plant"): return 1e18 if T.energy < 10 else 0.0
	if o.get("boss") or o.get("heart"): return 1e15
	var ore = D.ORES[o.type]
	var v = (ore.loot[0][0] + ore.loot[0][1]) / 2.0 * (5.0 if o.get("golden") else 1.0) * o.get("loot", 1.0)
	if o.get("heat", 0) > 0.6: v *= 3
	if o.get("vd") and G.void_bright(o): v *= 2
	if o.has("glyph") and T.get("gl") and T.gl.g == o.glyph: v *= 4
	return v / max(1.0, o.hp)

func target():
	var T = G.T
	var os = T.ores.filter(func(o): return o.pop > 0.7 and o.hp > 0 and not o.get("dead", false) and not (o.get("gas") and not T.canary and not G.build_gasproof(o)) and not o.get("cursed"))
	if os.is_empty(): return null
	var best = null
	var bv = -1.0
	var boss = null
	for o in os:
		if o.get("boss") or o.get("heart"): boss = o
		var v = val(o)
		if v > bv:
			bv = v
			best = o
	if boss and best == boss:
		if boss.get("shield", 0) > 0 or (boss.get("hot", 0) > 0 and T.energy < 8):
			var alt = null
			var av = -1.0
			for o in os:
				if o != boss and val(o) > av:
					av = val(o)
					alt = o
			if alt: return Vector2(alt.x, alt.y)
		if boss.get("boss") and G.boss_mech(boss).has("punto"):
			return G.weak_pos(boss)
	return Vector2(best.x, best.y)

func mine_day() -> void:
	G.start_turn()
	var T = G.T
	var guard = 0
	var sw = 0.0
	var has_boss = T.ores.any(func(o): return o.get("boss") or o.get("heart"))
	if has_boss and G.S.tools.get("dinamita", 0) > 0: G.use_tool("dinamita")
	if G.S.tools.get("canario", 0) > 0 and G.S.day % 3 == 0: G.use_tool("canario")
	while not T.done and guard < 40000:
		guard += 1
		sw -= DT
		if sw <= 0 and not T.ending:
			sw = SW
			if T.paused:
				if G.FX.get("legCine"):
					G.FX.legCine = null
					T.paused = false
				else:
					G.ot_exit()
			elif T.miner:
				G.swing_at(T.miner.x, T.miner.y - 10 * G.V.u)
			else:
				rk_n += 1
				rk_s += T.ores.filter(func(o): return o.pop >= 1).size()
				var p = target()
				if p != null: G.swing_at(p.x, p.y)
		G.update_mine(DT)
		if G.T != T: break
	G.mode = "hub"
	dl.append([T.swings, T.broken, round(T.loot), T.get("gasHit", false), T.regen, G.S.cards.keys(), T.st.dmg, T.st.energyMax, G.S.skills.size(), G.S.pick, G.S.trinkets.size(), fails])
	if OS.get_environment("LP_BOT_V") != "": print("DAY ", G.S.day, " emax ", T.st.energyMax, " gas ", T.get("gasHit", false), " regen ", T.regen, " ot ", T.get("otAsked", false), " ev ", (T.event.id if T.event else ""), " sw ", T.swings, " hits ", T.hits, " br ", T.broken, " loot ", T.loot, " guard ", guard, " money ", G.S.money, " bill ", G.S.bill.amount, " left ", G.S.bill.daysLeft)

func shop() -> void:
	var S = G.S
	for i in range(S.get("quests", []).size() - 1, -1, -1):
		if S.quests[i].get("done"):
			G.claim_quest(i)
			qn += 1
	var rich = OS.get_environment("LP_BOOST") != ""
	if S.money >= S.bill.amount and (not rich or S.bill.daysLeft <= 1):
		G.pay_bill()
	var reserve = max(0.0, (S.bill.amount - avg_loot() * max(0, S.bill.daysLeft - 1)) * 1.15)
	if rich: reserve = S.bill.amount if S.bill.daysLeft <= 2 else 0.0
	for k in 40:
		var surplus = S.money - reserve
		var opts = []
		for i in range(S.pick + 1, D.PICKS.size()):
			if not S.picks.has(i):
				opts.append({"c": D.PICKS[i].price, "f": G.buy_pick.bind(i)})
				break
		for sk in D.SKILLS:
			if not S.skills.has(sk.id) and (not sk.get("req") or S.skills.has(sk.req)):
				opts.append({"c": sk.cost, "f": G.buy_skill.bind(sk.id)})
		for tr in D.TRINKETS:
			if not S.trinkets.has(tr.id):
				opts.append({"c": tr.price, "f": G.buy_trinket.bind(tr.id)})
			elif not tr.get("max") or G.tr_lv(tr.id) < tr.max:
				opts.append({"c": G.tr_cost(tr) * 1.5, "f": G.up_trinket.bind(tr.id), "real": G.tr_cost(tr)})
		for m in 4:
			opts.append({"c": G.m_cost(m), "f": G.buy_mast.bind(m)})
		if OS.get_environment("LP_BOT_V") != "" and k == 0:
			var cs = opts.map(func(o): return o.c)
			cs.sort()
			print("SHOP money ", S.money, " reserve ", reserve, " cheapest ", cs.slice(0, 4), " n ", opts.size())
		opts = opts.filter(func(o): return o.c <= surplus)
		if opts.is_empty(): break
		opts.sort_custom(func(a, b): return a.c < b.c)
		var m0 = S.money
		opts[0].f.call()
		if S.money == m0:
			fails += 1
			break

func cards() -> void:
	G.roll_cards()
	if G.offer == null or G.offer.is_empty(): return
	var pick = 0
	if not G.S.get("build"):
		var want = cfg.build if cfg.build != "basico" else "explosivo"
		for i in G.offer.size():
			if G.offer[i].get("build") == want: pick = i
	else:
		for i in G.offer.size():
			var is_b = G.offer[i].get("build") != null and G.offer[i].get("build") != ""
			if (cfg.build == "basico") != is_b:
				pick = i
				break
	G.pick_card(pick)
