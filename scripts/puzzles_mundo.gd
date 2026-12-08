extends Node3D

# ==============================================================================
# OBJETOS DOS PUZZLES NO MUNDO (velas, cofre, portas, retratos, alavancas,
# caixa de ferro, pentagrama, diário e bilhetes)
# ==============================================================================
# Só desenha e posiciona as coisas. Quem decide o que acontece é o Historia
# (servidor); este script escuta o sinal "mudou" e atualiza o visual em todos.

const Texturas := preload("res://scripts/texturas.gd")
const Casas := preload("res://scripts/casas.gd")
const Sub2 := preload("res://scripts/subsolo2.gd")
const Interagivel := preload("res://scripts/interagivel.gd")
const ItemModelos := preload("res://scripts/item_modelos.gd")
const SoundBank := preload("res://scripts/sound_bank.gd")

const Y_SUBSOLO := -3.5
const COR_VELAS: Array[Color] = [
	Color(0.9, 0.12, 0.1), Color(0.2, 0.4, 1.0), Color(1.0, 0.68, 0.1), Color(0.15, 0.85, 0.3), Color(0.7, 0.25, 0.95)]
const NOMES_VELAS: Array[String] = ["vermelha", "azul", "âmbar", "verde", "roxa"]
const VITIMAS: Array[String] = ["Marta", "Aurélio", "Clara", "Tomás"]
const PENT_CENTRO := Vector3(25.0, Y_SUBSOLO, -33.0)   # sala do pentagrama (nordeste do subsolo)
const ALAV_DX := 9.0       # alavancas e armário delas ficam na sala leste (x + 9)
const CAIXA_DZ := 7.3      # a caixa de ferro fica na sala sul (z + 7.3)

var _mapa: Node = null
var _h: Node = null
var _mats: Dictionary = {}

var _velas: Array = []          # [{chama, luz, inter}]
var _digitos: Dictionary = {}   # id -> Label3D
var _retratos: Array = []       # [{mat, nome}]
var _alavancas: Dictionary = {} # id -> pivô
var _porta_subsolo: Node3D = null
var _porta_cripta: Node3D = null
var _pent_mat: StandardMaterial3D = null
var _pent_luz: OmniLight3D = null
var _pent_inter: Node3D = null
var _pent_marcas: Array[Node3D] = []   # modelo do pertence em cada ponta (aparece quando é colocado)
var _diario: Node3D = null
var _diario_inter: Node3D = null
var _cofre_led: MeshInstance3D = null
var _tentativas: Dictionary = {}   # "cofre"/"caixa" -> Label3D
var _alcapao_tampa: Node3D
var _notas_criadas: bool = false

func _ready() -> void:
	name = "PuzzlesMundo"
	_mapa = get_parent()
	_construir_velas()
	_construir_porta_subsolo()
	_construir_cripta()
	_construir_cofre_coveiro()
	_construir_retratos()
	_construir_alavancas()
	_construir_caixa_ferro()
	_construir_novos()
	_construir_pentagrama()
	_luz_subsolo()
	_construir_armarios()
	_construir_selos()
	_construir_subsolo_fundo()

func _process(_d: float) -> void:
	if _h == null:
		_h = get_tree().root.find_child("Historia", true, false)
		if _h:
			_h.mudou.connect(_on_mudou)
			# Se já aconteceu alguma coisa antes de eu existir, aplica agora
			for k in _h.estado:
				_on_mudou(k, _h.estado[k])
			# só liga os sons depois da sincronização inicial (quem entra no meio da partida não ouve tudo de uma vez)
			get_tree().create_timer(1.5).timeout.connect(func(): _pronto = true)
		return

# ==============================================================================
# PUZZLES NOVOS (rodada 12; lógica no historia.gd): sino+órgão, espelhos, vela do ritual.
# Visual provisório (caixas e cilindros): o Claude Code troca por modelos de verdade.
# ==============================================================================
var _espelhos: Array = []
var _vela_ritual: Node3D = null

func _construir_novos() -> void:
	var bronze := _cor(Color(0.5, 0.36, 0.14), 0.0, 0.4)
	var madeira := _tex("lambri", Color(0.3, 0.22, 0.15), 0.5)
	# SINO da capela (rodada 12, Claude Code): armação de madeira com dois pés e travessa, sino de bronze
	# torneado pendurado num cabeçote, corda que desce do braço. Balança a cada toque (`_balancar_sino`).
	# Fica a oeste do altar, longe do candelabro (-2,6) e dos bancos (z -39).
	_construir_sino(madeira)
	# ESPELHOS na sala sul (rodada 12, Claude Code): base de ferro fixa, forquilha e espelho com moldura que
	# giram juntos (de 45 em 45 graus, animado). O feixe de luz sai da pedra da parede oeste e vai de espelho
	# em espelho até o olho de vidro da caixa de ferro, só até `espelhos_alcance` (ver `_feixe_alcance`).
	_construir_espelhos(madeira)
	# VELA DO RITUAL (altar da capela, do outro lado do sino)
	_vela_ritual = Node3D.new()
	_vela_ritual.position = Vector3(4.0, 0.2, -41.4)
	add_child(_vela_ritual)
	_cilindro(_vela_ritual, Vector3(0, 0.55, 0), 0.05, 0.08, 1.1, bronze, 10)
	_cilindro(_vela_ritual, Vector3(0, 1.2, 0), 0.04, 0.04, 0.3, _cor(Color(0.85, 0.8, 0.7)), 8)
	var chama := _cilindro(_vela_ritual, Vector3(0, 1.42, 0), 0.0, 0.035, 0.12, _cor(Color(1.0, 0.6, 0.15), 3.0), 6)
	chama.name = "Chama"
	_interagivel(self, "ritual_vela", "Pegar a vela do ritual", Vector3(4.0, 1.0, -40.8), Vector3(1.4, 1.8, 1.2))

const SINO_C := Vector3(-4.7, 0.0, -41.2)   # centro da armação (chão da capela)
const SINO_PIVO_Y := 3.0
var _sino_pivo: Node3D = null
var _sino_tw: Tween = null

func _construir_sino(madeira: Material) -> void:
	var raiz := Node3D.new()
	raiz.name = "Sino"
	raiz.position = SINO_C
	add_child(raiz)
	var escura := _tex("lambri", Color(0.2, 0.15, 0.1), 0.6)
	var ferro := _ferro(Color(0.18, 0.17, 0.16), 0.5)
	# pés (com colisão fina), sapatas, escoras e mãos-francesas
	for lado in [-1.0, 1.0]:
		_caixa(raiz, Vector3(lado * 0.85, 1.6, 0), Vector3(0.16, 3.2, 0.16), madeira, true)
		_caixa(raiz, Vector3(lado * 0.85, 0.06, 0), Vector3(0.3, 0.12, 0.7), escura)
		for fz in [-1.0, 1.0]:
			var esc := _caixa(raiz, Vector3(lado * 0.85, 0.45, fz * 0.22), Vector3(0.1, 0.9, 0.1), escura)
			esc.rotation.x = fz * 0.5
		var mao := _caixa(raiz, Vector3(lado * 0.66, 2.95, 0), Vector3(0.1, 0.5, 0.1), escura)
		mao.rotation.z = lado * 0.75
	_caixa(raiz, Vector3(0, 3.25, 0), Vector3(2.0, 0.18, 0.2), madeira)
	# eixo de ferro e o pivô que balança
	var eixo := _cilindro(raiz, Vector3(0, SINO_PIVO_Y, 0), 0.035, 0.035, 1.75, ferro, 8)
	eixo.rotation.z = PI / 2.0
	_sino_pivo = Node3D.new()
	_sino_pivo.position = Vector3(0, SINO_PIVO_Y, 0)
	raiz.add_child(_sino_pivo)
	# cabeçote de madeira (o braço para +z segura a corda)
	_caixa(_sino_pivo, Vector3(0, 0.02, 0), Vector3(0.7, 0.16, 0.22), escura)
	_caixa(_sino_pivo, Vector3(0, 0.02, 0.3), Vector3(0.1, 0.1, 0.5), escura)
	for lado in [-1.0, 1.0]:
		_caixa(_sino_pivo, Vector3(lado * 0.12, -0.1, 0), Vector3(0.04, 0.2, 0.18), ferro)   # alças de ferro
	var corpo := MeshInstance3D.new()
	corpo.mesh = _malha_sino()
	var mb := StandardMaterial3D.new()
	mb.albedo_color = Color(0.42, 0.3, 0.13)
	mb.metallic = 0.85
	mb.roughness = 0.42
	mb.cull_mode = BaseMaterial3D.CULL_DISABLED
	corpo.material_override = mb
	corpo.position = Vector3(0, -0.06, 0)
	_sino_pivo.add_child(corpo)
	# badalo (fica dentro, aparece por baixo)
	_cilindro(_sino_pivo, Vector3(0, -0.5, 0), 0.015, 0.015, 0.7, ferro, 6)
	var bola := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.06
	sm.height = 0.12
	sm.radial_segments = 8
	sm.rings = 4
	bola.mesh = sm
	bola.material_override = ferro
	bola.position = Vector3(0, -0.85, 0)
	_sino_pivo.add_child(bola)
	# corda: desce da ponta do braço até a mão do jogador
	var corda := _cilindro(_sino_pivo, Vector3(0, -1.0, 0.52), 0.018, 0.018, 2.0, _cor(Color(0.45, 0.38, 0.26)), 6)
	corda.name = "Corda"
	_cilindro(_sino_pivo, Vector3(0, -2.05, 0.52), 0.03, 0.022, 0.16, _cor(Color(0.35, 0.18, 0.12)), 6)   # punho
	_interagivel(self, "sino", "Tocar o sino", SINO_C + Vector3(0, 1.2, 0.7), Vector3(1.6, 2.2, 1.4))

# Sino torneado (perfil girado em volta do eixo Y): coroa, ombro, cintura, boca aberta e lábio.
func _malha_sino() -> ArrayMesh:
	var perfil: Array = [Vector2(0.0, 0.0), Vector2(0.1, 0.0), Vector2(0.17, -0.03), Vector2(0.21, -0.1),
		Vector2(0.22, -0.22), Vector2(0.23, -0.38), Vector2(0.26, -0.55), Vector2(0.32, -0.7),
		Vector2(0.4, -0.8), Vector2(0.44, -0.86), Vector2(0.43, -0.88), Vector2(0.38, -0.86),
		Vector2(0.3, -0.76), Vector2(0.22, -0.56), Vector2(0.19, -0.3), Vector2(0.17, -0.1), Vector2(0.0, -0.06)]
	var lados := 20
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0)
	for k in range(perfil.size() - 1):
		var a: Vector2 = perfil[k]
		var b: Vector2 = perfil[k + 1]
		for j in range(lados):
			var t0: float = TAU * j / lados
			var t1: float = TAU * (j + 1) / lados
			var a0 := Vector3(cos(t0) * a.x, a.y, sin(t0) * a.x)
			var a1 := Vector3(cos(t1) * a.x, a.y, sin(t1) * a.x)
			var b0 := Vector3(cos(t0) * b.x, b.y, sin(t0) * b.x)
			var b1 := Vector3(cos(t1) * b.x, b.y, sin(t1) * b.x)
			st.add_vertex(a0); st.add_vertex(a1); st.add_vertex(b1)
			st.add_vertex(a0); st.add_vertex(b1); st.add_vertex(b0)
	st.generate_normals()
	return st.commit()

# Balanço amortecido em volta do eixo (um Tween só; mata o anterior).
func _balancar_sino(forca: float) -> void:
	if _sino_pivo == null or not is_instance_valid(_sino_pivo):
		return
	if _sino_tw and _sino_tw.is_valid():
		_sino_tw.kill()
	_sino_tw = create_tween()
	var ang: float = deg_to_rad(28.0) * forca
	var dur := 0.55
	for k in range(7):
		var lado := 1.0 if k % 2 == 0 else -1.0
		_sino_tw.tween_property(_sino_pivo, "rotation:x", lado * ang, dur).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		ang *= 0.62
		dur *= 0.94
	_sino_tw.tween_property(_sino_pivo, "rotation:x", 0.0, 0.4).set_trans(Tween.TRANS_SINE)

