extends Node
## Solo para el video promocional: arma una escena y la juega sola (LP_PROMO=escena).
## Se graba con --write-movie.

var ui
var scene = ""
var boss_bias = 0.6

func _ready() -> void:
	scene = OS.get_environment("LP_PROMO")
	for k in ["lp2_save", "lp2_meta", "lp2_best"]:
		if FileAccess.file_exists("user://%s.json" % k): DirAccess.remove_absolute("user://%s.json" % k)
	G.S = null
	G.best = 5
	G.META = {}
	G._ready()
	G.META.merge({"tut": true, "tutCards": true, "intro": true, "tutHub": true}, true)
	G.promo = true
	seed(int(OS.get_environment("LP_SEED")) if OS.get_environment("LP_SEED") != "" else 7)
	run()

func _process(_dt: float) -> void:
	if scene == "fight" and G.T and not G.T.ending:
		G.T.energy = max(G.T.energy, G.T.st.energyMax * 0.5)

func wait(t: float) -> void:
	await get_tree().create_timer(t).timeout

func best_target():
	var os = G.T.ores.filter(func(o): return o.pop >= 1 and o.hp > 0 and not o.get("dead", false) and not o.get("cursed") and not o.get("plant") and not (o.get("gas") and scene == "fight"))
	if os.is_empty(): return null
	var boss = os.filter(func(o): return o.get("boss") or o.get("heart"))
	if not boss.is_empty() and randf() < boss_bias:
		var b = boss[0]
		if b.get("boss") and G.boss_mech(b).has("punto"): return G.weak_pos(b)
		return Vector2(b.x, b.y)
	var best = null
	var bn = -1.0
	for o in os:
		var n = 0.0
		for p in os:
			if p != o and Vector2(p.x, p.y).distance_to(Vector2(o.x, o.y)) < 140 * G.V.u: n += 1
		n += randf() * 1.5
		if n > bn:
			bn = n
			best = o
	return Vector2(best.x, best.y)

func play(secs: float, every: float = 0.2) -> void:
	var t = 0.0
	while t < secs:
		if G.T and not G.T.ending:
			G.T.energy = max(G.T.energy, G.T.st.energyMax * 0.6)
			var p = best_target()
			if p != null: G.swing_at(p.x, p.y)
		await wait(every)
		t += every

func setup(build: String, cards: Dictionary, bills: int, day: int) -> void:
	ui.new_run("tomas")
	await wait(0.2)
	G.T.ending = 0.01
	await wait(0.3)
	ui.hide_modal()
	G.S.build = build
	G.S.cards = cards
	G.S.bAnn = [build]
	G.S.billsPaid = bills
	G.S.day = day
	G.S.picks = [0, 1, 2, 3, 4, 5, 6]
	G.S.pick = 6
	G.S.money = 48000
	G.start_turn()

