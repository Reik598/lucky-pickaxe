extends Node
## Tablas del juego. Los textos y números vienen de data/data_<idioma>.json
## (sacados del juego original); la lógica de cada efecto está aquí abajo.

var lang = "es"

var ORES: Array = []
var SIZES: Array = []
var ZONES: Array = []
var CREDITORS: Array = []
var AC_KEYS: Array = []
var PICKS: Array = []
var PICK_SPR: Dictionary = {}
var TRINKETS: Array = []
var COL_ART: Dictionary = {}
var MASTERY: Array = []
var SKILLS: Array = []
var BRANCHES: Array = []
var CARDS: Array = []
var RARITY: Array = []
var TOOLS: Array = []
var SEVERO_RULES: Array = []
var EVENTS: Array = []
var SYNERGIES: Array = []
var PATHS: Array = []
var CHARS: Array = []
var BOSSES: Array = []
var BIOME_TIPS: Dictionary = {}
var NOTES: Array = []
var COLLECTION: Array = []
var ACHIEVEMENTS: Array = []
var CHALLENGES: Array = []
var UPGRADES: Array = []
var TOWN: Array = []
var QUESTS: Array = []
var QGIVERS: Array = []
var BIOME_NAMES: Dictionary = {}
var BIOME_COL: Dictionary = {}
var BASIC_CARDS: Array = []
var UNLOCKS: Array = []
var TRO_SPECIAL: Array = []
var LEGENDS: Array = []
var TABS: Array = []
var TAB_TIPS: Dictionary = {}
var TUT: Array = []
var MINE_TIPS: Array = []
var INTRO: Array = []
var BIOMES: Dictionary = {}
var GLYPHS: Array = []
var ARP: Array = []
var GEM_HUE: Dictionary = {}
var ICONS: Dictionary = {}

const HEART_HP := 15000
const TOOL_MAX := 3
const TOWN_MAX := 5
const SAVE_PCT := 0.03
# la demo se arma con el preset de exportación que trae la característica "demo"
# "play" = versión de Google Play: gratis hasta DEMO_BILLS y se desbloquea con una compra (store.gd)
var PLAY := OS.has_feature("play") or OS.get_environment("LP_PLAY") != ""
var DEMO := OS.has_feature("demo") or OS.get_environment("LP_DEMO") != "" or (PLAY and not FileAccess.file_exists("user://lp_full"))
const PRODUCT_ID := "juego_completo"
const BUY_URL := "https://reik598.itch.io/lucky-pickaxe-demo"
const DEMO_BILLS := 5
const LEG_P := 1.0 / 10000.0

var _idx = {}

func _ready() -> void:
	var l = "es"
	if FileAccess.file_exists("user://lp2_lang"):
		var f = FileAccess.open("user://lp2_lang", FileAccess.READ)
		l = f.get_as_text().strip_edges()
	elif OS.get_locale_language() != "es":
		l = "en"
	load_lang(l)

func load_lang(l: String) -> void:
	lang = "en" if l == "en" else "es"
	var f = FileAccess.open("res://data/data_%s.json" % lang, FileAccess.READ)
	var d: Dictionary = JSON.parse_string(f.get_as_text())
	for k in d.keys():
		if k in self:
			set(k, d[k])
	_add_build_cards()
	_idx.clear()
	for t in ["ORES", "SKILLS", "CARDS", "TRINKETS", "EVENTS", "SYNERGIES", "PATHS", "CHARS", "BOSSES", "ACHIEVEMENTS", "CHALLENGES", "UPGRADES", "TOWN", "QUESTS", "TOOLS", "SEVERO_RULES", "COLLECTION", "LEGENDS", "UNLOCKS"]:
		var m = {}
		var arr: Array = get(t)
		for i in arr.size():
			m[arr[i].id] = i
		_idx[t] = m

# ---------------- builds de cartas (Explosivo, Rayo, Oro) ----------------
## tier: 0 = la que inicia la build, 1 = desde el principio, 2 = al llegar al Corazón,
## 3..9 = al llegar a la zona de cada jefe (Reina, Guardián, Magma, Núcleo, Meteoro, Xen, Devorador)
const BASIC_POOL = ["dmg", "energy", "radius", "value", "crit", "rocks"]
var BUILDS: Array = []
## prueba: las 6 builds abiertas desde el inicio (Ricardo las quiere probar). En false se abren al vencer jefes.
const ALL_BUILDS_OPEN := false

