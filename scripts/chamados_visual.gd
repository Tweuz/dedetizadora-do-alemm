extends Node3D
# ==============================================================================
# VISUAL E SOM DOS CHAMADOS DA CASA (sineta, espelhos, fusíveis, rádio)
# ==============================================================================
# Só mostra: a lógica é do noite.gd, que cria um objeto interagível por peça (ids ch_*) e mexe no `enabled` dele.
# Este nó (filho "Chamados" da casa) escuta esses objetos nascerem, mudarem e sumirem, em todas as máquinas:
#   ch_esp_0/1  desligado = pano por cima do espelho (fica até o próximo chamado)
#   ch_fus_0..2 nasceu = alavanca cai e a lâmpada do porão apaga; desligado = alavanca sobe e a luz fica verde;
#               religado (errou) = tudo cai com um estalo
#   ch_radio    existe = rádio ligado (estática + mostrador aceso); sumiu = desligou
#   sineta      balança em cada badalada (casa_som.badalou)

const DIR := "res://audio/chamados/"
const PANO_T := 0.45

var casa: Node = null
var _panos: Array[MeshInstance3D] = []
var _alavancas: Array[Node3D] = []
var _luzinhas: Array[StandardMaterial3D] = []
var _luz_quadro: OmniLight3D
var _sino: Node3D
var _sino_t := 99.0
var _radio: AudioStreamPlayer3D
var _radio_luz: OmniLight3D
var _radio_mostrador: MeshInstance3D
var _som_quadro: AudioStreamPlayer3D
var _estalo_t := 99.0    # segundos desde o último estalo (as três chaves caem juntas: um estalo só)
var _tw: Dictionary = {}

func _ready() -> void:
	casa = get_parent()
	for p: Vector3 in casa.ESPELHOS:
		_panos.append(_pano(p))
	_quadro(casa.QUADRO)
	_sineta(casa.SINO)
	_montar_radio(casa.RADIO)
	var som := casa.get_node_or_null("Som")
	if som:
		som.badalou.connect(func() -> void: _sino_t = 0.0)
	var noite: Node = casa.get_parent().get_node_or_null("Noite") if casa.get_parent() else null
	if noite:
		noite.child_entered_tree.connect(_objeto_nasceu)
		for c in noite.get_children():
			_objeto_nasceu(c)

# ------------------------------------------------------------------------------
# Eventos
# ------------------------------------------------------------------------------
func _objeto_nasceu(no: Node) -> void:
	if not no.has_signal("ajustado"):
		return
	var id := str(no.get("id"))
	var i := id.get_slice("_", 2).to_int()
	if id.begins_with("ch_esp_"):
		_cobrir(i, false)
		no.connect("ajustado", func(ligado: bool) -> void: _cobrir(i, not ligado))
	elif id.begins_with("ch_fus_"):
		_alavanca(i, false)
		_porao_aceso(false)
		no.connect("ajustado", _fusivel_mudou.bind(i))
		# o chamado acabou (cumprido ou não): a força volta
		no.tree_exiting.connect(func() -> void:
			if is_inside_tree():
				_alavanca(i, true)
				_porao_aceso(true))
	elif id == "ch_radio":
		_radio_ligado(true)
		no.tree_exiting.connect(func() -> void:
			if is_inside_tree():
				_radio_ligado(false))

func _fusivel_mudou(ligado: bool, i: int) -> void:
	# `enabled` do objeto: false = fusível já religado; true de novo = errou e tudo caiu
	_alavanca(i, not ligado)
	if not ligado:
		_tocar(_som_quadro, "fusivel_liga")
	elif _estalo_t > 0.3:
		_estalo_t = 0.0
		_tocar(_som_quadro, "fusivel_estalo")
		_luz_quadro.light_color = Color(0.7, 0.85, 1.0)
		_luz_quadro.light_energy = 5.0
		var tw := _novo_tween("faisca")
		tw.tween_property(_luz_quadro, "light_energy", 0.0, 0.08)
		tw.tween_property(_luz_quadro, "light_energy", 4.0, 0.03)
		tw.tween_property(_luz_quadro, "light_energy", 0.0, 0.2)
		tw.tween_callback(_cor_do_quadro)

# ------------------------------------------------------------------------------
# Estados
# ------------------------------------------------------------------------------
func _cobrir(i: int, sim: bool) -> void:
	if i < 0 or i >= _panos.size():
		return
	var p := _panos[i]
	if sim == p.visible:
		return
	p.visible = sim
	if sim:
		p.scale = Vector3(0.85, 0.05, 1.8)
		_novo_tween("pano%d" % i).tween_property(p, "scale", Vector3.ONE, PANO_T).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_tocar(p.get_child(0) as AudioStreamPlayer3D, "pano")

