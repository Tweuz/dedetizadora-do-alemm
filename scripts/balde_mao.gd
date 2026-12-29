extends Node3D
# ==============================================================================
# BALDE NA MÃO (Vigília, chamado da água): só visual
# ==============================================================================
# Quem leva a água benta carrega o balde do poço na mão esquerda. O dono vê no canto da tela (preso
# na câmera); os outros veem no corpo dele. noite.gd manda a lista de quem carrega (`atualizar`).

const MODELO := "res://assets/casa/modelos/wooden_bucket_01.glb"
const MAO_LOCAL := Vector3(-0.36, -0.13, -0.72)   # onde a mão segura a alça, no espaço da câmera
const MAO_CORPO := Vector3(-0.33, 0.86, -0.16)   # idem, no corpo visto pelos outros
const GRUPO := "balde_na_mao"

var peer := 0
var _p: Node3D = null
var _balanco: Node3D = null
var _agua: MeshInstance3D = null
var _ant := Vector3.ZERO
var _vel := 0.0
var _t := 0.0

# Deixa um balde na mão de cada peer da lista e tira o dos outros
static func atualizar(arvore: SceneTree, peers: Array, meu: int) -> void:
	var com := {}
	for b in arvore.get_nodes_in_group(GRUPO):
		if b.is_queued_for_deletion():
			continue
		if b.peer in peers:
			com[b.peer] = true
		else:
			b.largar()
	for p in arvore.get_nodes_in_group("players"):
		var id := str(p.name).to_int()
		if id in peers and not com.has(id):
			var b: Node3D = new()
			b.name = "BaldeNaMao"
			b.peer = id
			b._p = p
			var cam = p.get("camera") if id == meu else null
			b.position = MAO_LOCAL if cam is Node3D else MAO_CORPO
			(cam if cam is Node3D else p).add_child(b)

func _ready() -> void:
	add_to_group(GRUPO)
	_segura(true)
	_ant = _p.global_position
	_balanco = Node3D.new()
	add_child(_balanco)
	var m := (load(MODELO) as PackedScene).instantiate() as Node3D
	_balanco.add_child(m)
	var ab := AABB()
	for mi: MeshInstance3D in m.find_children("*", "MeshInstance3D", true, false):
		ab = ab.merge(mi.transform * mi.get_aabb()) if ab.size != Vector3.ZERO else mi.transform * mi.get_aabb()
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var esc := 0.34 / maxf(ab.size.y, 0.01)      # 34 cm do fundo até o alto da alça
	m.scale = Vector3.ONE * esc
	m.position = -Vector3(ab.get_center().x, ab.end.y, ab.get_center().z) * esc
	_agua = MeshInstance3D.new()
	var disco := CylinderMesh.new()
	disco.top_radius = 0.1
	disco.bottom_radius = 0.1
	disco.height = 0.002
	disco.radial_segments = 16
	disco.rings = 0
	_agua.mesh = disco
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.1, 0.16, 0.2)
	mat.roughness = 0.08
	mat.metallic_specular = 0.9
	_agua.material_override = mat
	_agua.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_agua.position.y = -0.2
	if get_parent() is Camera3D:
		# o dono precisa enxergar o próprio balde mesmo no escuro do quintal: brilho próprio bem fraco
		mat.emission_enabled = true
		mat.emission = Color(0.03, 0.055, 0.07)
		for mi: MeshInstance3D in m.find_children("*", "MeshInstance3D", true, false):
			for i in mi.mesh.get_surface_count():
				var mm := mi.mesh.surface_get_material(i) as BaseMaterial3D
				if mm:
					mm = mm.duplicate()
					mm.emission_enabled = true
					mm.emission = Color.WHITE
					mm.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
					mm.emission_texture = mm.albedo_texture
					mm.emission_energy_multiplier = 0.07
					mi.set_surface_override_material(i, mm)
	_balanco.add_child(_agua)

func largar() -> void:
	_segura(false)
	queue_free()

func _segura(sim: bool) -> void:
	var c: Node = _p.get_node_or_null("Corpo") if is_instance_valid(_p) else null
	if c:
		c.set("com_balde", sim)

# O balde fica sempre em pé (não acompanha o olhar para cima e para baixo) e balança com o passo
func _process(dt: float) -> void:
	if not is_instance_valid(_p) or dt <= 0.0:
		return
	var d := _p.global_position - _ant
	_ant = _p.global_position
	d.y = 0.0
	if d.length() < 1.5:
		_vel = lerpf(_vel, minf(d.length() / dt, 7.0), minf(dt * 6.0, 1.0))
	_t += dt * (1.5 + _vel * 1.6)
	var forca := 0.012 + _vel * 0.022
	var giro := Basis(Vector3.UP, _p.global_rotation.y)
	_balanco.global_basis = giro * Basis.from_euler(Vector3(sin(_t) * forca, 0.3, cos(_t * 0.5) * forca))
	_agua.rotation = Vector3(-sin(_t - 0.6) * forca * 1.5, 0, -cos(_t * 0.5 - 0.6) * forca * 1.5)