# ------------------------------------------------------------------------------
# ESPELHOS E LUZ (sala sul): modelo, giro suave e o feixe
# ------------------------------------------------------------------------------
const ESP_XS: Array[float] = [12.6, 15.0, 17.4]
const ESP_Z := -17.0
const ESP_Y := Y_SUBSOLO + 1.05                 # altura do centro do espelho (e do feixe)
const FEIXE_FONTE := Vector3(11.3, ESP_Y, ESP_Z)     # pedra com a luz, na parede oeste
const FEIXE_OLHO := Vector3(16.15, ESP_Y, -13.63)    # olho de vidro na frente da caixa de ferro
var _esp_tw: Dictionary = {}
var _feixes: Array = []          # 4 trechos: fonte->0, 0->1, 1->2, 2->olho
var _esp_brilho: Array = []      # mancha de luz no centro de cada espelho
var _feixe_mat_forte: StandardMaterial3D
var _feixe_mat_fraco: StandardMaterial3D
var _olho_mat: StandardMaterial3D
var _olho_luz: OmniLight3D

func _mat_feixe(energia: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_color = Color(0.75, 0.86, 1.0, energia)
	return m

# Cilindro fino de `a` até `b` (o feixe); um tubo de dentro forte e um halo largo fraco.
func _trecho_feixe(a: Vector3, b: Vector3) -> Node3D:
	var n := Node3D.new()
	add_child(n)
	n.position = (a + b) / 2.0
	var d: Vector3 = b - a
	var y_eixo := d.normalized()
	var x_eixo := y_eixo.cross(Vector3.UP if absf(y_eixo.y) < 0.9 else Vector3.RIGHT).normalized()
	n.basis = Basis(x_eixo, y_eixo, x_eixo.cross(y_eixo).normalized())
	for r in [0.011, 0.034]:
		var mi := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = r
		cm.bottom_radius = r
		cm.height = d.length()
		cm.radial_segments = 8
		cm.rings = 0
		mi.mesh = cm
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.set_meta("halo", r > 0.03)
		n.add_child(mi)
	return n

func _construir_espelhos(madeira: Material) -> void:
	var ferro := _ferro(Color(0.16, 0.15, 0.15), 0.5)
	var vidro := StandardMaterial3D.new()
	vidro.albedo_color = Color(0.62, 0.68, 0.72)
	vidro.metallic = 1.0
	vidro.roughness = 0.06
	vidro.emission_enabled = true
	vidro.emission = Color(0.55, 0.65, 0.8)
	vidro.emission_energy_multiplier = 0.08   # um reflexo fraco: no escuro o espelho não some
	_feixe_mat_forte = _mat_feixe(0.6)
	_feixe_mat_fraco = _mat_feixe(0.16)
	for i in range(3):
		var base := Node3D.new()
		base.position = Vector3(ESP_XS[i], Y_SUBSOLO, ESP_Z)
		add_child(base)
		_cilindro(base, Vector3(0, 0.05, 0), 0.3, 0.34, 0.1, ferro, 12)
		_cilindro(base, Vector3(0, 0.17, 0), 0.12, 0.2, 0.14, ferro, 10)
		_cilindro(base, Vector3(0, 0.32, 0), 0.04, 0.04, 0.2, ferro, 8)
		# parte que gira: forquilha + espelho com moldura
		var giro := Node3D.new()
		giro.name = "Espelho_%d" % i
		giro.position = Vector3(0, 0.42, 0)
		base.add_child(giro)
		_caixa(giro, Vector3(0, 0.0, 0), Vector3(1.1, 0.06, 0.08), ferro)
		for lado in [-1.0, 1.0]:
			_caixa(giro, Vector3(lado * 0.53, 0.62, 0), Vector3(0.05, 1.26, 0.07), ferro)
			var pino := _cilindro(giro, Vector3(lado * 0.5, ESP_Y - Y_SUBSOLO - 0.42, 0), 0.03, 0.03, 0.06, ferro, 8)
			pino.rotation.z = PI / 2.0
		var placa := Node3D.new()
		placa.position = Vector3(0, ESP_Y - Y_SUBSOLO - 0.42, 0)
		placa.rotation.x = deg_to_rad(-4.0)   # levemente inclinado, como espelho de pé
		giro.add_child(placa)
		var vm := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.84, 1.08, 0.02)
		vm.mesh = bm
		vm.material_override = vidro
		placa.add_child(vm)
		_caixa(placa, Vector3(0, 0, -0.025), Vector3(0.9, 1.14, 0.03), madeira)          # costas
		for b in [[Vector3(0, 0.57, 0), Vector3(0.96, 0.07, 0.06)], [Vector3(0, -0.57, 0), Vector3(0.96, 0.07, 0.06)],
				[Vector3(-0.46, 0, 0), Vector3(0.07, 1.2, 0.06)], [Vector3(0.46, 0, 0), Vector3(0.07, 1.2, 0.06)]]:
			_caixa(placa, b[0], b[1], madeira)
		# mancha de luz onde o feixe bate
		var mancha := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.05
		sm.height = 0.1
		sm.radial_segments = 10
		sm.rings = 5
		mancha.mesh = sm
		mancha.material_override = _feixe_mat_forte
		mancha.position = Vector3(0, ESP_Y - Y_SUBSOLO - 0.42, 0)
		mancha.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mancha.visible = false
		giro.add_child(mancha)
		_esp_brilho.append(mancha)
		_espelhos.append(giro)
		_interagivel(self, "espelho_%d" % i, "Girar o espelho", Vector3(ESP_XS[i], Y_SUBSOLO + 1.0, -16.3), Vector3(1.3, 1.8, 1.0))
	# a fonte: pedra redonda na parede oeste com um cristal aceso
	var pedra := _tex("pedra", Color(0.45, 0.45, 0.42), 0.8)
	var fonte := _cilindro(self, FEIXE_FONTE + Vector3(-0.02, 0, 0), 0.26, 0.26, 0.08, pedra, 14)
	fonte.rotation.z = PI / 2.0
	var cristal := MeshInstance3D.new()
	var cs := SphereMesh.new()
	cs.radius = 0.07
	cs.height = 0.14
	cs.radial_segments = 8
	cs.rings = 4
	cristal.mesh = cs
	cristal.material_override = _cor(Color(0.7, 0.85, 1.0), 4.0)
	cristal.position = FEIXE_FONTE + Vector3(0.06, 0, 0)
	add_child(cristal)
	var luz_fonte := OmniLight3D.new()
	luz_fonte.light_color = Color(0.7, 0.82, 1.0)
	luz_fonte.light_energy = 0.6
	luz_fonte.omni_range = 2.2
	luz_fonte.shadow_enabled = false
	luz_fonte.position = FEIXE_FONTE + Vector3(0.3, 0, 0)
	add_child(luz_fonte)
	# trechos do feixe
	var pts: Array = [FEIXE_FONTE + Vector3(0.1, 0, 0)]
	for i in range(3):
		pts.append(Vector3(ESP_XS[i], ESP_Y, ESP_Z))
	pts.append(FEIXE_OLHO)
	for k in range(4):
		_feixes.append(_trecho_feixe(pts[k], pts[k + 1]))
	_feixe_alcance(0)

func _feixe_alcance(alcance: int) -> void:
	for k in range(_feixes.size()):
		var n: Node3D = _feixes[k]
		# o 1º trecho (fonte -> espelho 0) sempre aparece: fraco enquanto o espelho 0 está errado
		n.visible = k == 0 or alcance >= k
		var forte: bool = alcance >= k + 1 or (k == 3 and alcance >= 3)
		for mi in n.get_children():
			var halo: bool = mi.get_meta("halo", false)
			mi.material_override = (_feixe_mat_forte if forte else _feixe_mat_fraco) if not halo else (_feixe_mat_fraco if forte else null)
			mi.visible = not halo or forte
	for i in range(_esp_brilho.size()):
		(_esp_brilho[i] as MeshInstance3D).visible = alcance >= i
		(_esp_brilho[i] as MeshInstance3D).material_override = _feixe_mat_forte if alcance > i else _feixe_mat_fraco
	if _olho_mat:
		_olho_mat.emission_energy_multiplier = 4.0 if alcance >= 3 else 0.15
	if _olho_luz:
		_olho_luz.visible = alcance >= 3

# Pose "certa" de cada espelho (o vidro, +z local, de frente para o feixe): o 0 e o 1 viram o vidro para o
# feixe (oeste) e para a entrada (norte), dá pra ver o feixe bater; o 2 reflete de verdade para o olho da caixa.
# O que aparece é a pose certa + (valor - certo) * 45 graus: no ângulo certo o espelho sempre "faz sentido".
const ESP_POSE: Array[float] = [-150.0, -150.0, -55.0]
func _girar_espelho(q: int, valor: int, animar: bool = true) -> void:
	var g: Node3D = _espelhos[q]
	var certos: Array = _h.dados.get("espelhos", [0, 0, 0]) if _h else [0, 0, 0]
	var certo: int = int(certos[q]) if q < certos.size() else 0
	var alvo: float = deg_to_rad(ESP_POSE[q] + (valor - certo) * 45.0)
	var delta: float = wrapf(alvo - g.rotation.y, -PI, PI)
	var tw_velho: Tween = _esp_tw.get(q)
	if tw_velho and tw_velho.is_valid():
		tw_velho.kill()
	if not _pronto or not animar:
		g.rotation.y = alvo
		return
	var tw := create_tween()
	tw.tween_property(g, "rotation:y", g.rotation.y + delta, 0.7).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_esp_tw[q] = tw
	_efeito("disco", g.global_position + Vector3(0, 0.6, 0), 0.0)

var _sino_gen: int = 0
func _tocar_sino() -> void:
	if not _pronto or _h == null:
		return
	_sino_gen += 1
	var meu: int = _sino_gen
	var ordem: Array = _h.dados.get("ordem_retratos", [0, 1, 2, 3])
	var boca := SINO_C + Vector3(0, SINO_PIVO_Y - 0.6, 0)
	_balancar_sino(1.0)
	_efeito("sino", boca, 6.0)
	# a sequência: o mesmo sino em quatro notas (a mesma nota do tubo do órgão, uma oitava acima)
	for k in range(ordem.size()):
		await get_tree().create_timer(1.6 + k * 1.1).timeout
		if not is_inside_tree() or meu != _sino_gen:
			return
		_balancar_sino(0.45)
		_efeito("sino_nota_%d" % int(ordem[k]), boca, 4.0)

# ==============================================================================
# AJUDANTES
# ==============================================================================

func _cor(c: Color, emissivo: float = 0.0, rugoso: float = 0.9) -> StandardMaterial3D:
	var key := "%s_%s" % [c.to_html(), emissivo]
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rugoso
	if emissivo > 0.0:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = emissivo
	_mats[key] = m
	return m

# Ferro enferrujado (textura CC0 de assets/texturas; sem arquivo vira cor lisa)
func _ferro(c: Color, rugoso: float = 0.5) -> StandardMaterial3D:
	var key := "ferro_%s" % c.to_html()
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.roughness = rugoso
	m.albedo_color = c
	if Texturas.aplicar(m, "ferro", 1.0):
		m.albedo_color = c * 2.2
	_mats[key] = m
	return m

# Madeira e pedra com textura (CC0); sem arquivo vira cor lisa
func _tex(tipo: String, c: Color, escala: float = 1.0) -> StandardMaterial3D:
	var key := "%s_%s_%s" % [tipo, c.to_html(), escala]
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.roughness = 0.9
	m.albedo_color = c * 0.6
	if Texturas.aplicar(m, tipo, escala):
		m.albedo_color = c
	_mats[key] = m
	return m

# Rebites numa face (uma malha só): borda de um retângulo largura x altura.
# `normal` aponta para fora da face; a face fica em `centro`.
func _rebites(centro: Vector3, largura: float, altura: float, normal: Vector3, mat: Material, passo: float = 0.22) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var lado := Vector3(-normal.z, 0, normal.x)   # horizontal, ao longo da face
	var bm := BoxMesh.new()
	bm.size = Vector3(0.035, 0.035, 0.035)
	var pontos: Array[Vector3] = []
	var nx: int = maxi(1, int(largura / passo))
	for i in range(nx + 1):
		var t: float = -largura / 2.0 + largura * float(i) / nx
		pontos.append(lado * t + Vector3(0, altura / 2.0, 0))
		pontos.append(lado * t - Vector3(0, altura / 2.0, 0))
	var ny: int = maxi(1, int(altura / passo))
	for j in range(1, ny):
		var u: float = -altura / 2.0 + altura * float(j) / ny
		pontos.append(lado * (largura / 2.0) + Vector3(0, u, 0))
		pontos.append(-lado * (largura / 2.0) + Vector3(0, u, 0))
	for p in pontos:
		st.append_from(bm, 0, Transform3D(Basis(), centro + p + normal * 0.012))
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	add_child(mi)