func run() -> void:
	await wait(0.3)
	match scene:
		"ex":
			await setup("explosivo", {"ex_mecha": 5, "ex_polvora": 4, "ex_barril": 4, "ex_cadena": 4, "ex_onda": 3, "ex_bang": 3, "ex_deto": 3, "rocks": 4, "dmg": 2}, 5, 14)
			await wait(1.0)
			await play(13.0, 0.22)
		"ra":
			await setup("rayo", {"ra_arco": 5, "ra_cond": 4, "ra_carga": 4, "ra_torm": 4, "ra_trueno": 4, "ra_sobre": 3, "ra_electro": 3, "rocks": 4}, 8, 22)
			await wait(1.0)
			await play(13.0, 0.22)
		"or":
			await setup("oro", {"or_pesadas": 5, "or_rebote": 4, "or_lluvia": 4, "or_meteoro": 4, "or_fundido": 3, "or_iman": 3, "or_avalancha": 3, "rocks": 4}, 9, 26)
			await wait(1.0)
			await play(13.0, 0.22)
		"hi":
			await setup("hielo", {"hi_escarcha": 5, "hi_anicos": 4, "hi_frio": 4, "hi_ventisca": 4, "hi_dorado": 3, "hi_avalancha": 3, "hi_estatua": 3, "hi_era": 3, "rocks": 4}, 9, 24)
			await wait(1.0)
			await play(14.0, 0.22)
		"to":
			await setup("topo", {"to_topo": 5, "to_garras": 4, "to_olfato": 3, "to_familia": 4, "to_tunel": 3, "to_minero": 3, "to_ganas": 3, "to_gigante": 4, "to_ejercito": 3, "rocks": 4}, 9, 24)
			await wait(1.0)
			await play(14.0, 0.22)
		"es":
			await setup("estelar", {"es_polvo": 5, "es_gravedad": 4, "es_horizonte": 3, "es_meteoros": 3, "es_supernova": 3, "es_masa": 3, "es_gemelos": 3, "es_crunch": 3, "rocks": 4}, 9, 24)
			await wait(1.0)
			await play(14.0, 0.22)
		"boss":
			ui.new_run("tomas")
			await wait(0.2)
			G.T.ending = 0.01
			await wait(0.3)
			ui.hide_modal()
			G.S.build = "explosivo"
			G.S.cards = {"ex_mecha": 5, "ex_polvora": 4, "ex_barril": 4, "ex_cadena": 4, "ex_onda": 3, "rocks": 3}
			G.S.bAnn = ["explosivo"]
			G.S.won = true
			G.S.wonAt = 10
			G.S.bossN = int(OS.get_environment("LP_BOSS")) if OS.get_environment("LP_BOSS") != "" else 0
			G.S.billsPaid = 14 + G.S.bossN * 3
			G.S.day = 40
			G.S.picks = [0, 1, 2, 3, 4, 5, 6, 7, 8]
			G.S.pick = 8
			G.start_turn()
			await wait(1.5)
			await play(14.0, 0.2)
		"heart":
			ui.new_run("tomas")
			await wait(0.2)
			G.T.ending = 0.01
			await wait(0.3)
			ui.hide_modal()
			G.S.billsPaid = 10
			G.S.day = 18
			G.S.picks = [0, 1, 2, 3, 4, 5, 6, 7, 8]
			G.S.pick = 8
			G.S.build = "rayo"
			G.S.cards = {"ra_arco": 5, "ra_cond": 4, "ra_carga": 4, "ra_torm": 3}
			G.start_turn()
			await wait(1.5)
			await play(5.0, 0.2)
			var o = G.T.ores[G.T.ores.size() - 1]
			o.legend = 1
			G.legend_break(o, 50000)
			await wait(7.0)
		"bill":
			ui.new_run("tomas")
			await wait(0.2)
			G.T.ending = 0.01
			await wait(0.3)
			ui.hide_modal()
			G.S.money = 5200
			G.S.day = 9
			G.S.billsPaid = 3
			ui.tab = "facturas"
			ui.render_hub()
			await wait(1.5)
			ui.do_pay()
			await wait(4.0)
		"demo":
			var out = OS.get_environment("LP_SHOT")
			await wait(0.5)
			get_viewport().get_texture().get_image().save_png(out + "/d0_title.png")
			ui.new_run("tomas")
			await wait(0.2)
			G.T.ending = 0.01
			await wait(0.3)
			ui.hide_modal()
			G.S.money = 99999
			G.S.billsPaid = 4
			G.S.bill = G.make_bill(4)
			ui.tab = "facturas"
			ui.render_hub()
			await wait(0.5)
			ui.do_pay()
			await wait(1.0)
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(out + "/d1_paid.png")
			ui._cont()
			await wait(1.0)
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(out + "/d2_end.png")
			ui.title_screen()
			await wait(0.5)
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(out + "/d3_title2.png")
		"fight":
			var bi = int(OS.get_environment("LP_BOSS"))
			var builds = [["explosivo", {"ex_mecha": 5, "ex_polvora": 4, "ex_barril": 4, "ex_cadena": 4, "ex_onda": 3, "rocks": 3}], ["rayo", {"ra_arco": 5, "ra_cond": 4, "ra_carga": 4, "ra_torm": 4, "ra_trueno": 4, "rocks": 3}], ["oro", {"or_pesadas": 5, "or_rebote": 4, "or_lluvia": 4, "or_meteoro": 4, "or_avalancha": 3, "rocks": 3}]]
			var b = builds[(bi + 1) % 3]
			ui.new_run("tomas")
			await wait(0.2)
			G.T.ending = 0.01
			await wait(0.3)
			ui.hide_modal()
			G.S.build = b[0]
			G.S.cards = b[1]
			G.S.bAnn = [b[0]]
			G.S.picks = [0, 1, 2, 3, 4, 5, 6, 7, 8]
			G.S.pick = 8
			G.S.day = 30 + bi * 6
			if bi < 0:
				G.S.billsPaid = 10
			else:
				G.S.won = true
				G.S.wonAt = 10
				G.S.bossN = bi
				G.S.billsPaid = 10 + int(D.BOSSES[bi].d)
			G.start_turn()
			await wait(1.5)
			boss_bias = 0.85
			await play(8.0, 0.2)
			for o in G.T.ores:
				if o.get("boss") or o.get("heart"): o.hp = min(o.hp, max(1.0, o.max * 0.04))
			var t = 0.0
			while t < 12.0 and not (G.T.get("bossWon") or G.T.get("wonNow")):
				for o in G.T.ores:
					if o.get("boss") or o.get("heart"):
						o.hp = min(o.hp, max(1.0, G.T.st.dmg * 8))
						o.shield = 0.0
						o.hot = 0.0
					if o.get("guard"): o.hp = min(o.hp, 1.0)
					if o.get("boss") and OS.get_environment("LP_DBG") != "": print("DBG boss hp ", o.hp, " max ", o.max, " pop ", o.pop, " mech ", G.boss_mech(o), " hp0 ", o.hp <= 0)
				await play(0.4, 0.2)
				t += 0.4
			await play(4.0, 0.3)
		"picks":
			var out = OS.get_environment("LP_SHOT")
			ui.new_run("tomas")
			await wait(0.3)
			for pk in [0, 1, 2, 3, 4, 5, 8]:
				G.S.picks = [0, 1, 2, 3, 4, 5, 6, 7, 8]
				G.S.pick = pk
				G.aim.show = true
				G.aim.x = G.V.w * 0.5
				G.aim.y = G.V.h * 0.55
				G.swing_t = 1.0
				await wait(0.3)
				await RenderingServer.frame_post_draw
				get_viewport().get_texture().get_image().save_png(out + "/p%d.png" % pk)
		"frag":
			var out = OS.get_environment("LP_SHOT")
			ui.new_run("tomas")
			await wait(0.2)
			G.T.ending = 0.01
			await wait(0.3)
			ui.hide_modal()
			G.S.billsPaid = 4
			G.S.day = 9
			G.S.pick = 3
			G.S.picks = [0, 1, 2, 3]
			G.start_turn()
			await wait(2.5)
			var n = 0
			for o in G.T.ores:
				if n >= 3: break
				if o.pop < 1: continue
				o.hp = 1
				if n == 1: o.golden = true
				G.swing_at(o.x, o.y)
				for k in 3:
					await wait(0.1)
					await RenderingServer.frame_post_draw
					get_viewport().get_texture().get_image().save_png(out + "/f%d_%d.png" % [n, k])
				n += 1
				await wait(0.6)
		"stages":
			var out = OS.get_environment("LP_SHOT")
			var ds = [0, 2, 5, 7, 10, 14, 17, 20]
			var bl = [["explosivo", {"ex_mecha": 4, "ex_polvora": 3, "ex_barril": 3, "rocks": 3}], ["rayo", {"ra_arco": 4, "ra_cond": 3, "ra_carga": 3, "rocks": 3}], ["oro", {"or_pesadas": 4, "or_rebote": 3, "or_lluvia": 3, "rocks": 3}], ["hielo", {"hi_escarcha": 4, "hi_anicos": 3, "hi_frio": 3, "rocks": 3}], ["topo", {"to_topo": 4, "to_garras": 3, "to_familia": 3, "rocks": 3}], ["estelar", {"es_polvo": 5, "es_gravedad": 3, "rocks": 3}], ["rayo", {"ra_arco": 4, "ra_cond": 3, "rocks": 3}], ["explosivo", {"ex_mecha": 4, "ex_polvora": 3, "rocks": 3}]]
			ui.new_run("tomas")
			await wait(0.3)
			for i in ds.size():
				G.T.ending = 0.01
				await wait(0.3)
				ui.hide_modal()
				var d = ds[i]
				G.S.build = bl[i][0]; G.S.cards = bl[i][1]; G.S.bAnn = D.CARDS.map(func(c): return c.id); G.S.bNew = []; G.S.event = null
				G.S.picks = [0, 1, 2, 3, 4, 5, 6, 7, 8]; G.S.pick = min(8, i + 1)
				G.S.won = d > 0; G.S.wonAt = 10; G.S.bossN = 6; G.S.billsPaid = 10 + d if d > 0 else 3
				G.S.day = 5 + d * 2; G.S.money = 5000.0 * (d + 1)
				G.start_turn()
				await wait(2.0)
				await play(2.6, 0.25)
				G.FX.banner = null
				await wait(0.05)
				await RenderingServer.frame_post_draw
				get_viewport().get_texture().get_image().save_png(out + "/z%d_%s.png" % [i, G.biome()])
			G.T.ending = 0.01
			await wait(0.4)
			for b in ["explosivo", "rayo", "oro"]:
				ui.hide_modal()
				G.S.build = b
				G.S.cards = {}
				ui.show_cards()
				await wait(2.0)
				await RenderingServer.frame_post_draw
				get_viewport().get_texture().get_image().save_png(out + "/c_%s.png" % b)
		"phone":
			var out = OS.get_environment("LP_SHOT")
			ui.new_run("tomas")
			await wait(0.3)
			G.T.ending = 0.01
			await wait(0.3)
			ui.hide_modal()
			G.S.build = ""
			G.S.cards = {}
			ui.show_cards()
			await wait(3.0)
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(out + "/build.png")
			ui.hide_modal()
			G.S.build = "topo"; G.S.cards = {"to_topo": 1}; G.S.bAnn = D.CARDS.map(func(c): return c.id); G.S.bNew = []; G.S.event = null
			G.S.day = 2; G.S.billsPaid = 1; G.S.money = 62.0
			G.S.market = {"up": 4, "down": 3}
			G.start_turn()
			await wait(2.0)
			await play(1.5, 0.25)
			G.FX.banner = null
			G.text_fx(G.V.w * 0.75, G.V.h * 0.12, "+$95", "#ffd23f", 1.2, 20)
			G.text_fx(G.V.w * 0.3, G.V.h * 0.1, "+$12", "#ffd23f", 1.2, 18)
			await wait(0.1)
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(out + "/mina.png")
		"fx":
			var out = OS.get_environment("LP_SHOT")
			ui.new_run("tomas")
			await wait(0.3)
			G.T.ending = 0.01
			await wait(0.3)
			ui.hide_modal()
			G.S.build = "hielo"; G.S.cards = {"hi_escarcha": 3, "rocks": 3}; G.S.bAnn = D.CARDS.map(func(c): return c.id); G.S.bNew = []; G.S.event = null
			G.S.day = 4; G.S.billsPaid = 2
			G.start_turn()
			await wait(2.5)
			G.FX.banner = null
			for o in G.T.ores: G.freeze(o, 30)
			await wait(0.4)
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(out + "/hielo.png")
			G.T.ending = 0.01
			await wait(0.3)
			ui.hide_modal()
			G.S.build = "estelar"; G.S.cards = {"es_polvo": 3, "es_meteoros": 2, "rocks": 3}
			G.start_turn()
			await wait(2.5)
			G.FX.banner = null
			G._open_hole(G.V.fx + G.V.fw * 0.5, G.V.fy + G.V.fh * 0.5, true)
			await wait(0.45)
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(out + "/estelar.png")
		"town":
			var out = OS.get_environment("LP_SHOT")
			ui.new_run("tomas")
			await wait(0.2)
			G.T.ending = 0.01
			await wait(0.3)
			ui.hide_modal()
			G.S.won = true; G.S.money = 999.0
			for st in [0, 2, 5]:
				G.S.town = {}
				for b in D.TOWN: G.S.town[b.id] = st
				ui.open_hub("pueblo")
				await wait(1.2)
				await RenderingServer.frame_post_draw
				get_viewport().get_texture().get_image().save_png(out + "/town%d.png" % st)
		"title":
			await wait(6.0)
		"intro":
			ui.play_intro(func(): pass)
			await wait(14.0)
	get_tree().quit()