func _add_build_cards() -> void:
	BUILDS = [
		{"id": "explosivo", "n": L("Explosivo", "Explosive"), "col": "#ff8a3a", "ic": "cd_ex_mecha", "d": L("Rompe en área con explosiones.", "Break in an area with explosions.")},
		{"id": "rayo", "n": L("Rayo", "Lightning"), "col": "#7cc8ff", "ic": "cd_ra_arco", "d": L("Tu golpe salta de roca en roca.", "Your hit jumps from rock to rock.")},
		{"id": "oro", "n": L("Oro", "Gold"), "col": "#f6c843", "ic": "cd_or_pesadas", "d": L("Tus monedas también rompen rocas.", "Your coins break rocks too.")},
		{"id": "hielo", "n": L("Hielo", "Ice"), "col": "#9fe3ff", "ic": "cd_hi_escarcha", "d": L("Congela rocas y hazlas añicos.", "Freeze rocks and shatter them."), "unl": L("Se abre al vencer al Corazón de la Montaña", "Unlocks by beating the Heart of the Mountain")},
		{"id": "topo", "n": L("Topo", "Mole"), "col": "#d6a06a", "ic": "cd_to_topo", "d": L("Un topo pica rocas contigo.", "A mole mines rocks with you."), "unl": L("Se abre al vencer a la Reina de Cristal", "Unlocks by beating the Crystal Queen")},
		{"id": "estelar", "n": L("Estelar", "Stellar"), "col": "#c08bff", "ic": "cd_es_polvo", "d": L("Abre agujeros negros. Hecha para los jefes.", "Open black holes. Made for bosses."), "unl": L("Se abre al vencer al Núcleo de Hierro", "Unlocks by beating the Iron Core")}]
	var c = [
		# Explosivo
		["ex_mecha", "explosivo", 0, "cd_dynamite", L("Mecha corta", "Short fuse"), L("8% de que tu golpe explote con el doble de área (+4% por nivel)", "8% chance your hit explodes with double area (+4% per level)")],
		["ex_polvora", "explosivo", 1, "bd_ex_polvora", L("Pólvora", "Gunpowder"), L("Las rocas que rompes a veces truenan y dañan a sus vecinas", "Rocks you break sometimes blow up and hurt their neighbors")],
		["ex_barril", "explosivo", 1, "sg_polvorin", L("Barril", "Barrel"), L("Cada 15 golpes, el siguiente es una explosión de barril (menos golpes por nivel)", "Every 15 swings, the next one is a barrel blast (fewer swings per level)")],
		["ex_cadena", "explosivo", 2, "cd_cadena", L("Reacción en cadena", "Chain reaction"), L("Lo que rompe una explosión puede explotar también", "What an explosion breaks can explode too")],
		["ex_oro", "explosivo", 2, "bd_ex_oro", L("Dinamita de oro", "Golden dynamite"), L("Lo que rompes con explosiones paga doble", "What you break with explosions pays double")],
		["ex_onda", "explosivo", 3, "bd_ex_onda", L("Onda expansiva", "Shockwave"), L("+30% de área en todas tus explosiones", "+30% area on all your explosions")],
		["ex_escudos", "explosivo", 4, "cd_dmg", L("Rompe escudos", "Shield breaker"), L("Las explosiones atraviesan escudos y guardias de los jefes", "Explosions go through boss shields and guards")],
		["ex_carga", "explosivo", 5, "tool_dinamita", L("Carga doble", "Double charge"), L("Tus explosiones pegan +40% (+10% por nivel)", "Your explosions hit +40% (+10% per level)")],
		["ex_frag", "explosivo", 6, "cd_rocks", L("Fragmentos", "Shrapnel"), L("Cada roca que explota lanza pedazos a 3 rocas más", "Each rock that blows up throws shards at 3 more rocks")],
		["ex_deto", "explosivo", 7, "bd_ex_deto", L("Detonador", "Detonator"), L("Cada 30 golpes estalla una carga enorme entre las rocas", "Every 30 swings a huge charge goes off among the rocks")],
		["ex_gas", "explosivo", 8, "tool_canario", L("A prueba de gas", "Gas-proof"), L("Las rocas de gas que revientas con explosiones no te quitan energía, y te devuelven 2", "Gas rocks you blow up don't drain your energy, and give you 2 back")],
		["ex_bang", "explosivo", 9, "bd_ex_bang", L("Big Bang", "Big Bang"), L("Cada 50 rocas rotas, explota toda la mina", "Every 50 rocks broken, the whole mine explodes")],
		# Rayo
		["ra_arco", "rayo", 0, "bd_rayo", L("Golpe de arco", "Arc strike"), L("Tu golpe salta a 1 roca cercana. Una roca más por nivel", "Your hit jumps to 1 nearby rock. One more rock per level")],
		["ra_cond", "rayo", 1, "cd_crit", L("Conductor", "Conductor"), L("El rayo pega el doble a los minerales (y menos a la piedra)", "Lightning hits ore twice as hard (and stone less)")],
		["ra_carga", "rayo", 1, "bd_ra_carga", L("Carga", "Charge"), L("Cada 5 golpes seguidos sin fallar, lanzas un rayo grande", "Every 5 hits in a row without missing, you throw a big bolt")],
		["ra_torm", "rayo", 2, "bd_rayo2", L("Tormenta", "Storm"), L("Con racha de 16, el rayo salta a 2 rocas más y pega +50%", "With a 16 streak, lightning jumps 2 more rocks and hits +50%")],
		["ra_dorado", "rayo", 2, "bd_ra_dorado", L("Rayo dorado", "Golden bolt"), L("Las rocas que rompe el rayo pagan +30% (+10% por nivel)", "Rocks the lightning breaks pay +30% (+10% per level)")],
		["ra_cristal", "rayo", 3, "bt_diamante", L("Cristal conductor", "Crystal conductor"), L("El rayo llega 40% más lejos y en el cristal pega doble", "Lightning reaches 40% farther and hits double in crystal")],
		["ra_desc", "rayo", 4, "bd_ra_desc", L("Descarga", "Discharge"), L("El rayo le pega a los jefes en su punto débil", "Lightning hits bosses on their weak spot")],
		["ra_sobre", "rayo", 5, "bd_ra_sobre", L("Sobrecarga", "Overload"), L("Si el rayo rompe una roca, salta gratis a otra", "If lightning breaks a rock, it jumps to another for free")],
		["ra_iman", "rayo", 6, "tool_iman", L("Imán de rayos", "Lightning rod"), L("El rayo busca primero las menas y las rocas grandes (+10% por nivel)", "Lightning goes for ore and big rocks first (+10% per level)")],
		["ra_trueno", "rayo", 7, "bd_rayo3", L("Trueno", "Thunder"), L("Cada 10 golpes cae un rayo del techo sobre 5 rocas", "Every 10 swings a bolt falls from the ceiling on 5 rocks")],
		["ra_electro", "rayo", 8, "bd_ra_electro", L("Electrocutar", "Electrocute"), L("Las rocas tocadas por el rayo reciben +20% de daño por 3 s", "Rocks hit by lightning take +20% damage for 3 s")],
		["ra_eterna", "rayo", 9, "bd_ra_eterna", L("Tormenta eterna", "Endless storm"), L("Cada golpe lanza rayo a todas las menas de la mina", "Every hit throws lightning at every ore in the mine")],
		# Oro
		["or_pesadas", "oro", 0, "bd_or_pesadas", L("Monedas pesadas", "Heavy coins"), L("Las monedas que salen golpean a las rocas cercanas", "Coins that fly out hit nearby rocks")],
		["or_rebote", "oro", 1, "bd_or_rebote", L("Rebote", "Bounce"), L("Las monedas rebotan más lejos y pegan más veces", "Coins bounce farther and hit more times")],
		["or_lluvia", "oro", 1, "cd_value", L("Lluvia de monedas", "Coin shower"), L("A veces una roca suelta el doble de monedas", "Sometimes a rock drops double the coins")],
		["or_iman", "oro", 2, "tool_iman", L("Imán", "Magnet"), L("Las monedas vuelan antes y golpean lo que cruzan", "Coins fly off sooner and hit what they cross")],
		["or_midas", "oro", 2, "cd_midas", L("Midas", "Midas"), L("+3% de rocas doradas, y las doradas pagan +50%", "+3% golden rocks, and golden rocks pay +50%")],
		["or_cristal", "oro", 3, "mo_plata_0", L("Monedas de cristal", "Crystal coins"), L("Las monedas pegan el doble a los minerales", "Coins hit ore twice as hard")],
		["or_soborno", "oro", 4, "cd_interest", L("Soborno", "Bribe"), L("Las monedas le pegan doble a los jefes y triple a sus guardias", "Coins deal double to bosses and triple to their guards")],
		["or_fundido", "oro", 5, "mo_cobre_0", L("Oro fundido", "Molten gold"), L("Al caer, cada moneda salpica y daña a las rocas de alrededor", "When it lands, each coin splashes and hurts rocks around it")],
		["or_avalancha", "oro", 6, "cd_jackpot", L("Avalancha", "Avalanche"), L("Cada 100 monedas en el día, cae una lluvia de oro sobre la mina", "Every 100 coins in a day, a gold shower falls on the mine")],
		["or_meteoro", "oro", 7, "bd_or_meteoro", L("Moneda meteoro", "Meteor coin"), L("A veces sale una moneda gigante que rompe lo que toca", "Sometimes a giant coin comes out and smashes what it touches")],
		["or_interes", "oro", 8, "sg_banquero", L("Interés", "Interest"), L("Lo que rompen tus monedas paga +25% (+5% por nivel)", "What your coins break pays +25% (+5% per level)")],
		["or_rey", "oro", 9, "sg_dorada", L("Rey Midas", "King Midas"), L("Lo que rompen tus monedas se vuelve oro y paga x5", "What your coins break turns to gold and pays x5")],
		# Hielo
		["hi_escarcha", "hielo", 0, "bt_diamante", L("Escarcha", "Frost"), L("Tu golpe congela la roca. Congelada recibe +30% de daño (+5% por nivel). Los jefes congelados reciben el doble y no pueden blindarse", "Your hit freezes the rock. Frozen rocks take +30% damage (+5% per level). Frozen bosses take double and can't raise shields")],
		["hi_anicos", "hielo", 1, "ch_diamante", L("Añicos", "Shatter"), L("Al romper una roca congelada salen 3 esquirlas que dañan y congelan a las de al lado", "Breaking a frozen rock throws 3 shards that hurt and freeze its neighbors")],
		["hi_frio", "hielo", 1, "bt_zafiro", L("Frío que pega", "Biting cold"), L("Cada 4 golpes seguidos, congelas todas las rocas cerca de tu golpe", "Every 4 hits in a row, you freeze every rock near your hit")],
		["hi_ventisca", "hielo", 2, "ev_niebla", L("Ventisca", "Blizzard"), L("Cada 30 golpes sopla una ventisca que congela media mina (menos golpes por nivel)", "Every 30 swings a blizzard freezes half the mine (fewer swings per level)")],
		["hi_dorado", "hielo", 2, "cd_midas", L("Hielo dorado", "Golden ice"), L("Las rocas doradas congeladas pagan el doble", "Frozen golden rocks pay double")],
		["hi_cristal", "hielo", 3, "bt_turquesa", L("Cueva de cristal", "Crystal cave"), L("+1 esquirla, y en el paisaje de cristal las esquirlas pegan doble", "+1 shard, and in the crystal biome shards hit double")],
		["hi_cero", "hielo", 4, "bt_lapislazuli", L("Cero absoluto", "Absolute zero"), L("Los jefes congelados no regeneran ni se calientan", "Frozen bosses can't regenerate or heat up")],
		["hi_avalancha", "hielo", 5, "ch2_diamante", L("Avalancha de hielo", "Ice avalanche"), L("Si rompes 3 congeladas en menos de 1 s, cae un témpano gigante", "Break 3 frozen rocks within 1 s and a giant icicle falls")],
		["hi_congelador", "hielo", 6, "bt_platino", L("Congelador", "Freezer"), L("Las rocas nuevas salen ya congeladas", "New rocks come out already frozen")],
		["hi_escudo", "hielo", 7, "tool_canario", L("Escudo de escarcha", "Frost shield"), L("Las rocas de gas congeladas se rompen sin explotar y te dan 2 de energía", "Frozen gas rocks break without exploding and give you 2 energy")],
		["hi_estatua", "hielo", 8, "bt_opalo", L("Estatua", "Statue"), L("Una roca congelada 8 s se vuelve estatua de hielo y paga el triple", "A rock frozen for 8 s turns into an ice statue and pays triple")],
		["hi_era", "hielo", 9, "bt_diamante", L("Era de hielo", "Ice age"), L("Una vez al día, a los 40 golpes, la mina se congela 5 s y cada golpe rompe la roca y otra más", "Once a day, at 40 swings, the mine freezes for 5 s and every hit breaks the rock and one more")],
		# Topo
		["to_topo", "topo", 0, "tr_pata", L("Topo ayudante", "Helper mole"), L("Un topo pica rocas contigo: cada golpe tuyo le da 2 picadas; cada picada gasta 1 de energía, como tu golpe (más rápido por nivel)", "A mole mines with you: each of your swings gives it 2 digs; each dig uses 1 energy, like your swing (faster per level)")],
		["to_garras", "topo", 1, "sg_martillo", L("Garras de acero", "Steel claws"), L("El topo pega +20% de tu daño por nivel", "The mole hits +20% of your damage per level")],
		["to_olfato", "topo", 1, "sg_geologo", L("Buen olfato", "Keen nose"), L("El topo va primero a rocas doradas, vetas y cofres", "The mole goes for golden rocks, veins and chests first")],
		["to_familia", "topo", 2, "ms_fuerza", L("Familia topo", "Mole family"), L("Sale un segundo topo (y un tercero desde nivel 4)", "A second mole comes out (and a third from level 4)")],
		["to_tunel", "topo", 2, "cd_rocks", L("Túnel", "Tunnel"), L("El topo cava a su siguiente roca y le pega a las que cruza", "The mole digs to its next rock and hits the ones it passes")],
		["to_minero", "topo", 3, "cd_value", L("Topo minero", "Miner mole"), L("Lo que rompe el topo paga +20% (+5% por nivel)", "What the mole breaks pays +20% (+5% per level)")],
		["to_valiente", "topo", 4, "lg_jefe", L("Topo valiente", "Brave mole"), L("El topo pega doble a los jefes y siempre en su punto débil", "The mole hits bosses double, always on their weak spot")],
		["to_ganas", "topo", 5, "sg_ritmo", L("Échale ganas", "Teamwork"), L("Si tú y el topo le pegan a la misma roca, los dos pegan doble", "If you and the mole hit the same rock, you both hit double")],
		["to_listo", "topo", 6, "tr_canario", L("Topo listo", "Smart mole"), L("El topo no toca gas ni malditas, y cada 10 s tapa una roca de gas", "The mole skips gas and cursed rocks, and every 10 s it plugs a gas rock")],
		["to_lampara", "topo", 7, "tr_casco", L("Casco con lámpara", "Headlamp"), L("Cuando se te acaba la energía, el topo sigue picando 5 s más (+1 s por nivel)", "When you run out of energy, the mole keeps mining 5 s more (+1 s per level)")],
		["to_gigante", "topo", 8, "sg_imparable", L("Topo gigante", "Giant mole"), L("Cada 40 rocas que rompe el topo sale el topo gigante y aplasta un grupo", "Every 40 rocks the mole breaks, the giant mole comes out and crushes a group")],
		["to_ejercito", "topo", 9, "lg_heroe", L("Ejército de topos", "Mole army"), L("Una vez al día, a los 50 golpes, salen 8 topos por 6 s", "Once a day, at 50 swings, 8 moles come out for 6 s")],
		# Estelar
		["es_polvo", "estelar", 0, "bt_estelar", L("Polvo de estrellas", "Stardust"), L("Tus golpes llenan la barra estelar; llena, abre un agujero negro que daña todo lo que toca", "Your hits fill the star bar; when full, a black hole opens and hurts everything it touches")],
		["es_gravedad", "estelar", 1, "bt_oscura", L("Gravedad", "Gravity"), L("Los agujeros son 35% más grandes y duran 1 s más", "Black holes are 35% bigger and last 1 s longer")],
		["es_horizonte", "estelar", 1, "bt_nebulita", L("Horizonte de eventos", "Event horizon"), L("Lo que rompe el agujero paga +30% (+5% por nivel)", "What the black hole breaks pays +30% (+5% per level)")],
		["es_meteoros", "estelar", 2, "bt_meteorito", L("Lluvia de meteoritos", "Meteor shower"), L("Al abrirse un agujero caen 4 meteoritos sobre las rocas más grandes", "When a black hole opens, 4 meteors fall on the biggest rocks")],
		["es_escudos", "estelar", 2, "cd_dmg", L("Rompe-escudos", "Shield breaker"), L("Con un agujero abierto, el jefe pierde su escudo y tus golpes atraviesan sus guardias", "With a black hole open, the boss loses its shield and your hits go through its guards")],
		["es_guardias", "estelar", 3, "bt_enana", L("Sin guardias", "No guards"), L("El agujero negro se traga a los guardias del jefe", "The black hole swallows the boss's guards")],
		["es_ojo", "estelar", 4, "up_ojo", L("Ojo cósmico", "Cosmic eye"), L("Con un agujero abierto, todo golpe al jefe es en su punto débil", "With a black hole open, every hit on the boss is a weak-spot hit")],
		["es_supernova", "estelar", 5, "bt_plasmita", L("Supernova", "Supernova"), L("Al cerrarse, el agujero explota y pega a toda la mina", "When it closes, the black hole explodes and hits the whole mine")],
		["es_masa", "estelar", 6, "bt_cuantico", L("Masa crítica", "Critical mass"), L("Cada agujero del día sale más grande y pega más que el anterior", "Each black hole of the day is bigger and hits harder than the last")],
		["es_anti", "estelar", 7, "bt_antimateria", L("Antimateria", "Antimatter"), L("El agujero le quita al jefe un pedazo de su vida máxima, no importa tu pico", "The black hole takes a chunk of the boss's max health, whatever your pickaxe")],
		["es_gemelos", "estelar", 8, "bt_lunar", L("Gemelos", "Twins"), L("Se abren dos agujeros negros a la vez", "Two black holes open at once")],
		["es_crunch", "estelar", 9, "bt_xenita", L("Big Crunch", "Big Crunch"), L("Una vez al día, el 4º agujero se traga todo: rompe las rocas y le quita 6% al jefe", "Once a day, the 4th black hole swallows everything: breaks every rock and takes 6% off the boss")]]
	for x in c:
		if by_id_raw(x[0]) >= 0: continue
		CARDS.append({"id": x[0], "build": x[1], "tier": x[2], "icon": x[3], "n": x[4], "d": x[5]})