func _alavanca(i: int, em_cima: bool) -> void:
	if i < 0 or i >= _alavancas.size():
		return
	_novo_tween("alav%d" % i).tween_property(_alavancas[i], "rotation:z", 0.35 if em_cima else -1.0, 0.12).set_trans(Tween.TRANS_QUAD)
	_luzinhas[i].emission = Color(0.25, 1.0, 0.3) if em_cima else Color(1.0, 0.07, 0.03)

func _porao_aceso(sim: bool) -> void:
	var l := casa.get_node_or_null("Luzes")
	if l:
		l.lampada(sim)
	_luz_quadro.visible = not sim    # no escuro, o vermelho das luzinhas é o que guia até o quadro
	_cor_do_quadro()

func _cor_do_quadro() -> void:
	_luz_quadro.light_color = Color(1.0, 0.15, 0.08)
	_luz_quadro.light_energy = 0.7

func _radio_ligado(sim: bool) -> void:
	_radio_luz.visible = sim
	_radio_mostrador.visible = sim
	if sim:
		var s: AudioStream = load(DIR + "radio_estatica.ogg")
		if s is AudioStreamOggVorbis:
			(s as AudioStreamOggVorbis).loop = true
		_radio.stream = s
		_radio.play(randf() * 12.0)
	elif _radio.playing:
		_tocar(_radio, "radio_desliga")

func _process(dt: float) -> void:
	_estalo_t += dt
	if _sino_t < 7.0:
		_sino_t += dt
		_sino.rotation.x = sin(_sino_t * 4.4) * 0.55 * exp(-_sino_t * 0.55)
	if _radio_luz.visible:
		_radio_luz.light_energy = 0.35 + 0.12 * sin(Time.get_ticks_msec() * 0.019) + randf() * 0.1

func _tocar(p: AudioStreamPlayer3D, nome: String) -> void:
	p.stream = load(DIR + nome + ".ogg")
	p.play()

func _novo_tween(chave: String) -> Tween:
	if _tw.has(chave) and (_tw[chave] as Tween).is_valid():
		(_tw[chave] as Tween).kill()
	_tw[chave] = create_tween()
	return _tw[chave]

# ------------------------------------------------------------------------------
# Modelos (por código)
# ------------------------------------------------------------------------------
func _fonte(pos: Vector3, db: float, unidade: float, alcance: float, pai: Node3D = self) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.position = pos
	p.volume_db = db
	p.unit_size = unidade
	p.max_distance = alcance
	pai.add_child(p)
	return p

func _peca(malha: Mesh, mat: Material, pos: Vector3, pai: Node3D = self) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = malha
	mi.material_override = mat
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pai.add_child(mi)
	return mi

