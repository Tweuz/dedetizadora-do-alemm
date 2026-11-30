extends Node3D

# ==============================================================================
# CADEIRA DO PADRE (onde o fantasma fica sentado esperando, dentro da capela)
# ==============================================================================
# O fantasma procura um nó do grupo "padre_assento" para saber onde sentar.
# Fica no grupo certo e é construída por código (madeira escura, encosto alto).

func _ready() -> void:
	add_to_group("padre_assento")

	var madeira := StandardMaterial3D.new()
	madeira.albedo_color = Color(0.13, 0.085, 0.05)
	madeira.roughness = 0.95

	# Assento
	_caixa(Vector3(0.7, 0.08, 0.65), Vector3(0, 0.5, 0), madeira)
	# Encosto alto (atrás do assento, ele fica de costas pro altar)
	_caixa(Vector3(0.7, 1.3, 0.09), Vector3(0, 1.1, -0.3), madeira)
	# Topo pontudo do encosto
	var topo := _caixa(Vector3(0.9, 0.12, 0.14), Vector3(0, 1.8, -0.3), madeira)
	topo.rotation.z = 0.04
	# Braços
	_caixa(Vector3(0.08, 0.08, 0.55), Vector3(-0.38, 0.8, -0.02), madeira)
	_caixa(Vector3(0.08, 0.08, 0.55), Vector3(0.38, 0.8, -0.02), madeira)
	# Pernas
	for x in [-0.3, 0.3]:
		for z in [-0.26, 0.26]:
			_caixa(Vector3(0.07, 0.5, 0.07), Vector3(x, 0.25, z), madeira)

func _caixa(tamanho: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = tamanho
	m.mesh = b
	m.material_override = mat
	m.position = pos
	add_child(m)
	return m
