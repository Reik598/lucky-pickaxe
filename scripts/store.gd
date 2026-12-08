extends Node
## Compra del juego completo dentro de Google Play (solo en la versión "play").
## En PC, itch.io y pruebas no hace nada.

signal unlocked
signal price_ready

const FULL_FILE := "user://lp_full"
var client = null
var price := ""
var busy := false

func _ready() -> void:
	if not D.PLAY: return
	if not ClassDB.class_exists("JNISingleton") or not Engine.has_singleton("GodotGooglePlayBilling"): return
	client = load("res://addons/GodotGooglePlayBilling/BillingClient.gd").new()
	add_child(client)
	client.connected.connect(_on_connected)
	client.query_product_details_response.connect(_on_details)
	client.query_purchases_response.connect(_on_purchases)
	client.on_purchase_updated.connect(_on_purchases)
	client.start_connection()

func is_full() -> bool:
	return FileAccess.file_exists(FULL_FILE)

func _on_connected() -> void:
	client.query_product_details(PackedStringArray([D.PRODUCT_ID]), 0)
	client.query_purchases(0)

func _on_details(r: Dictionary) -> void:
	if r.get("response_code", -1) != 0: return
	for p in r.get("product_details", []):
		if p.get("product_id", "") == D.PRODUCT_ID:
			var o = p.get("one_time_purchase_offer_details", {})
			if o is Dictionary: price = str(o.get("formatted_price", ""))
			price_ready.emit()

func _on_purchases(r: Dictionary) -> void:
	busy = false
	if r.get("response_code", -1) != 0: return
	for p in r.get("purchases", []):
		if D.PRODUCT_ID in p.get("product_ids", []) and p.get("purchase_state", 0) == 1:
			if not p.get("is_acknowledged", false):
				client.acknowledge_purchase(p.get("purchase_token", ""))
			_unlock()

func _unlock() -> void:
	if not is_full():
		var f = FileAccess.open(FULL_FILE, FileAccess.WRITE)
		f.store_string("1")
		f.close()
	if D.DEMO:
		D.DEMO = false
		unlocked.emit()

## true si se pudo abrir la ventana de pago de Google
func buy() -> bool:
	if not client or not client.is_ready(): return false
	var r = client.purchase(D.PRODUCT_ID)
	busy = r.get("response_code", -1) == 0
	return busy

func restore() -> void:
	if client and client.is_ready(): client.query_purchases(0)
