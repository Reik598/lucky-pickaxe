extends Node
## Sonido hecho con código, igual que en el juego original: tonos y ruido filtrado.
## Cada sonido se calcula una vez, se guarda y se toca en un reproductor libre.

const RATE := 22050.0
const VOICES := 16
var players: Array[AudioStreamPlayer] = []
var busy: Array[float] = []
var cache = {}
var clock = 0.0
var last_tick = -1.0
var music = {"t": 0.0, "i": 0}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in VOICES:
		var p = AudioStreamPlayer.new()
		var g = AudioStreamGenerator.new()
		g.mix_rate = RATE
		g.buffer_length = 2.2
		p.stream = g
		p.volume_db = 0
		add_child(p)
		players.append(p)
		busy.append(0.0)

# sonidos grabados (los que mandó Ricardo): golpe de pico en mineral y monedas
var samples = {"pico": preload("res://sounds/golpe-pico-mineral.ogg"), "monedas": preload("res://sounds/monedas.ogg")}
var sample_players: Array[AudioStreamPlayer] = []
var sample_last = {}

func sample(k: String, vol_db := 0.0, pitch_var := 0.06, min_gap := 0.0) -> void:
	if G.muted or not samples.has(k):
		return
	if min_gap > 0 and clock - sample_last.get(k, -99.0) < min_gap:
		return
	sample_last[k] = clock
	if sample_players.is_empty():
		for i in 6:
			var sp = AudioStreamPlayer.new()
			add_child(sp)
			sample_players.append(sp)
	var p: AudioStreamPlayer = null
	for sp in sample_players:
		if not sp.playing:
			p = sp
			break
	if not p:
		p = sample_players[0]
		sample_players.push_back(sample_players.pop_front())
	p.stream = samples[k]
	p.volume_db = vol_db
	p.pitch_scale = 1.0 + randf_range(-pitch_var, pitch_var)
	p.play()

func _process(dt: float) -> void:
	clock += dt
	for i in VOICES:
		if busy[i] > 0 and clock > busy[i]:
			busy[i] = 0
			players[i].stop()
	update_music(dt)

## llama a f después de t segundos
func later(t: float, f: Callable) -> void:
	if t <= 0:
		f.call()
		return
	if G.sim_q != null:  # solo el bot de balance: el tiempo corre simulado
		G.sim_q.append([t, f])
		return
	get_tree().create_timer(t, true).timeout.connect(f)

func _play(frames: PackedVector2Array, dur: float) -> void:
	if G.muted:
		return
	var best = -1
	for i in VOICES:
		if busy[i] == 0:
			best = i
			break
	if best < 0:
		var mn = INF
		for i in VOICES:
			if busy[i] < mn:
				mn = busy[i]
				best = i
	var p = players[best]
	p.stop()
	p.play()
	var pb = p.get_stream_playback() as AudioStreamGeneratorPlayback
	if pb:
		var n: int = min(frames.size(), pb.get_frames_available())
		pb.push_buffer(frames if n == frames.size() else frames.slice(0, n))
	busy[best] = clock + dur + 0.05

func tone(freq: float, dur: float, type := "triangle", vol := 0.07, slide := 0.0) -> void:
	if G.muted:
		return
	var key = "t%d|%.2f|%s|%.3f|%.2f" % [int(freq), dur, type, vol, slide]
	var fr: PackedVector2Array
	if cache.has(key):
		fr = cache[key]
	else:
		var n = int(RATE * dur)
		fr = PackedVector2Array()
		fr.resize(n)
		var ph = 0.0
		var gend = 0.0001 / max(vol, 0.0002)
		for i in n:
			var q = float(i) / n
			var f = freq * (pow(slide, q) if slide else 1.0)
			ph = fmod(ph + f / RATE, 1.0)
			var v: float
			match type:
				"sine": v = sin(ph * TAU)
				"square": v = 1.0 if ph < 0.5 else -1.0
				"sawtooth": v = 2.0 * ph - 1.0
				_: v = 4.0 * abs(ph - 0.5) - 1.0
			var s = v * vol * pow(gend, q) * 1.6
			fr[i] = Vector2(s, s)
		if cache.size() < 600:
			cache[key] = fr
	_play(fr, dur)

