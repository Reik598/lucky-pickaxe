extends Node
## Solo para pruebas: recorre el juego solo y toma capturas (LP_TEST=carpeta).

var ui
var out = ""

func _ready() -> void:
	out = OS.get_environment("LP_TEST")
	for k in ["lp2_save", "lp2_meta", "lp2_best"]:
		if FileAccess.file_exists("user://%s.json" % k): DirAccess.remove_absolute("user://%s.json" % k)
	G.S = null
	G.best = 0
	G.META = {}
	G._ready()
	run()

func shot(n: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out.path_join(n + ".png"))
	print("SHOT ", n)

func wait(t: float) -> void:
	await get_tree().create_timer(t).timeout

func swing_some(n: int) -> void:
	for i in n:
		if not G.T or G.T.ending: return
		var tgt = null
		for o in G.T.ores:
			if o.pop >= 1 and not o.get("dead", false):
				tgt = o
				break
		if tgt:
			G.swing_at(tgt.x, tgt.y)
		await wait(0.12)

func run() -> void:
	var mode = OS.get_environment("LP_MODE")
	await wait(1.0)
	await shot("01_title")
	ui.new_run("tomas")
	G.S.tools = {"dinamita": 1, "iman": 1}
	ui.render_tools()
	await wait(2.2)
	print("DBG size ", ui.mv.size, " V ", G.V, " vis ", ui.mv.layers[0].visible, " ores ", G.T.ores.size(), " mode ", G.mode, " demo ", ui.mv.demo_ores.size())
	if G.T.ores.size(): print("DBG ore ", G.T.ores[0])
	await shot("02_mine_start")
	await swing_some(25)
	await shot("03_mine_play")
	G.S.money += 120
	await wait(0.5)
	await shot("04_mine_money")
	G.T.energy = 0
	G.out_of_energy()
	await wait(0.4)
	await shot("05_overtime")
	G.ot_exit()
	await wait(2.5)
	await shot("06_summary")
	ui.show_cards()
	await wait(2.0)
	await shot("07_cards")
	ui._pick_card(0, ui.modal_box.get_child(ui.modal_box.get_child_count() - 1).get_child(0))
	await wait(1.0)
	await shot("08_hub_bill")
	G.S.money = 5e6
	G.S.day = 6
	G.S.billsPaid = 3
	G.best = 3
	for t in ["encargos", "mapa", "habilidades", "tienda", "minerales", "vitrina", "vagonetas", "diario"]:
		ui.tab = t
		ui.render_hub()
		await wait(0.5)
		await shot("09_hub_" + t)
	ui.tab = "tienda"
	ui.shop_sec = "picos"
	G.S.money = 1000
	ui.render_hub()
	await wait(0.4)
	await shot("09b_shop_picos")
	ui._shop_pop("p6")
	await wait(0.5)
	await shot("09b2_shop_obsidiana")
	ui.hide_modal()
	ui._shop_pop("p2")
	await wait(0.5)
	await shot("09c_shop_pop")
	ui.hide_modal()
	G.S.money = 5e6
	ui.shop_sec = "amuletos"
	ui.render_hub()
	ui._shop_pop(D.TRINKETS[1].id)
	await wait(0.5)
	await shot("09c2_shop_pop_amuleto")
	ui.hide_modal()
	ui.shop_sec = ""
	ui.render_hub()
	ui._show_more(G.hub_tabs().filter(func(t): return not ui.BAR_TABS.has(t[0])))
	await wait(0.5)
	await shot("09d_mas")
	ui.hide_modal()
	ui.show_modal([ui.h2("Fin del día 3"), ui.jnote("[b]Nota del abuelo:[/b] " + D.NOTES[0]), ui.ok_btn("Continuar", ui.hide_modal)], 460)
	await wait(0.5)
	await shot("09e_nota")
	ui.hide_modal()
	ui.sel_skill = "f1"
	ui.tab = "habilidades"
	ui.render_hub()
	await wait(0.3)
	await shot("10_skill_sel")
	ui.tab = "facturas"
	ui.render_hub()
	await wait(0.3)
	ui.do_pay()
	await wait(1.0)
	await shot("11_paid")
	G.S.won = true
	ui.tab = "pueblo"
	ui.hide_modal()
	ui.render_hub()
	await wait(0.6)
	await shot("12_town")
	ui.show_paths()
	await wait(0.6)
	await shot("13_paths")
	ui.show_cofre(false)
	await wait(0.5)
	await shot("14_cofre")
	ui.show_cfg()
	await wait(0.5)
	await shot("15_cfg")
	G.META.leg = {"jade": {"n": 1, "best": 123456, "date": "1/12/2026", "day": 30, "zone": "La Luna"}}
	ui.show_legend("jade", 123456, true, false)
	await wait(0.6)
	await shot("16_legend")
	ui.hide_modal()
	G.S.billsPaid = 10
	G.S.picks.append(8)
	G.S.pick = 8
	G.S.won = false
	G.start_turn()
	await wait(2.5)
	await shot("19_heart")
	await swing_some(12)
	await shot("19b_heart_hit")
	var o = G.T.ores[G.T.ores.size() - 1]
	o.legend = 1
	G.legend_break(o, 50000)
	await wait(2.0)
	await shot("20_legcine")
	await wait(4.0)
	await shot("21_legmodal")
	ui.leg_close()
	G.S.won = true
	G.S.wonAt = 10
	G.S.bossN = 0
	G.S.billsPaid = 14
	G.T.ending = 0.01
	await wait(0.5)
	ui.hide_modal()
	G.start_turn()
	await wait(2.5)
	await shot("22_boss")
	await swing_some(10)
	await shot("22b_boss_hit")
	# las tres builds en la mina (con el jefe Reina al llegar a su zona)
	for b in [["rayo", {"ra_arco": 3, "ra_cond": 1, "ra_carga": 1, "ra_torm": 1, "ra_trueno": 1}], ["explosivo", {"ex_mecha": 4, "ex_polvora": 3, "ex_barril": 3, "ex_cadena": 2, "ex_onda": 1}], ["oro", {"or_pesadas": 3, "or_rebote": 2, "or_lluvia": 2, "or_iman": 1, "or_meteoro": 3, "or_fundido": 1}]]:
		G.T.ending = 0.01
		await wait(0.3)
		ui.hide_modal()
		G.S.build = b[0]
		G.S.cards = b[1]
		G.S.bAnn = []
		G.S.won = false
		G.S.billsPaid = 6
		G.start_turn()
		await wait(2.0)
		var br0 = G.T.broken
		for k in 3:
			await swing_some(8)
		print("DBG build ", b[0], " broken ", G.T.broken - br0, " swings ", G.T.swings, " offer-test")
		await shot("23_build_" + b[0])
		G.T.ending = 0.01
		await wait(0.3)
		ui.hide_modal()
		G.offer = null
		G.roll_cards()
		print("DBG offer ", b[0], " ", G.offer.map(func(c): return c.id))
		ui.show_cards()
		await wait(2.0)
		await shot("24_cards_" + b[0])
		ui.hide_modal()
	ui.game_over()
	await wait(0.6)
	await shot("17_gameover")
	ui.title_screen()
	await wait(0.3)
	ui.play_intro(func(): pass)
	for k in 5:
		await wait(3.0)
		await shot("18_intro_%d" % k)
		if ui.intro_v and is_instance_valid(ui.intro_v):
			ui.intro_v.chars = 999
			ui.intro_v.next()
	await wait(1.0)
	get_tree().quit()
