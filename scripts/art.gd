extends Node
## Arte pintado (res://art), íconos y fuentes.

var tex_cache = {}
var keys = {}
var fonts = {}
var mat_white: ShaderMaterial
var mat_tint: ShaderMaterial

const TINT_SHADER := """
shader_type canvas_item;
uniform vec4 tint : source_color = vec4(1.0);
uniform float amount = 1.0;
void fragment() {
	vec4 c = texture(TEXTURE, UV) * COLOR;
	COLOR = vec4(mix(c.rgb, tint.rgb, amount), c.a * tint.a);
}
"""

func _ready() -> void:
	var dir = DirAccess.open("res://art")
	if dir:
		for f in dir.get_files():
			var n = f.replace(".import", "").replace(".remap", "")
			var base = n.get_basename()
			var ext = n.get_extension()
			if ext in ["webp", "png", "jpg", "jpeg"]:
				keys[base] = "res://art/" + n
	for w in [500, 600, 700, 800]:
		fonts["b%d" % w] = load("res://fonts/BarlowCondensed-%d.woff2" % w)
	fonts["c400"] = load("res://fonts/CourierPrime-400.woff2")
	fonts["c700"] = load("res://fonts/CourierPrime-700.woff2")
	var sh = Shader.new()
	sh.code = TINT_SHADER
	mat_white = ShaderMaterial.new()
	mat_white.shader = sh
	mat_white.set_shader_parameter("tint", Color.WHITE)
	mat_tint = ShaderMaterial.new()
	mat_tint.shader = sh

func has(k: String) -> bool:
	return keys.has(k)

func tex(k: String) -> Texture2D:
	if tex_cache.has(k):
		return tex_cache[k]
	var t: Texture2D = null
	if keys.has(k):
		t = load(keys[k])
	tex_cache[k] = t
	return t

func icon(k: String) -> Texture2D:
	var p = "res://art/icons/%s.svg" % k
	if tex_cache.has(p):
		return tex_cache[p]
	var t: Texture2D = load(p) if ResourceLoader.exists(p) else null
	tex_cache[p] = t
	return t

func font(w := 700) -> Font:
	return fonts.get("b%d" % w, fonts["b700"])

func mono(bold := false) -> Font:
	return fonts["c700" if bold else "c400"]

## material que pinta la silueta de un color (para destellos, calor y quemado)
var _tints = {}
func tint_mat(c: Color, amount := 1.0) -> ShaderMaterial:
	var key = c.to_html() + str(amount)
	if _tints.has(key):
		return _tints[key]
	var m = mat_tint.duplicate() as ShaderMaterial
	m.set_shader_parameter("tint", c)
	m.set_shader_parameter("amount", amount)
	_tints[key] = m
	return m