func _caixa(pai: Node, pos: Vector3, tam: Vector3, mat: Material, colisao: bool = false) -> Node3D:
	var n: Node3D
	if colisao:
		var corpo := StaticBody3D.new()
		corpo.collision_layer = 1
		corpo.collision_mask = 0
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = tam
		cs.shape = sh
		corpo.add_child(cs)
		n = corpo
	else:
		n = Node3D.new()
	n.position = pos
	pai.add_child(n)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = tam
	mi.mesh = bm
	mi.material_override = mat
	n.add_child(mi)
	return n

func _rotulo(pai: Node, texto: String, pos: Vector3, giro_y: float, tamanho: int = 48, cor: Color = Color(0.9, 0.85, 0.7)) -> Label3D:
	var l := Label3D.new()
	l.text = texto
	l.font_size = tamanho
	l.pixel_size = 0.004
	l.modulate = cor
	l.outline_size = 8
	l.outline_modulate = Color(0, 0, 0)
	l.position = pos
	l.rotation.y = giro_y
	l.shaded = false
	pai.add_child(l)
	return l

func _interagivel(pai: Node, id: String, prompt: String, pos: Vector3, area: Vector3) -> Node3D:
	var n := Node3D.new()
	n.set_script(Interagivel)
	n.set("id", id)
	n.set("prompt_text", prompt)
	n.set("area_size", area)
	n.position = pos
	pai.add_child(n)
	return n

# Sons de efeito (audio/efeitos, síntese própria). Só tocam depois da sincronização
# inicial (quem entra no meio da partida não ouve todos os puzzles de uma vez).
var _pronto := false
const EFEITOS := {
	"vela_acende": preload("res://audio/efeitos/vela_acende.ogg"),
	"vela_apaga": preload("res://audio/efeitos/vela_apaga.ogg"),
	"retrato": preload("res://audio/efeitos/retrato.ogg"),
	"nota_0": preload("res://audio/efeitos/nota_0.ogg"),
	"nota_1": preload("res://audio/efeitos/nota_1.ogg"),
	"nota_2": preload("res://audio/efeitos/nota_2.ogg"),
	"nota_3": preload("res://audio/efeitos/nota_3.ogg"),
	"sino": preload("res://audio/efeitos/sino.ogg"),
	"sino_nota_0": preload("res://audio/efeitos/sino_nota_0.ogg"),
	"sino_nota_1": preload("res://audio/efeitos/sino_nota_1.ogg"),
	"sino_nota_2": preload("res://audio/efeitos/sino_nota_2.ogg"),
	"sino_nota_3": preload("res://audio/efeitos/sino_nota_3.ogg"),
	"disco": preload("res://audio/efeitos/disco.ogg"),
	"erro": preload("res://audio/efeitos/erro.ogg"),
	"pentagrama": preload("res://audio/efeitos/pentagrama.ogg"),
}

func _efeito(nome: String, pos: Vector3, vol: float = 0.0) -> void:
	if not _pronto or not EFEITOS.has(nome):
		return
	var p := AudioStreamPlayer3D.new()
	p.stream = EFEITOS[nome]
	p.unit_size = 8.0
	p.volume_db = vol
	p.pitch_scale = randf_range(0.95, 1.05)
	add_child(p)
	p.global_position = pos
	p.finished.connect(p.queue_free)
	p.play()

func _som(nome: String, pos: Vector3, vol: float = 0.0) -> void:
	var p := AudioStreamPlayer3D.new()
	p.stream = SoundBank.get_sound(nome)
	p.unit_size = 10.0
	p.volume_db = vol
	add_child(p)
	p.global_position = pos
	p.finished.connect(p.queue_free)
	p.play()

# ------------------------------------------------------------------------------
# NAVEGAÇÃO DO PADRE SEM TRAVAR (rodada 10)
# Ler a geometria do mapa (parse) custa ~1,4 s e roda na linha principal: era a travada que o Mateus
# sentiu ao descer a escada (1,6 s depois de abrir a grade). Agora a leitura é feita UMA vez, no começo
# da partida (network_manager._ensure_navmesh chama preparar_nav), sem as grades; as grades fechadas
# entram como "obstrução projetada". Abrir uma grade só refaz o cálculo, em outra thread.
var _nav_fonte: NavigationMeshSourceGeometryData3D = null
var _nav_assando := false
var _nav_de_novo := false

# [nó, chave do estado que abre, retângulo XZ no mundo, y do chão]
func _portas_nav() -> Array:
	var r: Array = []
	if _porta_subsolo:
		r.append([_porta_subsolo, "porta_subsolo_aberta", Rect2(7.5, -12.6, 2.5, 0.4), -1.0])
	if _porta_cripta:
		var c: Vector3 = Vector3(-18.0, 0.0, -21.0) + Casas.d("cripta")
		r.append([_porta_cripta, "porta_cripta_aberta", Rect2(c.x - 1.05, c.z - 0.2, 2.1, 0.4), -0.5])
	# (a porta da cela do 2º subsolo nunca entrou na malha: fina demais; tests/subsolo2.gd conta com isso)
	return r

func _aberta(chave: String) -> bool:
	return _h != null and _h.estado.get(chave) == true

func preparar_nav(regiao: NavigationRegion3D) -> void:
	var t0: int = Time.get_ticks_msec()
	var tirados: Array = []
	for p in _portas_nav():
		var n: Node = p[0]
		if n.is_inside_tree():
			tirados.append([n, n.get_parent(), n.get_index()])
			n.get_parent().remove_child(n)
	_nav_fonte = NavigationMeshSourceGeometryData3D.new()
	NavigationServer3D.parse_source_geometry_data(regiao.navigation_mesh, _nav_fonte, regiao)
	for t in tirados:
		(t[1] as Node).add_child(t[0])
		(t[1] as Node).move_child(t[0], t[2])
	var nm: NavigationMesh = regiao.navigation_mesh.duplicate()
	NavigationServer3D.bake_from_source_geometry_data(nm, _fonte_com_portas())
	regiao.navigation_mesh = nm
	print("[NAV] Malha do padre: %d polígonos (%d ms; geometria guardada para abrir as grades sem travar)." % [nm.get_polygon_count(), Time.get_ticks_msec() - t0])

func _fonte_com_portas() -> NavigationMeshSourceGeometryData3D:
	var d := NavigationMeshSourceGeometryData3D.new()
	d.merge(_nav_fonte)
	for p in _portas_nav():
		if _aberta(p[1]):
			continue
		var r: Rect2 = p[2]
		var pts := PackedVector3Array([Vector3(r.position.x, 0, r.position.y), Vector3(r.end.x, 0, r.position.y),
			Vector3(r.end.x, 0, r.end.y), Vector3(r.position.x, 0, r.end.y)])
		d.add_projected_obstruction(pts, p[3], 5.0, false)
	return d

func _rebake() -> void:
	if not multiplayer.is_server():
		return
	var regiao: NavigationRegion3D = _mapa.get("_region") as NavigationRegion3D
	if regiao == null:
		return
	if _nav_fonte == null:
		regiao.bake_navigation_mesh(true)
		return
	if _nav_assando:
		_nav_de_novo = true
		return
	_nav_assando = true
	var nm: NavigationMesh = regiao.navigation_mesh.duplicate()
	NavigationServer3D.bake_from_source_geometry_data_async(nm, _fonte_com_portas(), func(): _nav_pronta.call_deferred(regiao, nm))

func _nav_pronta(regiao: NavigationRegion3D, nm: NavigationMesh) -> void:
	_nav_assando = false
	if is_instance_valid(regiao):
		regiao.navigation_mesh = nm
	if _nav_de_novo:
		_nav_de_novo = false
		_rebake()

# ==============================================================================
# 1) VELAS DO ALTAR
# ==============================================================================

func _construir_velas() -> void:
	var xs: Array[float] = [-1.6, -0.8, 0.0, 0.8, 1.6]
	for i in range(5):
		var pos := Vector3(xs[i], 0.2, -42.4)
		# castiçal de latão (prato + haste) e um anel da cor da vela
		var latao := _cor(Color(0.55, 0.42, 0.2), 0.0, 0.4)
		var base := Node3D.new()
		base.name = "VelaBase%d" % i
		base.position = pos
		add_child(base)
		_cilindro(base, Vector3(0, 0.015, 0), 0.11, 0.1, 0.03, latao)
		_cilindro(base, Vector3(0, 0.055, 0), 0.025, 0.035, 0.06, latao)
		_cilindro(base, Vector3(0, 0.095, 0), 0.07, 0.07, 0.02, latao)
		_cilindro(base, Vector3(0, 0.06, 0), 0.042, 0.042, 0.025, _cor(COR_VELAS[i] * 0.6, 0.4))
		var cera := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.05
		cm.bottom_radius = 0.06
		cm.height = 0.45
		cera.mesh = cm
		cera.material_override = _cor(COR_VELAS[i] * 0.8)
		cera.position = pos + Vector3(0, 0.1 + 0.225, 0)
		add_child(cera)
		# cera escorrida
		for k in range(2):
			_caixa(self, pos + Vector3(0.055 - k * 0.11, 0.36 + k * 0.08, 0.0), Vector3(0.02, 0.12, 0.02), _cor(COR_VELAS[i] * 0.85))
		var chama := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.06
		sm.height = 0.16
		chama.mesh = sm
		chama.material_override = _cor(COR_VELAS[i], 4.0)
		chama.position = pos + Vector3(0, 0.1 + 0.45 + 0.08, 0)
		chama.visible = false
		add_child(chama)
		var luz := OmniLight3D.new()
		luz.light_color = COR_VELAS[i]
		luz.light_energy = 1.2
		luz.omni_range = 5.0
		luz.position = chama.position
		luz.visible = false
		add_child(luz)
		var inter := _interagivel(self, "vela_%d" % i, "Acender a vela %s" % NOMES_VELAS[i],
			pos + Vector3(0, 0.6, 0.3), Vector3(0.74, 1.5, 1.2))
		_velas.append({"chama": chama, "luz": luz, "inter": inter})

func _vela_visual(i: int, aceso: bool) -> void:
	var v: Dictionary = _velas[i]
	v["chama"].visible = aceso
	v["luz"].visible = aceso
	v["inter"].set("enabled", not aceso)

# ==============================================================================
# 2) PORTAS: SUBSOLO E CRIPTA
# ==============================================================================

func _construir_porta_subsolo() -> void:
	# Grade de ferro no topo da escadaria (leste da capela). A chave abre; depois é só descer a pé.
	var predios: Node = _mapa.get("_buildings")
	if predios == null:
		return
	var ferro := _ferro(Color(0.13, 0.13, 0.15), 0.5)
	var x0: float = 7.5
	var z0: float = -12.4
	var larg: float = 2.5
	var raiz := StaticBody3D.new()
	raiz.name = "GradeSubsolo"
	raiz.collision_layer = 1
	raiz.collision_mask = 0
	raiz.position = Vector3(x0, 1.75, z0)  # dobradiça na borda oeste
	predios.add_child(raiz)
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(larg, 3.5, 0.3)
	cs.shape = sh
	cs.position = Vector3(larg / 2.0, 0, 0)
	raiz.add_child(cs)
	for i in range(8):
		_caixa(raiz, Vector3(0.1 + i * 0.33, 0, 0), Vector3(0.07, 3.5, 0.07), ferro)
		_cilindro(raiz, Vector3(0.1 + i * 0.33, 1.85, 0), 0.07, 0.0, 0.22, ferro, 4)   # lança
	for y in [-1.2, 0.0, 1.2]:
		_caixa(raiz, Vector3(larg / 2.0, y, 0), Vector3(larg, 0.09, 0.09), ferro)
	_cadeado(raiz, Vector3(larg - 0.2, 0.0, 0.1))
	_porta_subsolo = raiz
	_interagivel(raiz, "porta_subsolo", "Abrir a grade do subsolo", Vector3(larg / 2.0, -0.4, 1.0), Vector3(2.6, 2.8, 1.6))

