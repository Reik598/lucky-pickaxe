extends Control
## Las tres vagonetas y la esmeralda del juego de apuestas.

var ui
var xs = [0.0, 1.0, 2.0]   # posición de cada vagoneta (0, 1 o 2, puede ir en medio)
var gem_y = 40.0
var gem_a = 0.0
var g = null
var t = 0.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP

func sync(gg) -> void:
	g = gg
	if g == null:
		xs = [0.0, 1.0, 2.0]
		gem_a = 0.0
		return
	for i in 3:
		xs[i] = float(g.slots[i])
	match g.phase:
		"drop":
			gem_a = 1.0
			gem_y = -60.0
			var tw = create_tween()
			tw.tween_property(self, "gem_y", -20.0, 0.4).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
		"reveal":
			gem_a = 1.0
			gem_y = 10.0
			var tw = create_tween()
			tw.tween_property(self, "gem_y", -40.0, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_:
			gem_a = 0.0
			gem_y = 40.0

func move(gg, speed: float) -> void:
	g = gg
	var tw = create_tween().set_parallel(true)
	for i in 3:
		tw.tween_method(func(v): xs[i] = v, xs[i], float(g.slots[i]), speed).set_trans(Tween.TRANS_SINE)

func _process(dt: float) -> void:
	t += dt
	queue_redraw()

func _cart_x(i: int) -> float:
	var gap = min(110.0, size.x / 3.2)
	return size.x / 2 + (xs[i] - 1) * gap

func _draw() -> void:
	var cart = Art.icon("cart")
	var gem = Art.icon("gem")
	var cw = min(96.0, size.x / 3.6)
	var ch = cw * 86 / 96.0
	var base = size.y * 0.55
	if g and gem_a > 0 and gem:
		var gx = _cart_x(g.gemCart)
		draw_texture_rect(gem, Rect2(gx - 15, base - ch * 0.2 + gem_y - 15, 30, 30), false, Color(1, 1, 1, gem_a))
	for i in 3:
		var x = _cart_x(i)
		var lift = 0.0
		if g and g.phase == "pick":
			lift = -3 * abs(sin(t * 4 + i))
		if cart:
			draw_texture_rect(cart, Rect2(x - cw / 2, base - ch / 2 + lift, cw, ch), false)
	draw_line(Vector2(10, base + ch / 2), Vector2(size.x - 10, base + ch / 2), Color("#5a5048"), 3)

func _gui_input(e: InputEvent) -> void:
	if not (e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT): return
	if not g or g.phase != "pick": return
	var best = -1
	var bd = 9999.0
	for i in 3:
		var d = abs(e.position.x - _cart_x(i))
		if d < bd:
			bd = d
			best = i
	if bd < 60:
		ui.cart_pick(best)
		accept_event()