func by_id_raw(id: String) -> int:
	for i in CARDS.size():
		if CARDS[i].id == id: return i
	return -1

func build_by_id(id) -> Variant:
	for b in BUILDS:
		if b.id == id: return b
	return null

func save_lang() -> void:
	var f = FileAccess.open("user://lp2_lang", FileAccess.WRITE)
	f.store_string(lang)

## busca por id en una tabla
func by_id(table: String, id) -> Variant:
	var m: Dictionary = _idx.get(table, {})
	if not m.has(id):
		return null
	return get(table)[m[id]]

func idx_of(table: String, id) -> int:
	return _idx.get(table, {}).get(id, -1)

func L(es: String, en: String) -> String:
	return en if lang == "en" else es

# ---------------- utilidades ----------------
func rand(a: float, b: float) -> float:
	return a + randf() * (b - a)

func randi_r(a: int, b: int) -> int:
	return int(floor(rand(a, b + 1)))

func nice_round(x: float) -> float:
	if x <= 0:
		return 0.0
	var p = pow(10.0, max(0.0, floor(log(x) / log(10.0)) - 1))
	return round(x / p) * p

func _group(n: float) -> String:
	var s = String.num(floor(abs(n)), 0)
	if s.contains("e"):
		s = "%.0f" % floor(abs(n))
	var out = ""
	var c = 0
	for i in range(s.length() - 1, -1, -1):
		out = s[i] + out
		c += 1
		if c % 3 == 0 and i > 0:
			out = "," + out
	return ("-" if n < 0 else "") + out

