extends StaticBody3D

# ==============================================================================
# POSTE DE ILUMINAÇÃO DO CEMITÉRIO
# ==============================================================================

@onready var light: OmniLight3D = $OmniLight3D
@onready var bulb_mesh: MeshInstance3D = $LanternBulb

var bulb_material: StandardMaterial3D

func _ready() -> void:
	# Adiciona ao grupo de iluminação do cenário
	add_to_group("street_lights")

	# PC fraco: sombra some a partir de 14 m e a luz some entre 22 e 30 m
	if light:
		light.set_meta("sombra_base", light.shadow_enabled)
		light.shadow_enabled = light.shadow_enabled and preload("res://scripts/configuracoes.gd").sombras
		light.distance_fade_enabled = true
		light.distance_fade_shadow = 14.0
		light.distance_fade_begin = 22.0
		light.distance_fade_length = 8.0
	
	# Cria uma cópia do material da lâmpada para que cada poste possa piscar independentemente
	if bulb_mesh.material_override:
		bulb_material = bulb_mesh.material_override.duplicate()
	elif bulb_mesh.get_active_material(0):
		bulb_material = bulb_mesh.get_active_material(0).duplicate()
	else:
		bulb_material = StandardMaterial3D.new()
		bulb_material.albedo_color = Color(1.0, 0.9, 0.65)
		bulb_material.emission_enabled = true
		bulb_material.emission = Color(1.0, 0.85, 0.5)
		bulb_material.emission_energy_multiplier = 2.0
		
	bulb_mesh.material_override = bulb_material
	_enfeitar()

# Base de pedra, anéis e gaiola de ferro em volta da lâmpada (uma malha só).
# Entre y 1,1 e 1,6 o poste fica liso: é onde os bilhetes são colados.
func _enfeitar() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cil := func(r0: float, r1: float, alt: float, y: float, lados: int = 8) -> void:
		var c := CylinderMesh.new()
		c.top_radius = r1
		c.bottom_radius = r0
		c.height = alt
		c.radial_segments = lados
		c.rings = 0
		st.append_from(c, 0, Transform3D(Basis(), Vector3(0, y, 0)))
	cil.call(0.2, 0.16, 0.3, 0.15)        # pé
	cil.call(0.13, 0.1, 0.4, 0.5)         # colarinho
	cil.call(0.11, 0.11, 0.05, 0.95)      # anel
	cil.call(0.1, 0.1, 0.05, 2.2)         # anel de cima
	cil.call(0.12, 0.2, 0.08, 2.75)       # base da gaiola
	cil.call(0.24, 0.02, 0.28, 3.3, 4)    # chapéu (pirâmide)
	for k in range(4):
		var a := k * TAU / 4.0 + PI / 4.0
		var barra := BoxMesh.new()
		barra.size = Vector3(0.025, 0.45, 0.025)
		st.append_from(barra, 0, Transform3D(Basis(), Vector3(cos(a) * 0.17, 3.0, sin(a) * 0.17)))
	var mi := MeshInstance3D.new()
	mi.name = "Enfeite"
	mi.mesh = st.commit()
	var m := StandardMaterial3D.new()
	if not preload("res://scripts/texturas.gd").aplicar(m, "ferro", 0.6):
		m.albedo_color = Color(0.12, 0.12, 0.14)
	else:
		m.albedo_color = Color(0.32, 0.3, 0.3)
	m.roughness = 0.8
	mi.material_override = m
	add_child(mi)
	var pole := get_node_or_null("PoleMesh") as MeshInstance3D
	if pole:
		pole.material_override = m

# Liga ou desliga a luz e o brilho emissivo da lâmpada
func set_light_enabled(enabled: bool) -> void:
	if light:
		light.visible = enabled
	if bulb_material:
		bulb_material.emission_energy_multiplier = 2.0 if enabled else 0.0

func is_light_enabled() -> bool:
	return light.visible if light else false