func _construir_cripta() -> void:
	var predios: Node = _mapa.get("_buildings")
	if predios == null:
		return
	var DR: Vector3 = Casas.d("cripta")
	# Grade de ferro na entrada (vão de x -19 a -17, z -21)
	var grade := StaticBody3D.new()
	grade.name = "PortaCripta"
	grade.collision_layer = 1
	grade.collision_mask = 0
	grade.position = Vector3(-18.0, 1.75, -21.0) + DR
	predios.add_child(grade)
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(2.05, 3.5, 0.3)
	cs.shape = sh
	grade.add_child(cs)
	var ferro := _ferro(Color(0.12, 0.12, 0.14), 0.5)
	for i in range(7):
		_caixa(grade, Vector3(-0.9 + i * 0.3, 0, 0), Vector3(0.07, 3.5, 0.07), ferro)
	_cadeado(grade, Vector3(0.45, 0.0, 0.1))
	for y in [-1.2, 0.0, 1.2]:
		_caixa(grade, Vector3(0, y, 0), Vector3(2.05, 0.09, 0.09), ferro)
	_porta_cripta = grade
	_interagivel(grade, "porta_cripta", "Abrir a grade da cripta", Vector3(0, -0.4, 0.9), Vector3(2.4, 2.8, 1.6))

	# Sarcófago onde fica o primeiro pertence (reboco gasto: a textura "pedra" é lisa demais de perto)
	var pedra := _tex("reboco_interno", Color(0.5, 0.5, 0.53), 0.8)
	_caixa(predios, Vector3(-18.0, 0.4, -25.5) + DR, Vector3(2.2, 0.8, 1.0), pedra, true)
	_caixa(predios, Vector3(-18.0, 0.85, -25.5) + DR, Vector3(2.4, 0.1, 1.2), pedra, false)
	_caixa(predios, Vector3(-18.0, 0.06, -25.5) + DR, Vector3(2.35, 0.12, 1.15), pedra, false)            # rodapé
	_caixa(predios, Vector3(-18.0, 0.915, -25.5) + DR, Vector3(1.4, 0.03, 0.12), pedra, false)            # cruz em relevo
	_caixa(predios, Vector3(-18.35, 0.915, -25.5) + DR, Vector3(0.12, 0.03, 0.6), pedra, false)

func _abrir_porta_subsolo() -> void:
	if _porta_subsolo == null:
		return
	_som("rangido", _porta_subsolo.global_position, 4.0)
	for c in _porta_subsolo.get_children():
		if c.is_in_group("interactables"):
			c.set("enabled", false)
	# A grade gira na dobradiça e encosta na parede da vala
	var tw := create_tween()
	tw.tween_property(_porta_subsolo, "rotation:y", deg_to_rad(90.0), 1.6).set_trans(Tween.TRANS_SINE)
	tw.finished.connect(_rebake)
	# Luz fraca lá embaixo
	if get_node_or_null("LuzEscada") == null:
		var lux := OmniLight3D.new()
		lux.name = "LuzEscada"
		lux.light_color = Color(1.0, 0.7, 0.4)
		lux.light_energy = 0.8
		lux.omni_range = 6.0
		lux.position = Vector3(8.8, -2.0, -23.5)
		add_child(lux)

func _abrir_porta_cripta() -> void:
	if _porta_cripta == null:
		return
	_som("rangido", _porta_cripta.global_position, 4.0)
	var tw := create_tween()
	tw.tween_property(_porta_cripta, "position:x", _porta_cripta.position.x - 2.3, 1.6).set_trans(Tween.TRANS_SINE)
	tw.finished.connect(_rebake)
	for c in _porta_cripta.get_children():
		if c.is_in_group("interactables"):
			c.set("enabled", false)

# ==============================================================================
# 3) COFRE DO COVEIRO (casa do coveiro, parede sul)
# ==============================================================================

func _construir_cofre_coveiro() -> void:
	var predios: Node = _mapa.get("_buildings")
	var DC: Vector3 = Casas.d("coveiro")
	var ferro := _ferro(Color(0.16, 0.17, 0.2), 0.45)
	var corpo := _caixa(predios, Vector3(-18.0, 0.6, 18.4) + DC, Vector3(2.3, 1.2, 0.7), ferro, true)
	corpo.name = "CofreCoveiro"
	_rebites(Vector3(-18.0, 0.6, 18.05) + DC, 2.2, 1.1, Vector3(0, 0, -1), _ferro(Color(0.2, 0.2, 0.22), 0.4))
	_caixa(self, Vector3(-18.0, 1.22, 18.4) + DC, Vector3(2.36, 0.05, 0.76), ferro)    # tampo
	for px in [-19.0, -17.0]:
		_caixa(self, Vector3(px, 0.6, 18.04) + DC, Vector3(0.06, 0.3, 0.04), ferro)     # dobradiças
	_cofre_led = _luz_indicador(self, Vector3(-17.05, 1.0, 18.02) + DC)
	for i in range(6):
		_disco(self, "cofre_d%d" % i, Vector3(-17.35 - i * 0.26, 0.7, 18.03) + DC, PI, "Girar o disco", 0.23)
	_botao_ok(self, "cofre_ok", Vector3(-18.9, 0.7, 18.03) + DC, PI)
	_tentativas["cofre"] = _rotulo(self, "Tentativas: 2", Vector3(-18.0, 1.02, 18.0) + DC, PI, 30, Color(0.7, 0.9, 0.7))

func _cilindro(pai: Node, pos: Vector3, r0: float, r1: float, alt: float, mat: Material, lados: int = 10) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.bottom_radius = r0
	cm.top_radius = r1
	cm.height = alt
	cm.radial_segments = lados
	cm.rings = 0
	mi.mesh = cm
	mi.material_override = mat
	mi.position = pos
	pai.add_child(mi)
	return mi

# Cadeado de latão: corpo + alça (meio anel)
func _cadeado(pai: Node, pos: Vector3) -> void:
	var latao := _cor(Color(0.5, 0.4, 0.15), 0.0, 0.3)
	_caixa(pai, pos, Vector3(0.16, 0.16, 0.07), latao)
	var alca := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.045
	tm.outer_radius = 0.065
	tm.rings = 8
	tm.ring_segments = 4
	alca.mesh = tm
	alca.material_override = _ferro(Color(0.25, 0.25, 0.27), 0.4)
	alca.position = pos + Vector3(0, 0.1, 0)
	alca.rotation.x = PI / 2.0
	pai.add_child(alca)
	_caixa(pai, pos + Vector3(0, -0.02, 0.037), Vector3(0.02, 0.05, 0.005), _cor(Color(0.02, 0.02, 0.02)))   # buraco da chave

func _luz_indicador(pai: Node, pos: Vector3) -> MeshInstance3D:
	var led := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.04
	sm.height = 0.08
	led.mesh = sm
	led.material_override = _cor(Color(0.7, 0.05, 0.05), 2.0)
	led.position = pos
	pai.add_child(led)
	return led

# Um disco numerado que gira a cada E (0..9)
func _disco(pai: Node, id: String, pos: Vector3, giro_y: float, prompt: String, largura: float = 0.3) -> void:
	var normal := Vector3(sin(giro_y), 0, cos(giro_y))
	var giro := Node3D.new()
	giro.position = pos
	giro.rotation.y = giro_y
	pai.add_child(giro)
	var d := _cilindro(giro, Vector3.ZERO, largura / 2.0, largura / 2.0, 0.05, _ferro(Color(0.32, 0.32, 0.34), 0.35), 12)
	d.rotation.x = PI / 2.0
	var aro := _cilindro(giro, Vector3(0, 0, -0.01), largura / 2.0 + 0.02, largura / 2.0 + 0.02, 0.03, _cor(Color(0.4, 0.33, 0.15), 0.0, 0.3), 12)
	aro.rotation.x = PI / 2.0
	var rot := _rotulo(pai, "0", pos + normal * 0.035, giro_y, 56, Color(1.0, 0.9, 0.6))
	_digitos[id] = rot
	_interagivel(pai, id, prompt, pos + normal * 0.25, Vector3(largura + 0.04, largura + 0.1, 0.5))

# Botão de confirmar o código
func _botao_ok(pai: Node, id: String, pos: Vector3, giro_y: float) -> void:
	var normal := Vector3(sin(giro_y), 0, cos(giro_y))
	_caixa(pai, pos, Vector3(0.24, 0.24, 0.06), _cor(Color(0.1, 0.45, 0.15), 0.8, 0.4))
	_rotulo(pai, "OK", pos + normal * 0.035, giro_y, 44, Color(0.85, 1.0, 0.85))
	_interagivel(pai, id, "Confirmar o código", pos + normal * 0.25, Vector3(0.3, 0.34, 0.5))

func _atualizar_tentativas(prefixo: String) -> void:
	var l: Label3D = _tentativas.get(prefixo)
	if l == null or _h == null:
		return
	if _h.tem(prefixo + "_aberto"):
		l.text = "ABERTO"
		l.modulate = Color(0.4, 1.0, 0.4)
	elif _h.tem(prefixo + "_travado"):
		l.text = "TRAVADO"
		l.modulate = Color(1.0, 0.25, 0.2)
	else:
		l.text = "Tentativas: %d" % (_h.MAX_ERROS - int(_h.estado.get(prefixo + "_erros", 0)))
		l.modulate = Color(0.7, 0.9, 0.7)

# ==============================================================================
# 4) RETRATOS (subsolo, parede norte)
# ==============================================================================

func _construir_retratos() -> void:
	var madeira := _tex("lambri", Color(0.32, 0.24, 0.18), 0.5)
	var ouro := _cor(Color(0.42, 0.32, 0.12), 0.0, 0.4)
	for i in range(4):
		var x: float = 12.2 + i * 2.2
		_caixa(self, Vector3(x, -2.0, -27.7), Vector3(1.0, 1.3, 0.08), madeira)
		# moldura em relevo + filete dourado em volta da pintura
		for b in [[Vector3(0, 0.6, 0), Vector3(1.04, 0.1, 0.05)], [Vector3(0, -0.6, 0), Vector3(1.04, 0.1, 0.05)],
				[Vector3(-0.47, 0, 0), Vector3(0.1, 1.3, 0.05)], [Vector3(0.47, 0, 0), Vector3(0.1, 1.3, 0.05)]]:
			_caixa(self, Vector3(x, -2.0, -27.64) + b[0], b[1], madeira)
		for b in [[Vector3(0, 0.54, 0), Vector3(0.84, 0.025, 0.02)], [Vector3(0, -0.54, 0), Vector3(0.84, 0.025, 0.02)],
				[Vector3(-0.415, 0, 0), Vector3(0.025, 1.1, 0.02)], [Vector3(0.415, 0, 0), Vector3(0.025, 1.1, 0.02)]]:
			_caixa(self, Vector3(x, -2.0, -27.63) + b[0], b[1], ouro)
		var quad := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2(0.8, 1.05)
		quad.mesh = qm
		var m := StandardMaterial3D.new()
		m.albedo_texture = _textura_retrato(i)
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		# tocado: o rosto brilha avermelhado (emissão com a própria pintura), não um plano vermelho chapado
		m.emission_enabled = true
		m.emission = Color(0.9, 0.12, 0.08)
		m.emission_texture = m.albedo_texture
		m.emission_energy_multiplier = 0.0
		quad.material_override = m
		quad.position = Vector3(x, -2.0, -27.65)
		add_child(quad)
		var nome := _rotulo(self, VITIMAS[i], Vector3(x, -2.85, -27.66), 0.0, 40)
		_retratos.append({"mat": m, "nome": nome, "tubos": _tubos_orgao(x)})
		_interagivel(self, "retrato_%d" % i, "Tocar o retrato de %s" % VITIMAS[i],
			Vector3(x, -2.0, -27.0), Vector3(1.0, 1.5, 1.2))