func fmt(n: float) -> String:
	return "$" + _group(n)

func fmtS(n: float) -> String:
	if n < 1e7:
		return fmt(n)
	var u = ["K", "M", "B", "T", "Qa", "Qi", "Sx", "Sp", "Oc", "No", "Dc"]
	var i = -1
	while n >= 1000 and i < u.size() - 1:
		n /= 1000.0
		i += 1
	var d = 100 if n < 10 else (10 if n < 100 else 1)
	var v = floor(n * d) / d
	var txt = ("%.2f" % v) if d == 100 else (("%.1f" % v) if d == 10 else ("%d" % int(v)))
	return "$" + txt + " " + u[i]

func eff_lv(l: float) -> float:
	return l if l <= 5 else 5 + pow(l - 5, 0.75)

func hsl(h: float, s: float, l: float, a := 1.0) -> Color:
	# h en grados, s y l en 0..100 (como en CSS)
	return _hsl01(fposmod(h, 360.0) / 360.0, s / 100.0, l / 100.0, a)

func _hsl01(h: float, s: float, l: float, a: float) -> Color:
	var q = l * (1 + s) if l < 0.5 else l + s - l * s
	var p = 2 * l - q
	return Color(_h2c(p, q, h + 1.0 / 3), _h2c(p, q, h), _h2c(p, q, h - 1.0 / 3), a)