func noise(dur: float, freq: float, vol: float) -> void:
	if G.muted:
		return
	var key = "n%.2f|%d|%.2f|%d" % [dur, int(freq / 50) * 50, vol, randi() % 3]
	var fr: PackedVector2Array
	if cache.has(key):
		fr = cache[key]
	else:
		var n = int(RATE * dur)
		fr = PackedVector2Array()
		fr.resize(n)
		# filtro pasa-banda (RBJ), Q = 0.8
		var w0: float = TAU * min(freq, RATE * 0.45) / RATE
		var alpha = sin(w0) / (2 * 0.8)
		var a0 = 1 + alpha
		var b0 = alpha / a0
		var b2 = -alpha / a0
		var a1 = -2 * cos(w0) / a0
		var a2 = (1 - alpha) / a0
		var x1 = 0.0; var x2 := 0.0; var y1 := 0.0; var y2 := 0.0
		for i in n:
			var x = (randf() * 2 - 1) * pow(1 - float(i) / n, 2)
			var y = b0 * x + b2 * x2 - a1 * y1 - a2 * y2
			x2 = x1; x1 = x; y2 = y1; y1 = y
			var s: float = clamp(y * vol * 1.4, -1, 1)
			fr[i] = Vector2(s, s)
		if cache.size() < 600:
			cache[key] = fr
	_play(fr, dur)

func sfx(k: String, o = null) -> void:
	match k:
		"swing": noise(0.05, 2400, 0.08)
		"hit":
			noise(0.08, D.rand(700, 1100), 0.5)
			tone(D.rand(140, 180), 0.08, "square", 0.03, 0.5)
		"brk":
			noise(0.22, 500, 0.6)
			tone(90, 0.2, "sine", 0.1, 0.5)
		"coin":
			if clock - last_tick < 0.045:
				return
			last_tick = clock
			tone(D.rand(1500, 1900), 0.07, "square", 0.018)
		"jackpot":
			var fs = [523, 659, 784, 1047]
			for i in 4:
				later(i * 0.08, func(): tone(fs[i], 0.25, "triangle", 0.07))
		"pay":
			tone(392, 0.15)
			later(0.11, func(): tone(587, 0.3))
		"buy": tone(660, 0.12, "triangle", 0.06)
		"miss": noise(0.06, 300, 0.25)
		"hitOre":
			match o.snd:
				"soft": noise(0.08, 420, 0.5)
				"metal":
					noise(0.05, 1500, 0.3)
					tone(o.p, 0.25, "square", 0.022)
					tone(o.p * 2.76, 0.15, "sine", 0.02)
				"crystal":
					noise(0.04, 3000, 0.2)
					tone(o.p, 0.3, "sine", 0.05)
					tone(o.p * 1.5, 0.25, "sine", 0.03)
				_: sfx("hit")
		"brkOre":
			match o.snd:
				"soft": noise(0.3, 300, 0.6)
				"metal":
					noise(0.2, 700, 0.5)
					tone(o.p, 0.5, "triangle", 0.06)
					tone(o.p * 1.26, 0.45, "triangle", 0.04)
				"crystal":
					var p: float = o.p
					var ms = [1, 1.25, 1.5, 2]
					for i in 4:
						later(i * 0.055, func(): tone(p * ms[i], 0.35, "sine", 0.05))
					noise(0.15, 4000, 0.2)
				_: sfx("brk")
		"gas": noise(0.7, 2600, 0.35)
		"rumble":
			noise(1.3, 80, 1)
			tone(55, 1.2, "sine", 0.12, 0.7)
		"cart":
			tone(300, 0.2, "square", 0.03)
			noise(0.15, 1200, 0.3)

## guitarra en el pueblo (La menor, Sol, Fa, Mi) y goteo con eco en la mina
func update_music(dt: float) -> void:
	if G.muted or not G.CFG.get("music", true) or G.mode == "intro":
		return
	music.t -= dt
	if music.t > 0:
		return
	if G.mode == "mine":
		var f = D.rand(900, 1500)
		tone(f, 0.18, "sine", 0.02, 0.55)
		later(0.26, func(): tone(f * 0.98, 0.16, "sine", 0.007, 0.55))
		if randf() < 0.15:
			noise(1.6, 90, 0.05)
		music.t = D.rand(1.2, 3.5)
	else:
		var ARP: Array = D.ARP
		var ch: Array = ARP[int(music.i / 8) % 4]
		var k: int = music.i % 8
		if k == 0:
			tone(ch[0] / 2.0, 1.8, "triangle", 0.035)
		var f: float = ch[[0, 1, 2, 3, 2, 1, 2, 1][k]]
		tone(f, 0.9, "triangle", 0.028)
		tone(f * 2, 0.3, "sine", 0.008)
		music.i += 1
		music.t = 0.3