# Tubos de órgão em volta de cada retrato (rodada 12): de cada lado da moldura, 3 tubos em escada que sobem
# do chão (o teto do salão fica em y -1,03, não cabe nada em cima). Uma malha por retrato (o material
# brilha quando o retrato toca a nota).
var _orgao_boca_mat: StandardMaterial3D = null
func _tubos_orgao(x: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.5, 0.48, 0.44)
	m.metallic = 0.8
	m.roughness = 0.38
	m.emission_enabled = true
	m.emission = Color(1.0, 0.55, 0.25)
	m.emission_energy_multiplier = 0.0
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var bocas := SurfaceTool.new()
	bocas.begin(Mesh.PRIMITIVE_TRIANGLES)
	var z := -27.5
	var tubos: Array = []   # [x, y de baixo, altura, raio]
	for lado in [-1.0, 1.0]:
		for k in range(3):
			tubos.append([x + lado * (0.62 + k * 0.13), Y_SUBSOLO + 0.32, 2.12 - k * 0.3, 0.06 - k * 0.006])
	for t in tubos:
		var cm := CylinderMesh.new()
		cm.top_radius = t[3]
		cm.bottom_radius = t[3]
		cm.height = t[2]
		cm.radial_segments = 10
		cm.rings = 0
		st.append_from(cm, 0, Transform3D(Basis(), Vector3(t[0], t[1] + t[2] / 2.0, z)))
		# pé cônico
		var pe := CylinderMesh.new()
		pe.top_radius = t[3]
		pe.bottom_radius = t[3] * 0.25
		pe.height = 0.16
		pe.radial_segments = 8
		pe.rings = 0
		st.append_from(pe, 0, Transform3D(Basis(), Vector3(t[0], t[1] - 0.08, z)))
		# boca do tubo (o corte escuro na frente)
		var bm := BoxMesh.new()
		bm.size = Vector3(t[3] * 1.1, t[3] * 1.3, 0.02)
		bocas.append_from(bm, 0, Transform3D(Basis(), Vector3(t[0], t[1] + 0.12, z + t[3] - 0.005)))
	# caixa de madeira no pé de cada grupo de tubos
	for lado in [-1.0, 1.0]:
		_caixa(self, Vector3(x + lado * 0.75, Y_SUBSOLO + 0.12, z), Vector3(0.44, 0.24, 0.24), _tex("lambri", Color(0.32, 0.24, 0.18), 0.5))
		# colisor alto: ninguém atravessa os tubos e nenhum armário-esconderijo nasce em cima deles
		var corpo := StaticBody3D.new()
		corpo.collision_layer = 1
		corpo.collision_mask = 0
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(0.46, 2.3, 0.28)
		cs.shape = bs
		corpo.add_child(cs)
		corpo.position = Vector3(x + lado * 0.75, Y_SUBSOLO + 1.15, z)
		add_child(corpo)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = m
	add_child(mi)
	if _orgao_boca_mat == null:
		_orgao_boca_mat = _cor(Color(0.03, 0.02, 0.02))
	var mb := MeshInstance3D.new()
	mb.mesh = bocas.commit()
	mb.material_override = _orgao_boca_mat
	add_child(mb)
	return m

# Os tubos acendem quando o retrato toca a nota e ficam com um brilho fraco enquanto ele estiver aceso.
var _orgao_tw: Dictionary = {}
func _pulsar_tubos(i: int, aceso: bool) -> void:
	var m: StandardMaterial3D = _retratos[i].get("tubos")
	if m == null:
		return
	var tw_velho: Tween = _orgao_tw.get(i)
	if tw_velho and tw_velho.is_valid():
		tw_velho.kill()
	if not aceso:
		m.emission_energy_multiplier = 0.0
		return
	var tw := create_tween()
	tw.tween_property(m, "emission_energy_multiplier", 1.6, 0.12)
	tw.tween_property(m, "emission_energy_multiplier", 0.25, 1.4)
	_orgao_tw[i] = tw

func _textura_retrato(i: int) -> ImageTexture:
	var larg := 48
	var alt := 64
	var img := Image.create(larg, alt, false, Image.FORMAT_RGBA8)
	var r := RandomNumberGenerator.new()
	r.seed = 777 + i
	var fundo := Color(0.30, 0.22, 0.14)
	var pele: Color = [Color(0.72, 0.55, 0.42), Color(0.55, 0.4, 0.3), Color(0.8, 0.65, 0.55), Color(0.65, 0.5, 0.38)][i]
	var cabelo: Color = [Color(0.12, 0.08, 0.06), Color(0.3, 0.3, 0.3), Color(0.5, 0.25, 0.1), Color(0.08, 0.06, 0.05)][i]
	var roupa: Color = [Color(0.25, 0.1, 0.12), Color(0.12, 0.15, 0.2), Color(0.18, 0.22, 0.14), Color(0.2, 0.17, 0.12)][i]
	for y in range(alt):
		for x in range(larg):
			var ruido: float = r.randf_range(-0.04, 0.04)
			var c := fundo
			# ombros
			if y > 44 and absf(x - 24.0) < (y - 38.0) * 1.6:
				c = roupa
			# pescoço
			if y > 36 and y <= 46 and absf(x - 24.0) < 5.0:
				c = pele * 0.9
			# cabeça (elipse)
			var dx: float = (x - 24.0) / 12.0
			var dy: float = (y - 24.0) / 15.0
			if dx * dx + dy * dy < 1.0:
				c = pele
				if dy < -0.35:
					c = cabelo
			elif dx * dx + dy * dy < 1.35 and dy < 0.0:
				c = cabelo
			img.set_pixel(x, y, Color(c.r + ruido, c.g + ruido, c.b + ruido, 1.0))
	# olhos escuros e boca
	for ex in [19, 28]:
		for ey in [23, 24]:
			for k in range(3):
				img.set_pixel(ex + k, ey, Color(0.05, 0.03, 0.03))
	for mx in range(21, 28):
		img.set_pixel(mx, 32, Color(0.35, 0.1, 0.1))
	return ImageTexture.create_from_image(img)

func _retrato_visual(i: int, aceso: bool) -> void:
	var m: StandardMaterial3D = _retratos[i]["mat"]
	m.emission_energy_multiplier = 0.8 if aceso else 0.0
	_pulsar_tubos(i, aceso)
	(_retratos[i]["nome"] as Label3D).modulate = Color(1.0, 0.3, 0.2) if aceso else Color(0.9, 0.85, 0.7)

# ==============================================================================
# 5) ALAVANCAS (subsolo, parede leste; duas pessoas ao mesmo tempo)
# ==============================================================================

func _construir_alavancas() -> void:
	var ferro := _ferro(Color(0.3, 0.28, 0.26), 0.5)
	var ids := ["alavanca_a", "alavanca_b"]
	var zs := [-27.0, -21.0]
	for k in range(2):
		_caixa(self, Vector3(19.68 + ALAV_DX, -2.5, zs[k]), Vector3(0.12, 0.9, 0.6), ferro)
		_rebites(Vector3(19.62 + ALAV_DX, -2.5, zs[k]), 0.48, 0.78, Vector3(-1, 0, 0), _ferro(Color(0.2, 0.2, 0.2), 0.4), 0.24)
		_caixa(self, Vector3(19.6 + ALAV_DX, -2.5, zs[k]), Vector3(0.04, 0.7, 0.08), _cor(Color(0.03, 0.03, 0.03)))   # fenda
		var pivo := Node3D.new()
		pivo.position = Vector3(19.55 + ALAV_DX, -2.5, zs[k])
		pivo.rotation.z = 0.7
		add_child(pivo)
		_caixa(pivo, Vector3(0, 0.3, 0), Vector3(0.07, 0.6, 0.07), _tex("madeira", Color(0.6, 0.45, 0.35), 0.4))
		_caixa(pivo, Vector3(0, 0.05, 0), Vector3(0.1, 0.1, 0.1), ferro)   # bucha
		var bola := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.09
		sm.height = 0.18
		bola.mesh = sm
		bola.material_override = _cor(Color(0.7, 0.1, 0.1), 0.6)
		bola.position = Vector3(0, 0.62, 0)
		pivo.add_child(bola)
		_alavancas[ids[k]] = pivo
		_interagivel(self, ids[k], "Puxar a alavanca", Vector3(19.3 + ALAV_DX, -2.4, zs[k]), Vector3(0.9, 1.1, 1.1))

# ---------------------------------------------------------------------------
# 2º SUBSOLO: painel de fusíveis (sala A) e porta da cela do fundo (sala D)
# ---------------------------------------------------------------------------
var _fus_pivos: Array = []
var _fus_leds: Array = []
var _porta_fundo: Node3D = null
var _led_painel: MeshInstance3D = null
var _fus_tweens: Dictionary = {}

func _construir_subsolo_fundo() -> void:
	var ferro := _ferro(Color(0.22, 0.23, 0.26), 0.5)
	# luzes (lampiões pendurados no teto, y -4)
	for lp in [Vector3(25, -5.4, -53), Vector3(7, -5.4, -56), Vector3(43, -5.4, -56), Vector3(25, -5.4, -64), Vector3(25, -5.4, -74), Vector3(26.7, -5.4, -49.3)]:   # o último ficava no meio da escada (altura dos degraus): agora no pé dela, de lado
		_lampiao(lp, 1.5, 12.0, -4.0)    # 0,75/9 m deixava a sala A (22 m) quase preta
	# painel de força na parede norte da sala A
	var base := Sub2.fus_pos(2)
	_caixa(self, Vector3(base.x, -5.7, -57.85), Vector3(6.4, 1.6, 0.2), ferro)
	_rebites(Vector3(base.x, -5.7, -57.74), 6.2, 1.4, Vector3(0, 0, 1), _ferro(Color(0.3, 0.3, 0.33), 0.4))
	_rotulo(self, "FORÇA", Vector3(base.x, -4.95, -57.72), 0.0, 36, Color(0.85, 0.8, 0.5))
	_led_painel = _luz_indicador(self, Vector3(base.x + 2.7, -4.95, -57.72))
	for i in range(5):
		var pos: Vector3 = Sub2.fus_pos(i)
		_caixa(self, Vector3(pos.x, pos.y, -57.75), Vector3(0.26, 0.5, 0.06), _cor(Color(0.05, 0.05, 0.06)))   # fenda
		var pivo := Node3D.new()
		pivo.position = Vector3(pos.x, pos.y, -57.65)
		pivo.rotation.x = 0.7      # desligado: para baixo
		add_child(pivo)
		_caixa(pivo, Vector3(0, 0.0, 0.0), Vector3(0.06, 0.06, 0.06), ferro)
		_caixa(pivo, Vector3(0, 0.17, 0.0), Vector3(0.05, 0.34, 0.05), _tex("madeira", Color(0.6, 0.45, 0.35), 0.4))
		var bola := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.06
		sm.height = 0.12
		bola.mesh = sm
		bola.material_override = _cor(Color(0.75, 0.12, 0.1), 0.5)
		bola.position = Vector3(0, 0.36, 0)
		pivo.add_child(bola)
		_fus_pivos.append(pivo)
		var led := _luz_indicador(self, Vector3(pos.x, pos.y + 0.55, -57.72))
		_fus_leds.append(led)
		_interagivel(self, "fus_%d" % i, "Mexer no interruptor", Vector3(pos.x, pos.y, -57.4), Vector3(0.8, 1.0, 0.9))
	# porta da cela (desce do teto até o chão; sobe quando a energia volta)
	_porta_fundo = _caixa(self, Sub2.PORTA_COFRE_POS, Vector3(2.1, 2.8, 0.18), _ferro(Color(0.2, 0.2, 0.22), 0.45), true)
	_rotulo(_porta_fundo, "SEM ENERGIA\nLigue os fusíveis\nna casa de força", Vector3(0, 0.3, 0.12), 0.0, 24, Color(0.9, 0.3, 0.25))

func _fusivel_visual(i: int, ligado: bool) -> void:
	if i < 0 or i >= _fus_pivos.size():
		return
	# um Tween só por alavanca (cliques rápidos não brigam pela mesma rotação)
	var velho: Tween = _fus_tweens.get(i)
	if velho and velho.is_valid():
		velho.kill()
	var tw := create_tween()
	_fus_tweens[i] = tw
	tw.tween_property(_fus_pivos[i], "rotation:x", -0.7 if ligado else 0.7, 0.2)
	(_fus_leds[i] as MeshInstance3D).material_override = _cor(Color(0.9, 0.7, 0.1), 2.5) if ligado else _cor(Color(0.2, 0.05, 0.05), 0.2)
	_efeito("disco", Sub2.fus_pos(i), -2.0)

func _abrir_porta_fundo() -> void:
	if _led_painel:
		_led_painel.material_override = _cor(Color(0.1, 0.9, 0.2), 2.5)
	if _porta_fundo:
		var tw := create_tween()
		tw.tween_property(_porta_fundo, "position:y", Sub2.PORTA_COFRE_POS.y + 3.0, 2.5)
	if _pronto:
		_som("pancada", Sub2.PORTA_COFRE_POS, 0.0)