func _h2c(p: float, q: float, t: float) -> float:
	if t < 0: t += 1
	if t > 1: t -= 1
	if t < 1.0 / 6: return p + (q - p) * 6 * t
	if t < 0.5: return q
	if t < 2.0 / 3: return p + (q - p) * (2.0 / 3 - t) * 6
	return p

## "130,200,255" -> Color
func rgb(s: String, a := 1.0) -> Color:
	var p = s.split(",")
	return Color8(int(p[0]), int(p[1]), int(p[2]), int(a * 255))

## "rgba(255,60,220," (formato de ore.glow) -> Color con alfa a
func glow_col(s: String, a: float) -> Color:
	var t = s.replace("rgba(", "").replace("rgb(", "").replace(")", "")
	var p = t.split(",", false)
	return Color8(int(p[0]), int(p[1]), int(p[2]), int(clamp(a, 0, 1) * 255))

## "rgba(70,150,255,.42)" -> Color
func css(s: String) -> Color:
	if s.begins_with("#"):
		return Color(s)
	var t = s.replace("rgba(", "").replace("rgb(", "").replace(")", "")
	var p = t.split(",", false)
	var a = 1.0 if p.size() < 4 else float(p[3])
	return Color8(int(p[0]), int(p[1]), int(p[2]), int(a * 255))

func shade(hex: String, f: float) -> Color:
	var c = Color(hex)
	return Color(clamp(c.r * f, 0, 1), clamp(c.g * f, 0, 1), clamp(c.b * f, 0, 1), c.a)

# ---------------- efectos de cada tabla ----------------
func trinket_fx(id: String, s: Dictionary, l: float) -> void:
	match id:
		"herradura": s.crit += 0.05 * l
		"canario": s.energyMax += 10 * l
		"casco": s.radiusMult *= 1.1 + 0.05 * l
		"mapa":
			s.bigChance += 0.06 + 0.02 * l
			s.veinChance += 0.045 + 0.015 * l
		"pata": s.jackpot += 0.02 + 0.01 * l
		"estampa": s.valueMult += 0.3 * l
		"reloj": s.extraDays += l

func trinket_dl(id: String, l: int) -> String:
	match id:
		"herradura": return L("+%d%% de crítico" % (5 * l), "+%d%% crit" % (5 * l))
		"canario": return L("+%d de energía" % (10 * l), "+%d energy" % (10 * l))
		"casco": return L("+%d%% de área de golpe" % (10 + 5 * l), "+%d%% hit area" % (10 + 5 * l))
		"mapa":
			var v = ("%.1f" % (4.5 + 1.5 * l)).replace(".0", "")
			return L("+%d%% de rocas grandes y +%s%% de vetas" % [6 + 2 * l, v], "+%d%% big rocks and +%s%% veins" % [6 + 2 * l, v])
		"pata": return L("+%d%% de jackpot" % (2 + l), "+%d%% jackpot" % (2 + l))
		"estampa": return L("+%d%% al valor del botín" % (30 * l), "+%d%% loot value" % (30 * l))
		"reloj": return L("Las facturas nuevas vencen %d %s después" % [l, "días" if l > 1 else "día"], "New bills are due %d %s later" % [l, "days" if l > 1 else "day"])
	return ""

