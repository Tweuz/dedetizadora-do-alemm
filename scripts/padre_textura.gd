extends Node
# Fica no ghost.tscn: depois que o ghost.gd monta o padre (_build_visual), põe
# textura de lã grossa (Poly Haven, CC0) na batina. Só o visual; o ghost.gd não muda.

const TEX := preload("res://assets/texturas/poly_wool_herringbone.png")
const LADRILHO := 3.2   # repetições por metro (no espaço do próprio pedaço)

func _ready() -> void:
	_aplicar.call_deferred()

func _aplicar() -> void:
	var feitos := {}
	_varrer(get_parent(), feitos)

func _varrer(n: Node, feitos: Dictionary) -> void:
	if n is GeometryInstance3D:
		var m = (n as GeometryInstance3D).material_override
		if m is StandardMaterial3D and not feitos.has(m):
			feitos[m] = true
			_batina(m)
	for c in n.get_children():
		_varrer(c, feitos)

# A batina é o material quase preto e sem textura (ghost.gd: "manto")
func _batina(m: StandardMaterial3D) -> void:
	var c := m.albedo_color
	if m.albedo_texture != null or m.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED:
		return
	if c.r > 0.08 or c.g > 0.08 or c.b > 0.09 or c.r < 0.03:
		return
	m.albedo_texture = TEX
	m.albedo_color = Color(c.r * 1.7, c.g * 1.7, c.b * 1.7)
	m.uv1_triplanar = true
	m.uv1_scale = Vector3.ONE * LADRILHO
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