var _alav_tw: Dictionary = {}

func _alavanca_visual(id: String, ligada: bool) -> void:
	var pivo: Node3D = _alavancas.get(id)
	if pivo == null:
		return
	if _alav_tw.has(id) and (_alav_tw[id] as Tween).is_valid():
		(_alav_tw[id] as Tween).kill()
	var tw := create_tween()
	_alav_tw[id] = tw
	tw.tween_property(pivo, "rotation:z", -0.7 if ligada else 0.7, 0.25)
	if ligada:
		_som("pancada", pivo.global_position, -6.0)

# ==============================================================================
# 6) CAIXA DE FERRO (subsolo, parede sul; 4 dígitos)
# ==============================================================================

func _construir_caixa_ferro() -> void:
	# Rodada 12: sem discos nem botão (o puzzle virou o dos espelhos). A caixa é um cofre com porta que abre
	# em `caixa_aberto`; o olho de vidro à direita acende quando o feixe chega.
	var ferro := _ferro(Color(0.14, 0.14, 0.16), 0.45)
	var zf: float = -20.9 + CAIXA_DZ   # frente da caixa
	_caixa(self, Vector3(15.0, Y_SUBSOLO + 0.65, -20.6 + CAIXA_DZ), Vector3(2.9, 1.3, 0.6), ferro, true)
	_rebites(Vector3(15.0, Y_SUBSOLO + 0.65, zf), 2.8, 1.2, Vector3(0, 0, -1), _ferro(Color(0.2, 0.2, 0.22), 0.4))
	_caixa(self, Vector3(15.0, Y_SUBSOLO + 1.33, -20.6 + CAIXA_DZ), Vector3(3.0, 0.06, 0.66), ferro)
	for cx in [13.65, 16.35]:
		_caixa(self, Vector3(cx, Y_SUBSOLO + 0.03, -20.6 + CAIXA_DZ), Vector3(0.2, 0.06, 0.66), ferro)   # sapatas
	# buraco escuro atrás da porta e a porta (dobradiça à esquerda de quem olha)
	_caixa(self, Vector3(14.9, Y_SUBSOLO + 0.62, zf - 0.006), Vector3(1.0, 0.82, 0.01), _cor(Color(0.02, 0.02, 0.02)))
	_caixa_porta = Node3D.new()
	_caixa_porta.position = Vector3(15.45, Y_SUBSOLO + 0.62, zf - 0.03)
	add_child(_caixa_porta)
	var porta_mat := _ferro(Color(0.2, 0.19, 0.19), 0.4)
	_caixa(_caixa_porta, Vector3(-0.55, 0, 0), Vector3(1.1, 0.9, 0.04), porta_mat)
	for y in [-0.3, 0.3]:
		_caixa(_caixa_porta, Vector3(-0.02, y, -0.01), Vector3(0.08, 0.14, 0.06), ferro)   # dobradiças
	var roda := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.1
	tm.outer_radius = 0.13
	tm.rings = 12
	tm.ring_segments = 6
	roda.mesh = tm
	roda.material_override = _cor(Color(0.45, 0.36, 0.16), 0.0, 0.35)
	roda.rotation.x = PI / 2.0
	roda.position = Vector3(-0.55, 0, -0.05)
	_caixa_porta.add_child(roda)
	for k in range(3):
		var raio := _caixa(_caixa_porta, Vector3(-0.55, 0, -0.05), Vector3(0.24, 0.02, 0.02), roda.material_override)
		raio.rotation.z = k * PI / 3.0
	# olho de vidro (recebe o feixe) com aro de latão
	var aro := _cilindro(self, FEIXE_OLHO + Vector3(0, 0, 0.02), 0.11, 0.11, 0.04, _cor(Color(0.45, 0.36, 0.16), 0.0, 0.35), 12)
	aro.rotation.x = PI / 2.0
	_olho_mat = StandardMaterial3D.new()
	_olho_mat.albedo_color = Color(0.5, 0.65, 0.9)
	_olho_mat.roughness = 0.1
	_olho_mat.emission_enabled = true
	_olho_mat.emission = Color(0.7, 0.85, 1.0)
	_olho_mat.emission_energy_multiplier = 0.15
	var olho := _cilindro(self, FEIXE_OLHO, 0.08, 0.08, 0.03, _olho_mat, 12)
	olho.rotation.x = PI / 2.0
	_olho_luz = OmniLight3D.new()
	_olho_luz.light_color = Color(0.7, 0.82, 1.0)
	_olho_luz.light_energy = 1.2
	_olho_luz.omni_range = 3.0
	_olho_luz.shadow_enabled = false
	_olho_luz.position = FEIXE_OLHO + Vector3(0, 0, -0.4)
	_olho_luz.visible = false
	add_child(_olho_luz)