func mastery_d(b: int, l: int) -> String:
	match b:
		0: return L("+%d%% de daño" % (12 * l), "+%d%% damage" % (12 * l))
		1: return L("+%d de energía y +%d%% de golpes gratis" % [8 * l, min(30, l)], "+%d energy and +%d%% free hits" % [8 * l, min(30, l)])
		2: return L("+%d%% al valor del botín" % (15 * l), "+%d%% loot value" % (15 * l))
		3: return L("+%d%% de área y +%d%% de rocas grandes" % [3 * min(25, l), min(30, l)], "+%d%% area and +%d%% big rocks" % [3 * min(25, l), min(30, l)])
	return ""

func mastery_fx(b: int, s: Dictionary, l: int) -> void:
	match b:
		0: s.dmgMult *= 1 + 0.12 * l
		1:
			s.energyMax += 8 * l
			s.freeHit += min(0.3, 0.01 * l)
		2: s.valueMult += 0.15 * l
		3:
			s.radiusMult *= 1 + 0.03 * min(25, l)
			s.bigChance += min(0.3, 0.01 * l)

func skill_fx(id: String, s: Dictionary) -> void:
	match id:
		"f1": s.dmg += 1
		"f2": s.crit += 0.10
		"f3": s.dmg += 2
		"f4": s.critMult += 1
		"f5": s.seismic = 8
		"f6": s.dmg += 5
		"f7": s.dmgMult *= 1.5
		"e1": s.energyMax += 5
		"e2": s.energyMax += 8
		"e3": s.coalBonus += 1
		"e4": s.energyMax += 10
		"e5": s.freeHit += 0.06
		"e6": s.energyMax += 12
		"e7": s.freeHit += 0.08
		"m1": s.valueMult += 0.10
		"m2": s.jackpot += 0.02
		"m3": s.valueMult += 0.25
		"m4": s.interest += 0.04
		"mr": s.rainbow += 0.003
		"m6": s.valueMult += 0.5
		"m7":
			s.rainbow += 0.003
			s.rainbowValue += 0.5
		"a1": s.radiusMult *= 1.12
		"a2": s.rocks += 2
		"a3": s.radiusMult *= 1.18
		"a4": s.spawnRate *= 1.4
		"a5": s.rocks += 3
		"a6": s.radiusMult *= 1.2
		"a7":
			s.bigChance += 0.1
			s.veinChance += 0.08

func card_fx(id: String, s: Dictionary, l: float) -> void:
	match id:
		"dmg": s.dmg += round(l)
		"crit": s.crit += 0.08 * l
		"radius": s.radiusMult *= pow(1.12, l)
		"value": s.valueMult += 0.12 * l
		"energy": s.energyMax += 8 * l
		"recover": s.energyPerBreak += l / 3.0
		"double": s.doubleHit += 0.06 * l
		"interest": s.interest += 0.05 * l
		"rocks": s.rocks += round(l)
		"dynamite": s.dynamite += 0.05 * l
		"geologo":
			s.bigChance += 0.05 * l
			s.veinChance += 0.04 * l
		"jackpot": s.jackpot += 0.02 * l
		"cadena": s.chain += 0.25 * l
		"fiebre": s.streakCap = 10
		"midas": s.goldenChance += 0.03 * l
		"ex_mecha": s.dynamite += 0.04 + 0.04 * l
		"or_midas": s.goldenChance += 0.02 + 0.01 * l

func event_roll(id: String) -> int:
	match id:
		"apagon": return randi_r(110, 170)
		"inundacion": return randi_r(15, 30)
		"suerte": return randi_r(3, 8) * 10
		"fiebre": return randi_r(3, 6)
		"fertil": return randi_r(3, 6) * 10
		"inquieta": return randi_r(2, 3)
		"niebla": return randi_r(2, 3)
		"vetamadre": return randi_r(10, 20)
		"feria": return 3
		"desvelo": return randi_r(10, 20)
		"cafe": return randi_r(2, 4) * 5
		"gordas": return randi_r(10, 25)
	return 0

func event_d(id: String, v) -> String:
	match id:
		"apagon": return L("Solo ves lo que alumbra tu lámpara.", "You only see what your lamp lights up.")
		"inundacion": return L("El agua frena el pico: %d%% menos área de golpe." % v, "Water slows the pick: %d%% less hit area." % v)
		"suerte": return L("Todo vale %d%% más hoy." % v, "Everything is worth %d%% more today." % v)
		"fiebre": return L("Rocas doradas ×%d." % v, "Golden rocks ×%d." % v)
		"fertil": return L("Las rocas brotan %d%% más rápido." % v, "Rocks sprout %d%% faster." % v)
		"inquieta": return L("Tiembla %d veces más seguido." % v, "Quakes come %d times as often." % v)
		"niebla": return L("Hay %d veces más rocas con gas." % v, "%d times as many gas rocks." % v)
		"vetamadre": return L("+%d%% de vetas hoy." % v, "+%d%% veins today." % v)
		"feria": return L("El mineral en demanda vale ×%d." % v, "The ore in demand is worth ×%d." % v)
		"desvelo": return L("Dormiste mal: %d%% menos energía." % v, "You slept badly: %d%% less energy." % v)
		"cafe": return L("+%d de energía hoy." % v, "+%d energy today." % v)
		"gordas": return L("+%d%% de rocas grandes." % v, "+%d%% big rocks." % v)
	return ""