func _bloco(t: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = t
	return b

func _tubo(base: float, topo: float, alt: float, lados: int = 12) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.bottom_radius = base
	c.top_radius = topo
	c.height = alt
	c.radial_segments = lados
	c.rings = 1
	return c

func _cor(c: Color, rug: float = 0.6, metal: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rug
	m.metallic = metal
	return m

# Pano pendurado por cima do espelho: preso em cima, dobras que abrem para baixo, barra torta. Olha para +Z.
func _pano(centro: Vector3) -> MeshInstance3D:
	const NX := 16
	const NY := 10
	var larg := 1.2
	var alt := 1.75
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ponto := func(ix: int, iy: int) -> Vector3:
		var u := float(ix) / NX
		var v := float(iy) / NY
		var x := (u - 0.5) * larg * (1.0 - 0.06 * sin(v * PI))
		var z := 0.1 + (0.012 + 0.05 * v) * sin(u * 23.0 + sin(v * 3.0 + u * 5.0)) - 0.05 * pow(absf(u - 0.5) * 2.0, 4.0)
		var y := -v * alt * (1.0 + 0.05 * sin(u * 9.0 + centro.x) * v)
		return Vector3(x, y, z)
	for iy in NY:
		for ix in NX:
			var a: Vector3 = ponto.call(ix, iy)
			var b: Vector3 = ponto.call(ix + 1, iy)
			var c: Vector3 = ponto.call(ix + 1, iy + 1)
			var d: Vector3 = ponto.call(ix, iy + 1)
			for q: Vector3 in [a, b, c, a, c, d]:
				st.add_vertex(q)
	st.index()
	st.generate_normals()
	var mat := _cor(Color(0.035, 0.033, 0.038), 0.95)
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var mi := _peca(st.commit(), mat, Vector3(centro.x, centro.y + 0.85, centro.z))
	mi.visible = false
	_fonte(Vector3(0, -0.6, 0.2), -4.0, 2.0, 14.0, mi)
	return mi

# Quadro na parede: tábua, três chaves de faca numeradas e uma luzinha por chave. Olha para +X.
func _quadro(c: Vector3) -> void:
	var ferro := _cor(Color(0.13, 0.13, 0.14), 0.5, 0.6)
	var cobre := _cor(Color(0.55, 0.27, 0.13), 0.4, 0.8)
	var baquelite := _cor(Color(0.05, 0.03, 0.025), 0.35)
	_peca(_bloco(Vector3(0.05, 0.75, 1.75)), casa._mat("madeira_escura"), c + Vector3(0.025, 0, 0))
	_peca(_bloco(Vector3(0.03, 0.5, 0.05)), ferro, c + Vector3(0.03, 0.62, 0))      # conduíte até a caixa de cima
	for i in 3:
		var p := c + Vector3(0.05, 0, -0.6 + 0.6 * i)
		_peca(_bloco(Vector3(0.025, 0.46, 0.2)), ferro, p + Vector3(0.012, -0.02, 0))
		for s: int in [-1, 1]:
			_peca(_bloco(Vector3(0.06, 0.05, 0.02)), cobre, p + Vector3(0.05, 0.14, s * 0.05))
			_peca(_bloco(Vector3(0.05, 0.05, 0.02)), cobre, p + Vector3(0.045, -0.1, s * 0.05))
		var pivo := Node3D.new()
		pivo.position = p + Vector3(0.06, -0.1, 0)
		add_child(pivo)
		var braco := Node3D.new()              # a faca aponta para fora e para cima; o pivô gira em z
		pivo.add_child(braco)
		braco.rotation.z = -0.35
		for s: int in [-1, 1]:
			_peca(_bloco(Vector3(0.012, 0.26, 0.02)), cobre, Vector3(0, 0.13, s * 0.05), braco)
		_peca(_bloco(Vector3(0.025, 0.03, 0.14)), baquelite, Vector3(0, 0.26, 0), braco)
		var cabo := _peca(_tubo(0.018, 0.022, 0.13, 10), baquelite, Vector3(0.06, 0.28, 0), braco)
		cabo.rotation.z = -PI / 2.0
		_alavancas.append(pivo)
		var brilho := _cor(Color(0.05, 0.05, 0.05), 0.3)
		brilho.emission_enabled = true
		brilho.emission_energy_multiplier = 2.2
		var bola := SphereMesh.new()
		bola.radius = 0.025
		bola.height = 0.05
		bola.radial_segments = 10
		bola.rings = 5
		_peca(bola, brilho, p + Vector3(0.02, 0.29, 0))
		_luzinhas.append(brilho)
		var num := Label3D.new()
		num.text = str(i + 1)
		num.font_size = 96
		num.pixel_size = 0.0016
		num.modulate = Color(0.85, 0.8, 0.65)
		num.outline_size = 0
		num.rotation.y = PI / 2.0
		num.position = p + Vector3(0.004, -0.3, 0)
		add_child(num)
		_alavanca(i, true)
	_luz_quadro = OmniLight3D.new()
	_luz_quadro.omni_range = 4.0
	_luz_quadro.position = c + Vector3(0.45, 0.35, 0)
	_luz_quadro.visible = false
	add_child(_luz_quadro)
	_cor_do_quadro()
	_som_quadro = _fonte(c + Vector3(0.1, 0, 0), 0.0, 3.0, 30.0)

func _sineta(c: Vector3) -> void:
	_sino = Node3D.new()
	_sino.position = c + Vector3(0, 2.36, 0)
	add_child(_sino)
	_peca(_tubo(0.24, 0.1, 0.42), casa._mat("latao"), Vector3(0, -0.26, 0), _sino)
	_peca(_tubo(0.26, 0.26, 0.04), casa._mat("latao"), Vector3(0, -0.48, 0), _sino)
	_peca(_tubo(0.04, 0.04, 0.12, 6), casa._mat("ferro"), Vector3(0, -0.56, 0), _sino)
	_peca(_bloco(Vector3(0.018, 1.0, 0.018)), casa._mat("lencol"), Vector3(0, -1.1, 0), _sino)   # corda

func _montar_radio(c: Vector3) -> void:
	_radio = _fonte(c, -3.0, 2.2, 20.0)
	_radio.attenuation_filter_cutoff_hz = 3000.0
	_radio_luz = OmniLight3D.new()
	_radio_luz.light_color = Color(1.0, 0.6, 0.22)
	_radio_luz.omni_range = 2.2
	_radio_luz.position = c + Vector3(0, 0.12, -0.35)
	_radio_luz.visible = false
	add_child(_radio_luz)
	var m := _cor(Color(0.1, 0.06, 0.02))
	m.emission_enabled = true
	m.emission = Color(1.0, 0.6, 0.2)
	m.emission_energy_multiplier = 2.5
	_radio_mostrador = _peca(_bloco(Vector3(0.09, 0.035, 0.004)), m, c + Vector3(0, 0.04, -0.14))
	_radio_mostrador.visible = false