var _caixa_porta: Node3D = null
var _caixa_porta_tw: Tween = null
func _abrir_caixa(animar: bool) -> void:
	if _caixa_porta == null:
		return
	var alvo: float = deg_to_rad(-105.0)   # a porta vai de x 15,45 para -x: ângulo negativo abre para fora
	if _caixa_porta_tw and _caixa_porta_tw.is_valid():
		_caixa_porta_tw.kill()
	if not animar:
		_caixa_porta.rotation.y = alvo
		return
	_caixa_porta_tw = create_tween()
	_caixa_porta_tw.tween_interval(0.6)
	_caixa_porta_tw.tween_property(_caixa_porta, "rotation:y", alvo, 1.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

# Armários do subsolo: guardam os pertences 2 e 3 e só abrem quando o puzzle é resolvido
var _armarios: Dictionary = {}

func _armario(nome: String, centro: Vector3, de_frente: Vector3) -> void:
	var raiz := Node3D.new()
	raiz.name = "Armario_" + nome
	raiz.position = centro
	raiz.rotation.y = atan2(de_frente.x, de_frente.z)  # +z local = frente do armário
	add_child(raiz)
	var m := _tex("lambri", Color(0.3, 0.22, 0.16), 0.6)
	_caixa(raiz, Vector3(0, 0, -0.32), Vector3(1.0, 1.9, 0.06), m, true)      # fundo
	_caixa(raiz, Vector3(-0.5, 0, 0), Vector3(0.06, 1.9, 0.7), m, true)       # lado
	_caixa(raiz, Vector3(0.5, 0, 0), Vector3(0.06, 1.9, 0.7), m, true)        # lado
	_caixa(raiz, Vector3(0, 0.95, 0), Vector3(1.06, 0.06, 0.7), m, true)      # topo
	_caixa(raiz, Vector3(0, -0.78, 0), Vector3(0.94, 0.05, 0.64), m, true)    # prateleira (o pertence fica nela; COM colisão: o item se assenta nela e não no chão, embaixo dela)
	var porta := Node3D.new()
	porta.position = Vector3(-0.5, 0, 0.36)   # dobradiça no lado esquerdo
	raiz.add_child(porta)
	_caixa(porta, Vector3(0.5, 0, 0), Vector3(0.98, 1.84, 0.05), _tex("lambri", Color(0.36, 0.27, 0.2), 0.6))
	for py in [0.45, -0.45]:
		_caixa(porta, Vector3(0.5, py, 0.03), Vector3(0.7, 0.7, 0.025), _tex("lambri", Color(0.3, 0.22, 0.16), 0.6))
	_caixa(porta, Vector3(0.85, 0, 0.05), Vector3(0.05, 0.14, 0.05), _cor(Color(0.55, 0.45, 0.15), 0.0, 0.3))
	_armarios[nome] = porta

func _abrir_armario(nome: String) -> void:
	var porta: Node3D = _armarios.get(nome)
	if porta == null:
		return
	_som("rangido", porta.global_position, 0.0)
	create_tween().tween_property(porta, "rotation:y", deg_to_rad(-110.0), 0.9).set_trans(Tween.TRANS_SINE)

func _construir_armarios() -> void:
	# Pertence 2 (retratos): armário na parede oeste, perto da corda. Pertence 3 (alavancas): parede leste.
	_armario("retratos", Vector3(10.65, Y_SUBSOLO + 0.95, -26.5), Vector3(1, 0, 0))
	_armario("alavancas", Vector3(19.45 + ALAV_DX, Y_SUBSOLO + 0.95, -24.0), Vector3(-1, 0, 0))

func _luz_subsolo() -> void:
	# Três lampiões pendurados no teto (luz sem sombra, barata): um no centro e
	# dois fracos perto dos retratos (norte) e das alavancas/armário (leste).
	# Não usar vela aqui: em cima as velas são puzzle e confundiria o jogador.
	_lampiao(Vector3(15.0, -1.25, -24.0), 1.8, 10.0)    # salão
	_lampiao(Vector3(15.5, -1.25, -26.6), 0.8, 5.0)    # retratos
	_lampiao(Vector3(15.0, -1.25, -16.5), 1.5, 8.0)    # sala sul (caixa de ferro)
	_lampiao(Vector3(24.5, -1.25, -24.0), 1.5, 9.0)    # sala leste
	_lampiao(Vector3(27.6, -1.25, -24.0), 0.8, 5.0)    # alavancas e armário
	_lampiao(Vector3(25.0, -1.25, -33.0), 1.4, 9.0)    # sala do pentagrama

func _lampiao(pos: Vector3, energia: float, alcance: float, teto_y: float = -0.6) -> void:
	var ferro := _cor(Color(0.1, 0.1, 0.11), 0.0, 0.6)
	var raiz := Node3D.new()
	raiz.position = pos
	add_child(raiz)
	var corrente: float = teto_y - (pos.y + 0.18)
	_caixa(raiz, Vector3(0, 0.18 + corrente / 2.0, 0), Vector3(0.03, corrente, 0.03), ferro)
	_caixa(raiz, Vector3(0, 0.16, 0), Vector3(0.22, 0.04, 0.22), ferro)   # tampa
	_caixa(raiz, Vector3(0, -0.16, 0), Vector3(0.22, 0.04, 0.22), ferro)  # base
	for c in [Vector2(-0.1, -0.1), Vector2(0.1, -0.1), Vector2(-0.1, 0.1), Vector2(0.1, 0.1)]:
		_caixa(raiz, Vector3(c.x, 0, c.y), Vector3(0.025, 0.3, 0.025), ferro)
	_caixa(raiz, Vector3(0, -0.02, 0), Vector3(0.09, 0.14, 0.09), _cor(Color(1.0, 0.62, 0.3), 2.5))  # chama
	var l := OmniLight3D.new()
	l.light_color = Color(0.95, 0.6, 0.38)
	l.light_energy = energia
	l.omni_range = alcance
	l.omni_attenuation = 1.2
	l.shadow_enabled = false
	raiz.add_child(l)

# ==============================================================================
# 7) PENTAGRAMA E DIÁRIO (subsolo, centro)
# ==============================================================================

func _construir_pentagrama() -> void:
	var quad := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(4.2, 4.2)
	quad.mesh = qm
	_pent_mat = StandardMaterial3D.new()
	_pent_mat.albedo_texture = _textura_pentagrama()
	_pent_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_pent_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_pent_mat.emission_enabled = true
	_pent_mat.emission = Color(0.8, 0.05, 0.05)
	_pent_mat.emission_energy_multiplier = 0.25
	quad.material_override = _pent_mat
	quad.rotation.x = -PI / 2.0
	quad.position = PENT_CENTRO + Vector3(0, 0.02, 0)
	add_child(quad)

	_pent_luz = OmniLight3D.new()
	_pent_luz.light_color = Color(0.9, 0.1, 0.1)
	_pent_luz.light_energy = 0.0
	_pent_luz.omni_range = 7.0
	_pent_luz.position = PENT_CENTRO + Vector3(0, 1.0, 0)
	add_child(_pent_luz)

	# As cinco pontas da estrela: cada uma é de uma vítima; o pertence dela é colocado ali, um por vez (E na ponta)
	var nomes := ["Marta", "Aurélio", "Clara", "Tomás", "Lia"]
	var pedra := _tex("pedra", Color(0.25, 0.22, 0.2), 1.0)
	for k in range(5):
		var ang: float = -PI / 2.0 + k * TAU / 5.0
		var p := PENT_CENTRO + Vector3(cos(ang) * 1.65, 0.0, sin(ang) * 1.65)
		_caixa(self, p + Vector3(0, 0.05, 0), Vector3(0.5, 0.1, 0.5), pedra, false)   # base de pedra
		_rotulo(self, nomes[k].to_upper(), p + Vector3(0, 0.9, 0), 0.0, 22, Color(0.9, 0.75, 0.6)).billboard = BaseMaterial3D.BILLBOARD_ENABLED
		var modelo: Node3D = ItemModelos.construir("pertence_%d" % (k + 1), Color(0.95, 0.8, 0.35))
		modelo.scale = Vector3.ONE * 1.25
		modelo.position = p + Vector3(0, 0.1, 0)
		modelo.visible = false
		add_child(modelo)
		_pent_marcas.append(modelo)
		_interagivel(self, "pent_%d" % k, "Colocar o pertence de %s" % nomes[k], p + Vector3(0, 0.45, 0), Vector3(0.9, 1.0, 0.9))

	# O ponto único antigo ("colocar todos de uma vez") fica desligado: agora é um pertence por ponta (pent_0..4)
	_pent_inter = _interagivel(self, "pentagrama", "Colocar os pertences no pentagrama",
		PENT_CENTRO + Vector3(0, 0.5, 0), Vector3(3.4, 1.4, 3.4))
	_pent_inter.set("enabled", false)

	# Diário do padre (só aparece quando o pentagrama está completo)
	_diario = Node3D.new()
	_diario.position = PENT_CENTRO + Vector3(0, 0.05, 0)
	_diario.visible = false
	add_child(_diario)
	_caixa(_diario, Vector3.ZERO, Vector3(0.38, 0.07, 0.28), _cor(Color(0.18, 0.06, 0.05), 0.2))
	_caixa(_diario, Vector3(0.01, 0.0, 0), Vector3(0.37, 0.056, 0.27), _cor(Color(0.55, 0.5, 0.38)))       # páginas
	var dourado := _cor(Color(0.8, 0.62, 0.25), 0.6)
	_caixa(_diario, Vector3(0, 0.037, 0.03), Vector3(0.02, 0.006, 0.16), dourado)                          # cruz invertida
	_caixa(_diario, Vector3(0, 0.037, -0.02), Vector3(0.1, 0.006, 0.02), dourado)
	_caixa(_diario, Vector3(0.19, 0.0, 0), Vector3(0.03, 0.08, 0.06), _cor(Color(0.1, 0.04, 0.03)))       # fecho de couro
	_caixa(_diario, Vector3(0.2, 0.0, 0), Vector3(0.012, 0.04, 0.03), dourado)
	_diario_inter = _interagivel(_diario, "diario", "Ler o diário do padre", Vector3(0, 0.5, 0), Vector3(1.6, 1.2, 1.6))
	_diario_inter.set("enabled", false)

func _textura_pentagrama() -> ImageTexture:
	var n := 256
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var centro := Vector2(n / 2.0, n / 2.0)
	var sangue := Color(0.55, 0.02, 0.02, 0.95)
	# círculos
	for y in range(n):
		for x in range(n):
			var d: float = Vector2(x, y).distance_to(centro)
			if (d > 117.0 and d < 122.0) or (d > 108.0 and d < 110.0):
				img.set_pixel(x, y, sangue)
	# estrela de cinco pontas (liga os pontos de dois em dois)
	var pts: Array[Vector2] = []
	for k in range(5):
		var ang: float = -PI / 2.0 + k * TAU / 5.0
		pts.append(centro + Vector2(cos(ang), sin(ang)) * 108.0)
	for k in range(5):
		var a: Vector2 = pts[k]
		var b: Vector2 = pts[(k + 2) % 5]
		for s in range(0, 400):
			var t: float = s / 399.0
			var p: Vector2 = a.lerp(b, t)
			for ox in range(-1, 2):
				for oy in range(-1, 2):
					var px: int = int(p.x) + ox
					var py: int = int(p.y) + oy
					if px >= 0 and px < n and py >= 0 and py < n:
						img.set_pixel(px, py, sangue)
	return ImageTexture.create_from_image(img)

# ==============================================================================
# 8) BILHETES
# ==============================================================================

func _construir_notas() -> void:
	if _notas_criadas or _h == null:
		return
	var mapa: Dictionary = _h.dados.get("notas", {})
	if mapa.is_empty():
		return
	_notas_criadas = true
	var papeis: Array[StandardMaterial3D] = []
	for v in range(3):
		var m := StandardMaterial3D.new()
		m.albedo_texture = _textura_papel(v)
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		m.emission_enabled = true
		m.emission_texture = m.albedo_texture
		m.emission_energy_multiplier = 0.12
		m.albedo_color = Color(0.85, 0.85, 0.85)
		m.roughness = 1.0
		papeis.append(m)
	var r := RandomNumberGenerator.new()
	r.seed = 99
	for spot in mapa:
		var info: Array = _h.SPOTS[spot]
		var pos: Vector3 = info[1]
		var modo: String = info[2] if info.size() > 2 else ""
		var raiz := Node3D.new()
		raiz.position = pos
		add_child(raiz)
		var mat: StandardMaterial3D = papeis[r.randi_range(0, 2)]
		if modo == "":
			# Subsolo / altar: folha deitada (esses lugares têm luz própria)
			raiz.rotation.y = r.randf_range(0.0, TAU)
			var folha := _caixa(raiz, Vector3.ZERO, Vector3(0.42, 0.012, 0.31), mat)
			folha.rotation.z = r.randf_range(-0.04, 0.04)
			_interagivel(raiz, mapa[spot], "Ler o bilhete", Vector3(0, 0.12, 0), Vector3(0.9, 0.5, 0.9))
			continue
		# Colado no poste (ou numa estaca com lanterna): fica sempre em lugar iluminado
		var dir := Vector3(0, 0, 1)
		match modo:
			"poste_n": dir = Vector3(0, 0, -1)
			"poste_e": dir = Vector3(1, 0, 0)
			"poste_w": dir = Vector3(-1, 0, 0)
		var yaw: float = atan2(dir.x, dir.z)  # a folha olha para fora
		var face := Node3D.new()
		face.rotation.y = yaw
		raiz.add_child(face)
		if modo == "estaca":
			_caixa(face, Vector3(0, 0.75, 0), Vector3(0.08, 1.5, 0.08), _cor(Color(0.25, 0.17, 0.1)))
			_caixa(face, Vector3(0, 1.62, 0.05), Vector3(0.14, 0.18, 0.14), _cor(Color(1.0, 0.7, 0.3), 2.5))
			var lz := OmniLight3D.new()
			lz.light_color = Color(1.0, 0.7, 0.35)
			lz.light_energy = 0.6
			lz.omni_range = 3.5
			lz.position = Vector3(0, 1.6, 0.3)
			face.add_child(lz)
		var folha := _caixa(face, Vector3(0, 1.35, 0.095), Vector3(0.3, 0.4, 0.012), mat)
		folha.rotation.z = r.randf_range(-0.05, 0.05)
		# Área baixa o bastante para a câmera (1,6 m) nunca ficar dentro dela
		_interagivel(face, mapa[spot], "Ler o bilhete", Vector3(0, 1.1, 0.6), Vector3(1.4, 0.5, 1.2))

# Papel amarelado com manchas, bordas rasgadas e letra de mão (linhas tortas)
func _textura_papel(variacao: int) -> ImageTexture:
	var w := 68
	var h := 50
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var r := RandomNumberGenerator.new()
	r.seed = 4000 + variacao
	var base: Color = [Color(0.86, 0.8, 0.62), Color(0.8, 0.74, 0.58), Color(0.9, 0.86, 0.74)][variacao]
	for y in range(h):
		for x in range(w):
			var ruido: float = r.randf_range(-0.05, 0.05)
			var borda: float = minf(minf(x, w - 1 - x), minf(y, h - 1 - y))
			var escuro: float = clampf(1.0 - borda / 4.0, 0.0, 1.0) * 0.22
			var c := Color(base.r + ruido - escuro, base.g + ruido - escuro, base.b + ruido - escuro, 1.0)
			img.set_pixel(x, y, c)
	# manchas de umidade/sangue
	for k in range(3 + variacao):
		var cx: float = r.randf_range(8.0, w - 8.0)
		var cy: float = r.randf_range(8.0, h - 8.0)
		var rr: float = r.randf_range(3.0, 8.0)
		var cor := Color(0.4, 0.28, 0.12, 0.5) if k % 2 == 0 else Color(0.45, 0.04, 0.04, 0.55)
		for y in range(int(cy - rr), int(cy + rr) + 1):
			for x in range(int(cx - rr), int(cx + rr) + 1):
				if x >= 0 and x < w and y >= 0 and y < h and Vector2(x, y).distance_to(Vector2(cx, cy)) < rr:
					var o: Color = img.get_pixel(x, y)
					img.set_pixel(x, y, o.lerp(Color(cor.r, cor.g, cor.b), cor.a))
	# linhas de escrita: pedacinhos pretos com altura tremida, palavras separadas por vãos
	var tinta := Color(0.1, 0.07, 0.06)
	var y0: int = 6
	while y0 < h - 5:
		var x := 6
		var fim: int = w - 6 - r.randi_range(0, 18)
		while x < fim:
			var palavra: int = r.randi_range(3, 9)
			for i in range(palavra):
				if x + i >= w - 4:
					break
				var yy: int = y0 + r.randi_range(-1, 1)
				img.set_pixel(x + i, yy, tinta)
				if r.randf() < 0.5:
					img.set_pixel(x + i, yy - 1, tinta)
			x += palavra + 2
		y0 += 6
	return ImageTexture.create_from_image(img)

# ==============================================================================
# REAÇÃO ÀS MUDANÇAS DE ESTADO
# ==============================================================================
# OS 4 SELOS (construções nas pontas do cemitério; lógica no historia.gd)
# ==============================================================================
var _pecas: Dictionary = {}    # "k_i" -> {mat, luz}
var _selo_mat: Array = []      # por selo: material do símbolo no chão
var _selo_luz: Array = []

func _construir_selos() -> void:
	var pedra := _tex("sub_salao_parede", Color(0.62, 0.6, 0.6), 1.5)   # pedra bruta (a "pedra" lisa sumia de longe)
	var escuro := _cor(Color(0.1, 0.1, 0.12), 0.0, 0.8)
	for k in range(4):
		var c: Vector3 = _h_seq_pos(k)
		var raiz := Node3D.new()
		raiz.name = "Selo_%d" % k
		raiz.position = c
		add_child(raiz)
		# base de pedra (rasa: dá pra subir andando) + 4 pilares nos cantos
		_caixa(raiz, Vector3(0, 0.1, 0), Vector3(11, 0.2, 11), pedra)
		for sx in [-5.0, 5.0]:
			for sz in [-5.0, 5.0]:
				_caixa(raiz, Vector3(sx, 1.6, sz), Vector3(0.7, 3.2, 0.7), pedra, true)
		# viga de pedra ligando os pilares do fundo (parece uma ruína)
		_caixa(raiz, Vector3(0, 3.3, -5.0), Vector3(10.7, 0.5, 0.8), pedra)
		_ornamentos_selo(raiz, k, pedra, escuro)
		# símbolo no chão (acende com o selo)
		var sm := _cor(Color(0.25, 0.04, 0.04), 0.0, 0.6)
		sm.emission_enabled = true
		sm.emission = Color(0.9, 0.1, 0.05)
		sm.emission_energy_multiplier = 0.0
		var simbolo := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 1.6
		cm.bottom_radius = 1.6
		cm.height = 0.04
		cm.radial_segments = 5   # pentágono
		simbolo.mesh = cm
		simbolo.material_override = sm
		simbolo.position = Vector3(0, 0.22, -1.0)
		raiz.add_child(simbolo)
		var luz := OmniLight3D.new()
		luz.light_color = Color(1.0, 0.45, 0.25)
		luz.light_energy = 0.7
		luz.omni_range = 11.0
		luz.position = Vector3(0, 3.0, 0)
		raiz.add_child(luz)
		_selo_mat.append(sm)
		_selo_luz.append(luz)
		# as 4 peças, em fila de frente pro jogador (que chega pelo sul)
		for i in range(4):
			var x: float = -3.6 + i * 2.4
			var pos := Vector3(x, 0, 3.0)
			var mat := _mat_peca(k, i)
			# acesa: brilha na PRÓPRIA cor (com a textura), puxada um pouco pro quente;
			# antes era laranja chapado em todas (a "Pedra Vermelha" ficava amarela)
			mat.emission_enabled = true
			var cb: Color = mat.albedo_color
			var mx: float = maxf(0.05, maxf(cb.r, maxf(cb.g, cb.b)))
			mat.emission = Color(cb.r / mx, cb.g / mx, cb.b / mx).lerp(Color(1.0, 0.6, 0.25), 0.25)
			mat.emission_texture = mat.albedo_texture
			mat.emission_energy_multiplier = 0.0
			var peca := Node3D.new()
			peca.position = pos
			raiz.add_child(peca)
			var mi := MeshInstance3D.new()
			match k:
				0:   # corda com sino: haste fina e sino em cima
					var cil := CylinderMesh.new()
					cil.top_radius = 0.03
					cil.bottom_radius = 0.03
					cil.height = 2.6
					mi.mesh = cil
					mi.position = Vector3(0, 1.5, 0)
					var sino := MeshInstance3D.new()
					var sm2 := SphereMesh.new()
					sm2.radius = 0.28
					sm2.height = 0.5
					sino.mesh = sm2
					sino.material_override = mat
					sino.position = Vector3(0, 2.7, 0)
					peca.add_child(sino)
				1:   # pedra baixa e larga
					var b := BoxMesh.new()
					b.size = Vector3(0.9, 0.6, 0.9)
					mi.mesh = b
					mi.position = Vector3(0, 0.5, 0)
				2:   # lápide em pé
					var b2 := BoxMesh.new()
					b2.size = Vector3(0.8, 1.4, 0.2)
					mi.mesh = b2
					mi.position = Vector3(0, 0.9, 0)
				_:   # espelho: placa alta e fina
					var b3 := BoxMesh.new()
					b3.size = Vector3(0.9, 1.7, 0.08)
					mi.mesh = b3
					mi.position = Vector3(0, 1.1, 0)
			mi.material_override = mat
			peca.add_child(mi)
			_rotulo(peca, _h_seq_nome(k, i), Vector3(0, 0.12, 0.55), 0.0, 26)
			_interagivel(raiz, "seq_%d_%d" % [k, i], "Tocar: %s" % _h_seq_nome(k, i), pos + Vector3(0, 1.0, 0.9), Vector3(1.6, 2.2, 1.6))
			_pecas["%d_%d" % [k, i]] = {"mat": mat, "pos": c + pos}

# Visual dos selos (Claude Code): cada peça com a cor/material que o nome diz; a emissão (acende) continua no mesmo material
const COR_PEDRA_SELO: Array[Color] = [Color(0.5, 0.1, 0.08), Color(0.12, 0.17, 0.45), Color(0.8, 0.8, 0.76), Color(0.07, 0.07, 0.08)]
const COR_ESPELHO: Array[Color] = [Color(0.55, 0.58, 0.6), Color(0.75, 0.78, 0.8), Color(0.8, 0.62, 0.25), Color(0.05, 0.05, 0.07)]

func _mat_peca(k: int, i: int) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.roughness = 0.85
	match k:
		0:   # sino de bronze (a corda é a haste fina)
			m.albedo_color = Color(0.5, 0.38, 0.2)
			m.metallic = 0.6
			m.roughness = 0.45
			if Texturas.aplicar(m, "ferro", 0.6):
				m.albedo_color = Color(0.9, 0.65, 0.35)
		1:
			m.albedo_color = COR_PEDRA_SELO[i]
			if Texturas.aplicar(m, "reboco_interno", 0.8):
				m.albedo_color = COR_PEDRA_SELO[i] * 1.4
		2:
			m.albedo_color = Color(0.5, 0.5, 0.52)
			if Texturas.aplicar(m, "reboco_interno", 0.7):
				m.albedo_color = Color(0.6, 0.6, 0.63)
		_:
			m.albedo_color = COR_ESPELHO[i]
			m.metallic = 0.9
			m.roughness = 0.6 if i == 1 else (0.35 if i == 0 else 0.15)
	return m

func _ornamentos_selo(raiz: Node3D, k: int, pedra: Material, escuro: Material) -> void:
	var madeira := _tex("madeira", Color(0.55, 0.42, 0.32), 0.8)
	# capitel e base de cada pilar, viga da frente (vira um pórtico) e placa com o nome no fundo
	for sx in [-5.0, 5.0]:
		for sz in [-5.0, 5.0]:
			_caixa(raiz, Vector3(sx, 3.15, sz), Vector3(0.95, 0.22, 0.95), pedra)
			_caixa(raiz, Vector3(sx, 0.32, sz), Vector3(0.95, 0.25, 0.95), pedra)
	_caixa(raiz, Vector3(0, 3.3, 5.0), Vector3(10.7, 0.4, 0.7), pedra)
	_caixa(raiz, Vector3(0, 3.62, -5.0), Vector3(2.6, 0.5, 0.2), pedra)
	_caixa(raiz, Vector3(0, 3.62, -4.88), Vector3(2.3, 0.36, 0.05), escuro)
	var titulo: String = preload("res://scripts/historia.gd").SEQ_TITULO[k]
	_rotulo(raiz, titulo.to_upper(), Vector3(0, 3.62, -4.84), 0.0, 22, Color(0.75, 0.7, 0.6))
	match k:
		0:   # torre dos sinos: travessa de madeira onde as cordas ficam penduradas
			_caixa(raiz, Vector3(0, 3.1, 3.0), Vector3(8.6, 0.18, 0.18), madeira)
			for sx in [-4.4, 4.4]:
				_caixa(raiz, Vector3(sx, 1.6, 3.0), Vector3(0.18, 3.0, 0.18), madeira)
		1:   # poço seco: mureta de pedras em volta do símbolo do chão
			for q in range(12):
				var a: float = TAU * q / 12.0
				var b := _caixa(raiz, Vector3(cos(a) * 2.0, 0.45, -1.0 + sin(a) * 2.0), Vector3(1.05, 0.5, 0.35), pedra, true)
				b.rotation.y = -a + PI / 2.0
		2:   # jardim das lápides: montinho de terra na frente de cada lápide
			for q in range(4):
				_caixa(raiz, Vector3(-3.6 + q * 2.4, 0.26, 3.9), Vector3(0.9, 0.12, 1.4), _tex("terra", Color(0.4, 0.33, 0.25), 1.0))
		_:   # sala dos espelhos: moldura de madeira em cada espelho
			for q in range(4):
				var x: float = -3.6 + q * 2.4
				_caixa(raiz, Vector3(x, 2.0, 2.97), Vector3(1.05, 0.1, 0.12), madeira)
				_caixa(raiz, Vector3(x, 0.22 + 0.025, 2.97), Vector3(1.05, 0.05, 0.12), madeira)
				for sx in [-0.5, 0.5]:
					_caixa(raiz, Vector3(x + sx, 1.12, 2.97), Vector3(0.08, 1.8, 0.12), madeira)

func _h_seq_pos(k: int) -> Vector3:
	return preload("res://scripts/historia.gd").SEQ_POS[k]

func _h_seq_nome(k: int, i: int) -> String:
	return preload("res://scripts/historia.gd").SEQ_NOMES[k][i]

func _selo_visual(k: int, aceso: bool) -> void:
	if k < 0 or k >= _selo_mat.size():
		return
	(_selo_mat[k] as StandardMaterial3D).emission_energy_multiplier = 2.5 if aceso else 0.0
	(_selo_luz[k] as OmniLight3D).light_energy = 2.2 if aceso else 0.7

# ==============================================================================

func _on_mudou(id: String, valor) -> void:
	if id == "semente":
		_construir_notas()
		# os ângulos certos dos espelhos vêm com a semente: refaz a pose (sem animar)
		for q in range(_espelhos.size()):
			_girar_espelho(q, int(_h.estado.get("espelho_%d" % q, 0)) if _h else 0, false)
	elif id == "sino_toque":
		_tocar_sino()
	elif id.begins_with("espelho_") and id != "espelhos_alcance":
		var q: int = id.get_slice("_", 1).to_int()
		if q >= 0 and q < _espelhos.size():
			_girar_espelho(q, int(valor))
	elif id == "espelhos_alcance":
		_feixe_alcance(int(valor))
		if int(valor) > 0 and _espelhos.size() > 0:
			_efeito("pentagrama", (_espelhos[mini(int(valor), 3) - 1] as Node3D).global_position, -6.0)
	elif id == "ritual_vela":
		if _vela_ritual:
			_vela_ritual.visible = int(valor) == 0 and not (_h and _h.tem("pentagrama_completo"))
	elif id.ends_with("_erros") or id.ends_with("_travado"):
		_atualizar_tentativas(id.get_slice("_", 0))
		if id.ends_with("_erros") and int(valor) > 0 and _digitos.size() > 0:
			var lbl: Node3D = null
			for k in _digitos:
				if str(k).begins_with(id.get_slice("_", 0)):
					lbl = _digitos[k]
					break
			if lbl:
				_efeito("erro", lbl.global_position, 2.0)
	elif id.begins_with("seq_"):
		var ch: String = id.trim_prefix("seq_")
		if _pecas.has(ch):
			var on: bool = valor == true
			(_pecas[ch]["mat"] as StandardMaterial3D).emission_energy_multiplier = 0.55 if on else 0.0
			_efeito("vela_acende" if on else "vela_apaga", _pecas[ch]["pos"] + Vector3(0, 1.0, 0), 0.0)
	elif id.begins_with("fus_"):
		_fusivel_visual(id.get_slice("_", 1).to_int(), valor == true)
	elif id == "fusiveis_ok":
		if valor == true:
			_abrir_porta_fundo()
	elif id.begins_with("selo_"):
		_selo_visual(id.get_slice("_", 1).to_int(), valor == true)
		if valor == true:
			var sk: int = id.get_slice("_", 1).to_int()
			if sk >= 0 and sk < 4 and _pronto:
				_som("pancada", _h_seq_pos(sk), 0.0)
	elif id.begins_with("vela_"):
		var i: int = id.get_slice("_", 1).to_int()
		if i >= 0 and i < _velas.size():
			_vela_visual(i, valor == true)
			_efeito("vela_acende" if valor == true else "vela_apaga", (_velas[i]["chama"] as Node3D).global_position, 0.0)
	elif id == "retratos_ok":
		if valor == true:
			_abrir_armario("retratos")
	elif id == "alavancas_ok":
		if valor == true:
			_abrir_armario("alavancas")
	elif id == "porta_subsolo_aberta":
		if valor == true:
			_abrir_porta_subsolo()
	elif id == "porta_cripta_aberta":
		if valor == true:
			_abrir_porta_cripta()
	elif _digitos.has(id):
		(_digitos[id] as Label3D).text = str(int(valor))
		_efeito("disco", (_digitos[id] as Label3D).global_position, -2.0)
	elif id == "cofre_aberto":
		_atualizar_tentativas("cofre")
		if valor == true and _cofre_led:
			_cofre_led.material_override = _cor(Color(0.1, 0.9, 0.2), 2.5)
			_som("pancada", Vector3(-58, 1, -9), -2.0)
	elif id == "caixa_aberto":
		_atualizar_tentativas("caixa")
		if valor == true:
			_feixe_alcance(3)
			_abrir_caixa(_pronto)
			if _pronto:
				_som("pancada", _h._pos_cofre("caixa") if _h else Vector3(15, -3, -14), -2.0)
	elif id.begins_with("retrato_"):
		var j: int = id.get_slice("_", 1).to_int()
		if j >= 0 and j < _retratos.size():
			_retrato_visual(j, valor == true)
			if valor == true:
				_efeito("nota_%d" % j, (_retratos[j]["nome"] as Node3D).global_position, 2.0)
	elif id.begins_with("alavanca_") and id != "alavancas_ok":
		_alavanca_visual(id, valor == true)
	elif id.begins_with("pentagrama_p"):
		var n: int = id.trim_prefix("pentagrama_p").to_int()
		if n >= 1 and n <= 5 and valor == true:
			_pent_marcas[n - 1].visible = true
			_efeito("pentagrama", (_pent_marcas[n - 1] as Node3D).global_position, 0.0)
			_pent_mat.emission_energy_multiplier = 0.25 + 0.3 * n
	elif id == "pentagrama_completo":
		if valor == true:
			_pent_mat.emission_energy_multiplier = 2.5
			_pent_luz.light_energy = 2.0
			if _vela_ritual:
				_vela_ritual.visible = false
			_pent_inter.set("enabled", false)
			_diario.visible = true
			_diario_inter.set("enabled", true)
			_som("grito", PENT_CENTRO, -10.0)