func event_fx(id: String, s: Dictionary, v: float) -> void:
	match id:
		"inundacion": s.radiusMult *= 1 - v / 100.0
		"suerte": s.valueMult *= 1 + v / 100.0
		"fiebre": s.goldenChance *= v
		"fertil": s.spawnRate *= 1 + v / 100.0
		"inquieta": s.quakeMult = 1.0 / v
		"niebla": s.gasChance *= v
		"vetamadre": s.veinChance += v / 100.0
		"feria": s.marketUp = v
		"desvelo": s.energyMax = round(s.energyMax * (1 - v / 100.0))
		"cafe": s.energyMax += v
		"gordas": s.bigChance += v / 100.0

func syn_fx(id: String, s: Dictionary) -> void:
	match id:
		"martillo": s.dmgMult *= 1.15
		"ritmo":
			s.crit += 0.08
			s.doubleHit += 0.05
		"geologo": s.veinDmg = 0.5
		"pulmon": s.regenCapMult = 0.75
		"banquero": s.interest += 0.03
		"polvorin":
			s.dynamite += 0.05
			s.chain += 0.15
		"dorada": s.goldenLoot = 8
		"imparable": s.streakShield = 1

func path_now(id: String, s: Dictionary) -> void:
	match id:
		"demoledor": s.dmg += 2
		"magnate": s.valueMult += 0.1
		"incansable": s.energyMax += 10
		"terremoto": s.radiusMult *= 1.1

func path_tier_fx(id: String, i: int, s: Dictionary) -> void:
	match id + str(i):
		"demoledor0": s.dmgMult *= 1.15
		"demoledor1": s.critMult += 1
		"demoledor2": s.dmgMult *= 1.4
		"magnate0": s.valueMult += 0.15
		"magnate1": s.jackpot += 0.03
		"magnate2": s.valueMult += 0.5
		"incansable0": s.energyMax += 15
		"incansable1": s.freeHit += 0.1
		"incansable2":
			s.energyMax += 25
			s.streakCap = max(s.streakCap, 10)
		"terremoto0": s.radiusMult *= 1.15
		"terremoto1": s.rocks += 2
		"terremoto2":
			s.dynamite += 0.08
			s.chain += 0.15

func char_fx(id: String, s: Dictionary) -> void:
	match id:
		"lupita":
			s.energyMax += 15
			s.valueMult -= 0.1
		"bruno":
			s.dmg += 2
			s.energyMax -= 10
		"chuy":
			s.streakStep = 4
			s.energyMax -= 10
		"guero":
			s.goldenChance *= 3
			s.crit = 0

func char_ok(id: String) -> bool:
	match id:
		"lupita": return G.best >= 4
		"bruno": return G.best >= 7
		"chuy": return G.META.ach.get("racha", false)
		"guero": return G.META.ach.get("arcoiris", false)
	return true

func col_fx(id: String, s: Dictionary) -> void:
	match id:
		"fosiles": s.valueMult += 0.05
		"monedas": s.energyMax += 5

func challenge_t(id: String, n) -> String:
	match id:
		"rocas": return L("Rompe %d rocas" % n, "Break %d rocks" % n)
		"racha": return L("Haz una racha de %d" % n, "Get a %d streak" % n)
		"precision": return L("Termina con %d%% de precisión" % n, "Finish with %d%% accuracy" % n)
		"botin": return L("Gana %s en un día" % fmt(n), "Earn %s in a day" % fmt(n))
	return ""

func challenge_n(id: String, z: int) -> float:
	match id:
		"rocas": return 22 + 3 * z
		"racha": return 16 + 4 * min(z, 6)
		"precision": return 90
		"botin": return nice_round(G.S.bill.amount * 0.3)
	return 0

func challenge_prog(id: String) -> String:
	var T: Dictionary = G.T
	match id:
		"rocas": return str(T.broken)
		"racha": return str(T.bestStreak)
		"precision": return str(int(round(float(T.hits) / T.swings * 100)) if T.swings else 0) + "%"
		"botin": return fmt(T.loot)
	return ""

func challenge_check(id: String, sm: Dictionary, n: float) -> bool:
	match id:
		"rocas": return sm.broken >= n
		"racha": return sm.streak >= n
		"precision": return sm.acc >= n and sm.swings >= 20
		"botin": return sm.loot >= n
	return false

func upgrade_d(id: String, l: int) -> String:
	match id:
		"ahorros": return L("Empiezas con %s" % fmt(25 * l), "Start with %s" % fmt(25 * l))
		"termo": return L("+%d de energía" % (3 * l), "+%d energy" % (3 * l))
		"pulso": return L("+%d%% de crítico" % (2 * l), "+%d%% crit" % (2 * l))
		"ojo": return L("+%d%% al valor del botín" % (5 * l), "+%d%% loot value" % (5 * l))
		"pico": return L("Empiezas con el pico de minero", "Start with the miner's pickaxe")
		"canario": return L("Empiezas con 1 canario", "Start with 1 canary")
		"plazo": return L("La primera factura te da 1 día más", "The first bill gives you 1 extra day")
	return ""

func town_d(id: String, l: int) -> String:
	match id:
		"casa": return L("+%d de energía" % (3 * l), "+%d energy" % (3 * l))
		"capilla": return L("+%d%% de crítico" % (2 * l), "+%d%% crit" % (2 * l))
		"escuela": return L("+%d%% al valor del botín" % (4 * l), "+%d%% loot value" % (4 * l))
		"estacion": return L("+%.1f%% de roca dorada" % (0.4 * l), "+%.1f%% golden rock" % (0.4 * l))
		"herreria": return L("+%d%% de daño" % (4 * l), "+%d%% damage" % (4 * l))
		"cantina": return L("+%d%% de energía que recuperas" % (4 * l), "+%d%% energy you can recover" % (4 * l))
		"kiosco": return L("+%d%% de jackpot" % l, "+%d%% jackpot" % l)
		"mercado": return L("+%.1f al mineral en demanda" % (0.2 * l), "+%.1f to the ore in demand" % (0.2 * l))
	return ""

# ---------------- encargos ----------------
func qz() -> int:
	return min(12, G.S.billsPaid if G.S else 0)

func ore_arg() -> String:
	var u: int = G.unlocked_count()
	return ORES[randi_r(max(0, u - 3), u - 1)].id

func quest_n(id: String) -> float:
	var z = qz()
	match id:
		"rocas": return 30 + 10 * z
		"mena": return 8 + 2 * min(z, 6)
		"grandes": return 6 + z
		"jackpots": return 3 + z / 3
		"doradas": return 1 + z / 6
		"vetas": return 4 + z / 2
		"mercado": return 6 + z
		"racha": return 20 + 3 * z
		"dia": return nice_round(G.S.bill.amount * 0.45)
		"dinero": return nice_round(G.S.bill.amount * 1.2)
		"combos": return 4 + z / 2
		"criticos": return 15 + 3 * z
		"carrito": return 4 + z / 3
		"cofres", "minero", "limpio", "herramientas", "facturas", "grabados": return 2
		"temblores": return 3 + z / 3
		"precision": return 85
		"sobretiempo": return 10 + z
		"plomo", "plantas": return 6
		"jefe_golpes": return 60
		"jefes": return 1
		"rebotes": return 15
		"frescas": return 20
		"atrapar": return 30
		"brillo": return 10
	return 1

func quest_ok(id: String) -> bool:
	var z = qz()
	match id:
		"carrito": return false  # ya no pasa carrito por la mina
		"vetas": return z >= 2
		"mercado": return z >= 1
		"minero", "limpio": return G.S.day >= 2
		"herramientas":
			for t in TOOLS:
				if G.S.tools.get(t.id, 0) > 0:
					return true
			return false
		"plomo": return G.depth() > 0
		"jefe_golpes", "jefes": return G.boss_now()
		"rebotes": return G.biome() == "cristal"
		"grabados": return G.biome() == "ciudad"
		"frescas": return G.biome() == "lava"
		"atrapar": return G.biome() == "luna"
		"plantas": return G.biome() == "alien"
		"brillo": return G.biome() == "vacio"
	return true

func quest_t(id: String, n, a) -> String:
	match id:
		"rocas": return L("Rompe %d rocas" % n, "Break %d rocks" % n)
		"mena":
			var o = by_id("ORES", a)
			var nm: String = o.n if o else str(a)
			return L("Rompe %d de %s" % [n, nm], "Break %d %s" % [n, nm])
		"grandes": return L("Rompe %d rocas grandes" % n, "Break %d big rocks" % n)
		"jackpots": return L("Saca %d jackpots" % n, "Hit %d jackpots" % n)
		"doradas": return L("Rompe %d %s" % [n, "roca dorada" if n == 1 else "rocas doradas"], "Break %d golden %s" % [n, "rock" if n == 1 else "rocks"])
		"vetas": return L("Rompe %d rocas de veta" % n, "Break %d vein rocks" % n)
		"mercado": return L("Rompe %d del mineral que sube en el mercado" % n, "Break %d of the ore that's up at the market" % n)
		"racha": return L("Haz una racha de %d" % n, "Get a %d streak" % n)
		"dia": return L("Gana %s en un solo día" % fmt(n), "Earn %s in a single day" % fmt(n))
		"dinero": return L("Junta %s rompiendo rocas" % fmt(n), "Earn %s breaking rocks" % fmt(n))
		"combos": return L("Rompe 3 rocas o más de un golpe, %d veces" % n, "Break 3+ rocks in one hit, %d times" % n)
		"criticos": return L("Da %d golpes críticos" % n, "Land %d critical hits" % n)
		"carrito": return L("Pégale %d veces al carrito" % n, "Hit the cart %d times" % n)
		"cofres": return L("Abre %d cofres en la mina" % n, "Open %d chests in the mine" % n)
		"minero": return L("Ayuda a %d mineros perdidos" % n, "Help %d lost miners" % n)
		"temblores": return L("Aguanta %d temblores" % n, "Survive %d quakes" % n)
		"precision": return L("Termina un día con %d%% de precisión (mínimo 30 golpes)" % n, "End a day with %d%% accuracy (30+ swings)" % n)
		"limpio": return L("Termina %d días sin romper rocas de gas (mínimo 15 rocas)" % n, "End %d days without breaking gas rocks (15+ rocks)" % n)
		"sobretiempo": return L("Aguanta %d golpes de sobretiempo sin derrumbe" % n, "Survive %d overtime swings without a cave-in" % n)
		"herramientas": return L("Usa %d herramientas (dinamita, canario o imán)" % n, "Use %d tools (dynamite, canary or magnet)" % n)
		"facturas": return L("Paga %d facturas" % n, "Pay %d bills" % n)
		"plomo": return L("Rompe %d rocas de plomo" % n, "Break %d lead rocks" % n)
		"jefe_golpes": return L("Pégale %d veces al jefe" % n, "Hit the boss %d times" % n)
		"jefes": return L("Vence al jefe de la zona", "Defeat the zone boss")
		"rebotes": return L("Haz %d rebotes en el cristal" % n, "Get %d crystal bounces" % n)
		"grabados": return L("Junta 3 grabados iguales %d veces" % n, "Match 3 carvings %d times" % n)
		"frescas": return L("Rompe %d rocas de lava antes de que se calienten" % n, "Break %d lava rocks before they heat up" % n)
		"atrapar": return L("Atrapa %d monedas en el aire" % n, "Catch %d coins in the air" % n)
		"plantas": return L("Rompe %d plantas de Xen" % n, "Break %d Xen plants" % n)
		"brillo": return L("Rompe %d rocas del vacío mientras brillan" % n, "Break %d void rocks while they shine" % n)
	return id
