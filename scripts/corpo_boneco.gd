extends Node3D
# ==============================================================================
# BONECO DO DEDETIZADOR (rodada 13, Claude Code): modelo e andar, tudo por código
# ==============================================================================
# Trocou o "character-keeper" do Kenney: era um brinquedo sem joelho nem cotovelo, com 4
# animações duras. Aqui o corpo tem 13 peças articuladas (estilo PS1) e o andar é calculado:
# - cada pé fica PLANTADO no chão e anda para trás na mesma velocidade do corpo, depois passa
#   pelo ar e planta de novo; o joelho sai da conta (duas barras: coxa e canela);
# - o passo vai na direção em que o corpo anda: de frente, de costas, de lado e na diagonal são
#   movimentos diferentes sem precisar de animação pronta;
# - correndo: tronco para a frente, cotovelo dobrado, calcanhar sobe; cansado: corcunda, braço
#   pendurado, e parado apoia as mãos nos joelhos; parado: respira, troca o peso e olha em volta.
# O corpo_jogador.gd diz a velocidade/estado em `mover()`. Frente = -Z, origem nos pés.
# As malhas são feitas uma vez só (estático) e divididas entre os jogadores.

const COXA := 0.43
const CANELA := 0.42
const TORNOZELO := 0.09
const BRACO := 0.29
const ANTEBRACO := 0.26
const QUADRIL := 0.915            # altura do quadril parado
const CINTURA := 0.10
const OMBRO := Vector3(0.195, 0.355, 0.0)
const PESCOCO := 0.47

const RITMO_ANDAR := 0.42         # s por passo (player.walk_step_interval usa o mesmo)
const RITMO_CORRER := 0.289       # s por passo (player.sprint_step_interval * 0.85)
const V_ANDAR := 3.5
const V_CORRER := 6.0

static var _malhas := {}
static var _mat_fixo: StandardMaterial3D
static var _tec_alb: Texture2D
static var _tec_nor: Texture2D

var pecas := {}                   # nome -> Node3D
var mat_pano: StandardMaterial3D
var proprio := false              # corpo visto de dentro (primeira pessoa)

# estado (escrito por mover())
var fase := 0.0                   # 0..1, um ciclo = dois passos (0 = pé direito acabou de plantar)
var passo_dt := RITMO_ANDAR
var _mov := 0.0                   # 0 parado .. 1 andando
var _cor := 0.0                   # 0 andando .. 1 correndo
var _dir := Vector2(0, 1)         # direção do passo: x = direita, y = frente
var _cans := 0.0
var _agach := 0.0
var _giro := 0.0                  # girando parado: pisa no lugar
var _t := 0.0
var _mao_d := 0.0                 # mão direita levantada (lanterna/item)
var _mao_e := 0.0
var _olhar := 0.0
var _olhar_alvo := 0.0
var _prox_olhar := 2.0
var pega_d: Node3D                # o que a mão direita segura fica aqui (-Z = para onde aponta)

func montar(cor: Color) -> void:
	_preparar()
	mat_pano = StandardMaterial3D.new()
	mat_pano.vertex_color_use_as_albedo = true
	mat_pano.albedo_texture = _tec_alb
	mat_pano.albedo_color = cor
	mat_pano.normal_enabled = true
	mat_pano.normal_texture = _tec_nor
	mat_pano.normal_scale = 0.7
	mat_pano.roughness = 0.9
	for nome in ["pelve", "tronco", "cabeca", "coxa_d", "coxa_e", "canela_d", "canela_e", "pe_d", "pe_e",
			"braco_d", "braco_e", "ante_d", "ante_e", "mao_d", "mao_e"]:
		var n := Node3D.new()
		n.name = nome
		add_child(n)
		pecas[nome] = n
		var base: String = nome.get_slice("_", 0)
		var lista: Array = _malhas[nome] if _malhas.has(nome) else _malhas[base]
		for i in range(2):
			if lista[i] == null:
				continue
			var mi := MeshInstance3D.new()
			mi.mesh = lista[i]
			mi.material_override = mat_pano if i == 0 else _mat_fixo
			n.add_child(mi)
	pega_d = Node3D.new()
	pega_d.name = "PegaD"
	add_child(pega_d)

func malhas_de(nome: String) -> Array:
	return (pecas[nome] as Node3D).find_children("*", "MeshInstance3D", true, false)

# ------------------------------------------------------------------------------
# Andar
# ------------------------------------------------------------------------------
# e: vel (m/s), dir (Vector2 direita/frente), cansado, agachado (m que a cabeça baixou), pitch (olhar),
#    giro (rad/s do corpo), mao_d / mao_e: null ou Transform3D no espaço do boneco (onde a mão segura)
#    ombro_d / ombro_e: null ou Vector3 (primeira pessoa: o braço sai de perto da câmera)
func mover(dt: float, e: Dictionary) -> void:
	_t += dt
	var vel: float = e.get("vel", 0.0)
	var k := clampf(dt * 8.0, 0.0, 1.0)
	var pitch: float = e.get("pitch", 0.0)
	_mov = lerpf(_mov, smoothstep(0.15, 1.2, vel), clampf(dt * 10.0, 0.0, 1.0))
	_cor = lerpf(_cor, smoothstep(V_ANDAR + 0.3, V_CORRER - 0.4, vel), k)
	_cans = lerpf(_cans, 1.0 if e.get("cansado", false) else 0.0, clampf(dt * 3.0, 0.0, 1.0))
	_agach = lerpf(_agach, clampf(e.get("agachado", 0.0), 0.0, 0.6), k)
	_giro = lerpf(_giro, smoothstep(1.0, 3.0, absf(e.get("giro", 0.0))) * (1.0 - _mov), clampf(dt * 5.0, 0.0, 1.0))
	if vel > 0.35:
		var alvo_dir: Vector2 = e.get("dir", Vector2(0, 1))
		# virando ao contrário a média passa pelo zero: aí troca direto
		_dir = alvo_dir if _dir.dot(alvo_dir) < -0.8 else _dir.lerp(alvo_dir, k)
		if _dir.length() > 0.01:
			_dir = _dir.normalized()
	var frente := _dir.y
	var lado := _dir.x
	var tras := clampf(-frente, 0.0, 1.0)

	# ritmo do passo
	if vel >= V_ANDAR:
		passo_dt = lerpf(RITMO_ANDAR, RITMO_CORRER, clampf((vel - V_ANDAR) / (V_CORRER - V_ANDAR), 0.0, 1.0))
	else:
		passo_dt = RITMO_ANDAR * lerpf(1.45, 1.0, clampf(vel / V_ANDAR, 0.0, 1.0))
	passo_dt *= lerpf(1.0, 1.1, _cans)
	if _mov > 0.02 or _giro > 0.02:
		fase = fposmod(fase + dt / (2.0 * passo_dt), 1.0)
	var apoio: float = lerpf(lerpf(0.58, 0.36, clampf(vel / V_ANDAR, 0.0, 1.0)), 0.31, _cor)
	var passada: float = minf(vel * apoio * 2.0 * passo_dt, lerpf(1.02, 1.1, _cor)) * lerpf(1.0, 0.82, tras) * lerpf(1.0, 0.7, absf(lado))
	var altura: float = lerpf(0.1, 0.26, _cor) * lerpf(1.0, 0.55, _cans) * _mov + 0.05 * _giro

	# tronco e bacia
	var resp := sin(_t * lerpf(1.7, 5.2, _cans))               # respiração
	var peso := sin(_t * 0.45) * (1.0 - _mov)                  # troca o peso de perna parado
	var incl: float = (lerpf(0.06, 0.24, _cor) * clampf(frente + 0.25, -0.35, 1.0)) * _mov
	incl += _cans * lerpf(0.66, 0.3, _mov) + _agach * 0.7 + 0.02
	var queda: float = _cans * lerpf(0.11, 0.03, _mov) + _agach + lerpf(0.015, 0.05, _cor) * _mov
	if proprio:
		# a câmera não inclina junto: o peito passaria por dentro dela
		incl = minf(incl, 0.04)
		queda = _agach + 0.02 * _mov
	var bal := cos(2.0 * TAU * (fase - apoio * 0.5))
	var sobe: float = lerpf(0.018, -0.035, _cor) * bal * _mov * (0.4 if proprio else 1.0)
	var giro_bacia: float = -lado * 0.6 * (-1.0 if frente < -0.2 else 1.0) * _mov
	var torcao: float = cos(TAU * fase) * lerpf(0.1, 0.2, _cor) * _mov * lerpf(1.0, 0.35, absf(lado))
	var gq := Basis.from_euler(Vector3(-incl * 0.35, giro_bacia + torcao, peso * 0.03 + sin(TAU * (fase - apoio * 0.5)) * 0.035 * _mov))
	var quad := Vector3(peso * 0.03 + cos(TAU * (fase - apoio * 0.5)) * 0.018 * _mov, QUADRIL - queda + sobe,
		sin(incl) * 0.2 + queda * 0.12)
	var bacia := Transform3D(gq, quad)
	_por("pelve", bacia)
	var olha_cima: float = 0.0 if proprio else clampf(pitch, -0.9, 0.9) * 0.22
	var gt := Basis.from_euler(Vector3(-incl + olha_cima, giro_bacia * 0.35 - torcao * 1.1, -lado * 0.07 * _mov - peso * 0.02))
	var tronco := Transform3D(gt, bacia * Vector3(0, CINTURA, 0))
	var peito := 1.0 + resp * lerpf(0.012, 0.035, _cans)
	_por("tronco", Transform3D(gt.scaled_local(Vector3(peito, 1.0, peito)), tronco.origin))

	# cabeça: segue o olhar; parado olha em volta; cansado cai
	if _mov < 0.2 and _cans < 0.3:
		_prox_olhar -= dt
		if _prox_olhar <= 0.0:
			_prox_olhar = randf_range(2.5, 5.5)
			_olhar_alvo = randf_range(-0.6, 0.6) if randf() < 0.75 else 0.0
	else:
		_olhar_alvo = 0.0
	_olhar = lerpf(_olhar, _olhar_alvo, clampf(dt * 2.5, 0.0, 1.0))
	var cab_x: float = pitch * 0.8 - _cans * 0.4 + resp * 0.04 * _cans
	_por("cabeca", Transform3D(Basis.from_euler(Vector3(cab_x, _olhar + giro_bacia * 0.2, 0)), tronco * Vector3(0, PESCOCO, -0.01)))

	# pernas
	var joelhos := {}
	for s in [1.0, -1.0]:
		var suf: String = "_d" if s > 0.0 else "_e"
		var f: float = fposmod(fase + (0.0 if s > 0.0 else 0.5), 1.0)
		var ao_longo := 0.0          # quanto o pé está à frente (na direção do passo)
		var y := 0.0
		var ponta := 0.0             # + = ponta do pé para cima
		if f < apoio:
			var u := f / apoio
			ao_longo = passada * (0.5 - u)
			ponta = lerpf(0.32 * (1.0 - tras), 0.0, clampf(u * 5.0, 0.0, 1.0)) - smoothstep(0.6, 1.0, u) * lerpf(0.5, 0.7, _cor)
			y = smoothstep(0.6, 1.0, u) * 0.055
		else:
			var u := (f - apoio) / (1.0 - apoio)
			ao_longo = passada * (smoothstep(0.0, 1.0, u) - 0.5)
			y = altura * sin(PI * pow(u, 0.75)) + 0.055 * (1.0 - u) * _mov
			ponta = lerpf(-lerpf(0.6, 1.0, _cor), 0.32 * (1.0 - tras), smoothstep(0.0, 0.85, u))
		ponta *= _mov
		ao_longo *= _mov
		var base := Vector3(s * lerpf(0.105, 0.085, _mov) * lerpf(1.0, 1.25, absf(lado) * _mov), 0, lerpf(s * -0.03, 0.0, _mov))
		base = Basis(Vector3.UP, giro_bacia * 0.8) * base
		var pe := Vector3(base.x + _dir.x * ao_longo, TORNOZELO + y, base.z - _dir.y * ao_longo + sin(incl) * 0.06)
		var gp := Basis.from_euler(Vector3(ponta, giro_bacia * 0.8 - s * 0.12, 0))
		var q := bacia * Vector3(s * 0.092, -0.02, 0)
		# perna não estica além do tamanho: o pé sobe/vem junto (some no meio do movimento)
		var frente_j := gp * Vector3(0.0, 0.0, -1.0)
		frente_j.y = 0.0
		var r := _duas_barras(q, pe, COXA, CANELA, frente_j + Vector3(s * 0.12, 0, 0))
		_por("coxa" + suf, r[0])
		_por("canela" + suf, r[1])
		_por("pe" + suf, Transform3D(gp, r[2]))
		joelhos[s] = r[1]

	# braços
	for s in [1.0, -1.0]:
		var suf: String = "_d" if s > 0.0 else "_e"
		var ombro := tronco * Vector3(OMBRO.x * s, OMBRO.y + resp * 0.006, OMBRO.z)
		# balanço contrário à perna do mesmo lado (na direção do passo: de costas inverte sozinho)
		var bal_b: float = -cos(TAU * fase) * s
		var amp: float = lerpf(0.36, 0.72, _cor) * _mov * lerpf(1.0, 0.6, _cans) * (1.0 if frente > -0.2 else -0.55) * lerpf(1.0, 0.45, absf(lado))
		var ang: float = bal_b * amp + lerpf(0.04, -0.12, _cor * _mov) + incl * 0.6
		var dobra: float = lerpf(0.22, lerpf(0.5, 1.45, _cor), _mov) + maxf(bal_b, 0.0) * 0.2 * _mov
		dobra = lerpf(dobra, 0.28, _cans * 0.7)
		var abre: float = s * (lerpf(0.13, 0.2, _cor) + absf(lado) * 0.12 * _mov)
		var gb := gt * Basis(Vector3.BACK, abre) * Basis(Vector3.RIGHT, ang)
		var cotov := ombro + gb * Vector3(0, -BRACO, 0)
		var ga := gb * Basis(Vector3.UP, s * 0.35 * _cor * _mov) * Basis(Vector3.RIGHT, dobra)
		var pulso := cotov + ga * Vector3(0, -ANTEBRACO, 0)
		var gm := ga
		var polo := Vector3(s * 0.5, -0.5, 1.0)
		# cansado e parado: mãos apoiadas nos joelhos
		var apoia: float = 0.0 if proprio else smoothstep(0.5, 1.0, _cans) * (1.0 - smoothstep(0.0, 0.4, _mov))
		if apoia > 0.0:
			var kn: Transform3D = joelhos[s]
			pulso = pulso.lerp(kn.origin + Vector3(s * 0.03, 0.12, -0.06), apoia)
		# segurando alguma coisa
		var chave: String = "mao" + suf
		var alvo = e.get(chave)
		var mk: float = move_toward(_mao_d if s > 0.0 else _mao_e, 1.0 if alvo != null else 0.0, dt * 5.0)
		if s > 0.0: _mao_d = mk
		else: _mao_e = mk
		var kk := smoothstep(0.0, 1.0, mk)
		if alvo != null:
			_alvo_guardado[s] = alvo
			_ombro_guardado[s] = e.get("ombro" + suf)
		if kk > 0.0 and _alvo_guardado.has(s):
			var ta: Transform3D = _alvo_guardado[s]
			pulso = pulso.lerp(ta.origin, kk)
			if _ombro_guardado.get(s) != null:
				ombro = ombro.lerp(_ombro_guardado[s], kk)
			polo = polo.lerp(Vector3(s * 0.35, -1.0, 0.25), kk)
		if kk > 0.0 or apoia > 0.0:
			var r := _duas_barras(ombro, pulso, BRACO, ANTEBRACO, polo, -1.0)
			_por("braco" + suf, r[0])
			_por("ante" + suf, r[1])
			pulso = r[2]
			gm = (r[1] as Transform3D).basis
			if kk > 0.0 and _alvo_guardado.has(s):
				# punho fechado em volta do que segura: -Z da mão = para onde o objeto aponta
				var ta2: Transform3D = _alvo_guardado[s]
				var z := ta2.basis.z.normalized()
				var yy := gm.y - z * gm.y.dot(z)
				yy = yy.normalized() if yy.length() > 0.2 else ta2.basis.y.normalized()
				var alvo_g := Basis(yy.cross(z), yy, z).orthonormalized()
				gm = Basis(gm.orthonormalized().get_rotation_quaternion().slerp(alvo_g.get_rotation_quaternion(), kk))
		else:
			_por("braco" + suf, Transform3D(gb, ombro))
			_por("ante" + suf, Transform3D(ga, cotov))
		_por("mao" + suf, Transform3D(gm, pulso))
		if s > 0.0:
			pega_d.transform = Transform3D(gm, pulso + gm * Vector3(-0.012, -0.075, 0))

var _alvo_guardado := {}
var _ombro_guardado := {}

func _por(nome: String, t: Transform3D) -> void:
	(pecas[nome] as Node3D).transform = t

# Duas barras ligadas (coxa+canela, braço+antebraço): devolve as duas poses e a ponta alcançada.
# `polo` = para onde o joelho/cotovelo aponta. Cada peça sai do -Y dela; a frente da peça é -Z.
func _duas_barras(a: Vector3, c: Vector3, l1: float, l2: float, polo: Vector3, sinal_frente: float = 1.0) -> Array:
	var d := c - a
	var dist := d.length()
	var mx := (l1 + l2) * 0.998
	if dist > mx:
		d = d * (mx / dist)
		dist = mx
		c = a + d
	dist = maxf(dist, absf(l1 - l2) + 0.02)
	var eixo := d.normalized()
	var p := polo - eixo * polo.dot(eixo)
	p = p.normalized() if p.length() > 0.001 else Vector3.FORWARD
	var ca := clampf((l1 * l1 + dist * dist - l2 * l2) / (2.0 * l1 * dist), -1.0, 1.0)
	var b := a + eixo * (l1 * ca) + p * (l1 * sqrt(1.0 - ca * ca))
	var fr := p * sinal_frente
	return [_peca(a, b, fr), _peca(b, c, fr), c]

func _peca(de: Vector3, ate: Vector3, frente: Vector3) -> Transform3D:
	var y := (de - ate).normalized()
	var z := -frente
	z = (z - y * z.dot(y)).normalized()
	return Transform3D(Basis(y.cross(z), y, z), de)

# ------------------------------------------------------------------------------
# Malhas (uma vez só)
# ------------------------------------------------------------------------------
const PRETO := Color(0.13, 0.13, 0.14)
const BOTA := Color(0.17, 0.155, 0.14)
const BARRO := Color(0.3, 0.22, 0.15)
const FAIXA := Color(0.72, 0.72, 0.64)
const TANQUE := Color(0.55, 0.45, 0.12)
const METAL := Color(0.36, 0.36, 0.37)
const VIDRO := Color(0.1, 0.13, 0.13)
const FILTRO := Color(0.42, 0.4, 0.3)

static func _preparar() -> void:
	if not _malhas.is_empty():
		return
	# pano: ruído fino (trama) + manchas grandes (sujeira); o relevo são as dobras
	var n := FastNoiseLite.new()
	n.seed = 13
	n.frequency = 0.035
	n.fractal_octaves = 4
	var im := n.get_seamless_image(128, 128)
	im.convert(Image.FORMAT_RGB8)
	for y in range(128):
		for x in range(128):
			var v: float = im.get_pixel(x, y).r
			v = lerpf(0.72, 1.1, v) * (0.94 + 0.06 * float((x + y) % 2))
			im.set_pixel(x, y, Color(v, v * 0.985, v * 0.95))
	im.generate_mipmaps()
	_tec_alb = ImageTexture.create_from_image(im)
	n.frequency = 0.018
	n.seed = 5
	var r := n.get_seamless_image(128, 128)
	r.convert(Image.FORMAT_RGBA8)
	r.bump_map_to_normal_map(5.0)
	r.generate_mipmaps()
	_tec_nor = ImageTexture.create_from_image(r)
	_mat_fixo = StandardMaterial3D.new()
	_mat_fixo.vertex_color_use_as_albedo = true
	_mat_fixo.vertex_color_is_srgb = true
	_mat_fixo.roughness = 0.5
	_mat_fixo.metallic_specular = 0.4

	var b := Color.WHITE
	var sujo := Color(0.62, 0.56, 0.48)
	# bacia
	var st := _novo()
	_tubo(st, [[-0.1, 0.05, 0.06, 0.0, b], [-0.06, 0.125, 0.1, 0.0, b], [0.0, 0.16, 0.12, 0.005, b], [0.07, 0.158, 0.115, 0.0, b], [0.14, 0.142, 0.102, 0.0, b]], 12)
	var fx := _novo()
	_tubo(fx, [[0.085, 0.163, 0.12, 0.0, PRETO], [0.125, 0.16, 0.117, 0.0, PRETO]], 12)      # cinto
	_bloco(fx, Vector3(0, 0.105, -0.122), Vector3(0.05, 0.045, 0.014), METAL)
	_bloco(fx, Vector3(0.15, 0.06, -0.03), Vector3(0.05, 0.11, 0.1), Color(0.26, 0.21, 0.15))  # bolsa
	_malhas["pelve"] = [_fim(st), _fim(fx)]
	# tronco
	st = _novo()
	_tubo(st, [[-0.04, 0.138, 0.1, 0.0, b], [0.08, 0.15, 0.108, 0.0, b], [0.2, 0.168, 0.12, 0.0, b], [0.31, 0.182, 0.122, 0.0, b],
		[0.375, 0.165, 0.105, 0.004, b], [0.415, 0.115, 0.082, 0.006, b], [0.44, 0.075, 0.075, 0.004, b], [0.5, 0.07, 0.072, -0.004, b]], 12)
	fx = _novo()
	_tubo(fx, [[0.13, 0.163, 0.119, 0.0, FAIXA], [0.165, 0.168, 0.122, 0.0, FAIXA]], 12)      # faixa refletiva
	for sx in [-1.0, 1.0]:
		# alça: sobe pela frente, passa no ombro e desce nas costas
		_fita(fx, [Vector3(sx * 0.1, 0.0, -0.104), Vector3(sx * 0.105, 0.14, -0.124), Vector3(sx * 0.105, 0.29, -0.126), Vector3(sx * 0.1, 0.385, -0.085),
			Vector3(sx * 0.1, 0.41, 0.0), Vector3(sx * 0.1, 0.385, 0.085), Vector3(sx * 0.09, 0.25, 0.14)], 0.017, 0.006, PRETO)
	_fita(fx, [Vector3(-0.1, 0.25, -0.132), Vector3(0.1, 0.25, -0.132)], 0.011, 0.006, PRETO)
	_cil(fx, Vector3(0, 0.02, 0.2), Vector3(0, 0.36, 0.2), 0.085, TANQUE, 10)
	_cil(fx, Vector3(0, 0.36, 0.2), Vector3(0, 0.395, 0.2), 0.05, TANQUE * 0.8, 10)
	_cil(fx, Vector3(0, 0.395, 0.2), Vector3(0, 0.43, 0.2), 0.026, METAL, 8)
	_cil(fx, Vector3(0, -0.005, 0.2), Vector3(0, 0.03, 0.2), 0.09, PRETO, 10)
	_cil(fx, Vector3(0, 0.24, 0.2), Vector3(0, 0.265, 0.2), 0.088, PRETO, 10)
	var mang := [Vector3(0.03, 0.41, 0.2), Vector3(0.12, 0.4, 0.22), Vector3(0.19, 0.28, 0.2), Vector3(0.2, 0.12, 0.13), Vector3(0.18, 0.0, 0.06)]
	for i in range(mang.size() - 1):
		_cil(fx, mang[i], mang[i + 1], 0.013, PRETO, 6)
	_malhas["tronco"] = [_fim(st), _fim(fx)]
	# cabeça: capuz + chapéu (pano) e máscara de gás (fixo)
	st = _novo()
	_tubo(st, [[-0.03, 0.062, 0.066, 0.0, b], [0.03, 0.078, 0.088, 0.004, b], [0.09, 0.09, 0.105, 0.004, b], [0.15, 0.09, 0.105, 0.004, b], [0.2, 0.08, 0.095, 0.004, b]], 12)
	var ch := Color(0.5, 0.48, 0.44)
	_tubo(st, [[0.158, 0.1, 0.11, 0.0, ch], [0.15, 0.165, 0.178, 0.0, ch], [0.16, 0.168, 0.181, 0.0, ch], [0.172, 0.1, 0.112, 0.0, ch],
		[0.25, 0.088, 0.1, 0.0, ch], [0.268, 0.06, 0.07, 0.0, ch]], 14)
	fx = _novo()
	_tubo(fx, [[0.17, 0.102, 0.114, 0.0, PRETO], [0.192, 0.1, 0.111, 0.0, PRETO]], 14)       # fita do chapéu
	_tubo(fx, [[0.0, 0.045, 0.05, -0.05, PRETO], [0.035, 0.068, 0.06, -0.055, PRETO], [0.09, 0.08, 0.062, -0.052, PRETO], [0.145, 0.078, 0.055, -0.05, PRETO]], 10)
	for sx in [-1.0, 1.0]:
		_cil(fx, Vector3(sx * 0.036, 0.1, -0.1), Vector3(sx * 0.04, 0.101, -0.122), 0.03, METAL, 10)
		_cil(fx, Vector3(sx * 0.04, 0.101, -0.118), Vector3(sx * 0.0405, 0.1012, -0.125), 0.025, VIDRO, 10)
		_cil(fx, Vector3(sx * 0.04, 0.03, -0.09), Vector3(sx * 0.085, 0.01, -0.135), 0.032, FILTRO, 9)
		_cil(fx, Vector3(sx * 0.085, 0.01, -0.135), Vector3(sx * 0.091, 0.0073, -0.141), 0.026, PRETO, 9)
	_cil(fx, Vector3(0, 0.035, -0.1), Vector3(0, 0.03, -0.135), 0.024, PRETO, 8)
	_malhas["cabeca"] = [_fim(st), _fim(fx)]
	# perna
	st = _novo()
	_tubo(st, [[0.05, 0.04, 0.05, 0.0, b], [0.02, 0.078, 0.088, 0.0, b], [-0.08, 0.087, 0.097, 0.0, b], [-0.22, 0.078, 0.086, 0.0, b], [-0.35, 0.068, 0.073, 0.0, b],
		[-0.43, 0.065, 0.07, -0.004, Color(0.85, 0.82, 0.78)], [-0.475, 0.045, 0.05, -0.002, sujo]], 10)
	_malhas["coxa"] = [_fim(st), null]
	st = _novo()
	_tubo(st, [[0.045, 0.045, 0.05, -0.004, Color(0.8, 0.76, 0.7)], [0.0, 0.064, 0.069, -0.004, Color(0.8, 0.76, 0.7)], [-0.1, 0.066, 0.073, 0.012, b],
		[-0.18, 0.065, 0.07, 0.012, sujo], [-0.225, 0.07, 0.074, 0.008, sujo], [-0.25, 0.058, 0.062, 0.006, sujo]], 10)
	fx = _novo()
	_tubo(fx, [[-0.125, 0.07, 0.077, 0.013, FAIXA], [-0.15, 0.07, 0.076, 0.013, FAIXA]], 10)
	_tubo(fx, [[-0.215, 0.06, 0.064, 0.006, BOTA], [-0.23, 0.064, 0.068, 0.006, BOTA], [-0.3, 0.058, 0.063, 0.006, BOTA], [-0.38, 0.05, 0.057, 0.004, BOTA.lerp(BARRO, 0.5)], [-0.45, 0.046, 0.055, 0.004, BOTA.lerp(BARRO, 0.7)]], 10)
	_malhas["canela"] = [_fim(st), _fim(fx)]
	# bota (do calcanhar à ponta, ao longo de -Z; y de -0.09 = chão a 0.03)
	fx = _novo()
	var an := []
	for a in [[0.085, 0.032, -0.03, -0.078], [0.07, 0.045, 0.02, -0.08], [0.02, 0.05, 0.035, -0.08], [-0.05, 0.048, 0.015, -0.08],
			[-0.12, 0.054, -0.018, -0.08], [-0.175, 0.05, -0.034, -0.08], [-0.21, 0.032, -0.05, -0.078]]:
		an.append([Vector3(0, (a[2] + a[3]) * 0.5, a[0]), Vector3(a[1], 0, 0), Vector3(0, (a[2] - a[3]) * 0.5, 0), BOTA.lerp(BARRO, 0.45)])
	_loft(fx, an, 10, 0.75)
	an = []
	for a in [[0.092, 0.036], [0.075, 0.05], [0.0, 0.052], [-0.12, 0.059], [-0.18, 0.054], [-0.217, 0.035]]:
		an.append([Vector3(0, -0.081, a[0]), Vector3(a[1], 0, 0), Vector3(0, 0.009, 0), BARRO * 0.6])
	_loft(fx, an, 8, 0.4)
	_malhas["pe"] = [null, _fim(fx)]
	# braço
	st = _novo()
	_tubo(st, [[0.05, 0.035, 0.045, 0.0, b], [0.02, 0.062, 0.068, 0.0, b], [-0.05, 0.067, 0.072, 0.0, b], [-0.15, 0.058, 0.062, 0.0, b], [-0.25, 0.053, 0.056, 0.0, b],
		[-0.29, 0.051, 0.054, 0.0, b], [-0.325, 0.034, 0.036, 0.0, b]], 10)
	fx = _novo()
	_tubo(fx, [[-0.15, 0.0595, 0.0635, 0.0, FAIXA], [-0.175, 0.0585, 0.0625, 0.0, FAIXA]], 10)
	_malhas["braco"] = [_fim(st), _fim(fx)]
	st = _novo()
	_tubo(st, [[0.035, 0.034, 0.036, 0.0, b], [0.0, 0.051, 0.054, 0.0, b], [-0.09, 0.051, 0.054, 0.0, b], [-0.16, 0.046, 0.049, 0.0, b], [-0.175, 0.04, 0.043, 0.0, b]], 10)
	fx = _novo()
	_tubo(fx, [[-0.145, 0.046, 0.05, 0.0, PRETO], [-0.155, 0.053, 0.056, 0.0, PRETO], [-0.2, 0.044, 0.047, 0.0, PRETO], [-0.26, 0.03, 0.036, 0.0, PRETO], [-0.285, 0.024, 0.032, 0.0, PRETO]], 10)
	_malhas["ante"] = [_fim(st), _fim(fx)]
	# mãos (luva): a palma olha para o corpo; a solta e a fechada são a mesma, dedos meio dobrados
	for s in [1.0, -1.0]:
		fx = _novo()
		_tubo(fx, [[0.02, 0.022, 0.03, 0.0, PRETO], [-0.02, 0.025, 0.036, 0.0, PRETO], [-0.06, 0.024, 0.043, 0.0, PRETO], [-0.092, 0.02, 0.041, 0.0, PRETO]], 8)
		for i in range(4):
			var z: float = -0.031 + 0.0205 * i
			var c: float = [0.94, 1.0, 0.96, 0.8][i]
			var p0 := Vector3(0.0, -0.082, z)
			var p1 := Vector3(-s * 0.006, -0.082 - 0.036 * c, z)
			var p2 := Vector3(-s * 0.03, -0.082 - 0.05 * c, z)
			var p3 := Vector3(-s * 0.046, -0.082 - 0.032 * c, z)
			_dedo(fx, [p0, p1, p2, p3], 0.0115)
		_dedo(fx, [Vector3(-s * 0.004, -0.025, -0.032), Vector3(-s * 0.016, -0.05, -0.052), Vector3(-s * 0.034, -0.078, -0.052), Vector3(-s * 0.044, -0.092, -0.044)], 0.0125)
		_malhas["mao_d" if s > 0.0 else "mao_e"] = [null, _fim(fx)]

static func _novo() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0)
	return st

static func _fim(st: SurfaceTool) -> ArrayMesh:
	st.generate_normals()
	st.generate_tangents()
	st.index()
	return st.commit()

# anéis [y, raio x, raio z, centro z, cor] empilhados no eixo Y
static func _tubo(st: SurfaceTool, aneis: Array, lados: int) -> void:
	var l := []
	for a in aneis:
		l.append([Vector3(0, a[0], a[3]), Vector3(a[1], 0, 0), Vector3(0, 0, a[2]), a[4]])
	_loft(st, l, lados, 0.85)

static func _cil(st: SurfaceTool, a: Vector3, b: Vector3, raio: float, cor: Color, lados: int) -> void:
	var d := (b - a).normalized()
	var u := d.cross(Vector3.RIGHT if absf(d.x) < 0.8 else Vector3.UP).normalized() * raio
	var v := d.cross(u.normalized()) * raio
	_loft(st, [[a, u, v, cor], [b, u, v, cor]], lados, 1.0)

static func _dedo(st: SurfaceTool, pts: Array, raio: float) -> void:
	var l := []
	for i in range(pts.size()):
		var d: Vector3 = (pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]).normalized()
		var u := d.cross(Vector3.BACK).normalized()
		var r: float = raio * (0.82 if i == pts.size() - 1 else 1.0)
		l.append([pts[i], u * r, d.cross(u).normalized() * r, PRETO * 1.25])
	_loft(st, l, 6, 1.0)

# fita chata (alça) seguindo pontos no plano YZ; lx = meia largura, e = meia espessura
static func _fita(st: SurfaceTool, pts: Array, lx: float, e: float, cor: Color) -> void:
	var l := []
	for i in range(pts.size()):
		var d: Vector3 = (pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]).normalized()
		var u := Vector3.RIGHT if absf(d.x) < 0.8 else Vector3.UP
		l.append([pts[i], u * lx, d.cross(u).normalized() * e, cor])
	_loft(st, l, 6, 0.5)

static func _bloco(st: SurfaceTool, c: Vector3, t: Vector3, cor: Color) -> void:
	var u := Vector3(t.x * 0.5, 0, 0)
	var v := Vector3(0, 0, t.z * 0.5)
	_loft(st, [[c - Vector3(0, t.y * 0.5, 0), u, v, cor], [c + Vector3(0, t.y * 0.5, 0), u, v, cor]], 8, 0.35)

# Pele entre anéis [centro, eixo u, eixo v, cor], com as pontas fechadas. `ex` < 1 deixa mais quadrado.
static func _loft(st: SurfaceTool, aneis: Array, lados: int, ex: float) -> void:
	var pts := []
	for a in aneis:
		var l := []
		for i in range(lados + 1):
			var g := TAU * float(i) / float(lados) + PI / float(lados)
			var c := cos(g)
			var s := sin(g)
			l.append((a[0] as Vector3) + (a[1] as Vector3) * signf(c) * pow(absf(c), ex) + (a[2] as Vector3) * signf(s) * pow(absf(s), ex))
		pts.append(l)
	var v0 := 0.0
	for k in range(aneis.size() - 1):
		var c0: Vector3 = aneis[k][0]
		var c1: Vector3 = aneis[k + 1][0]
		var v1 := v0 + maxf(c0.distance_to(c1), 0.01) * 2.5
		for i in range(lados):
			var u0 := float(i) / lados
			var u1 := float(i + 1) / lados
			var meio: Vector3 = (pts[k][i] + pts[k][i + 1] + pts[k + 1][i] + pts[k + 1][i + 1]) * 0.25
			var fora := meio - (c0 + c1) * 0.5
			_quad(st, [pts[k][i], pts[k][i + 1], pts[k + 1][i + 1], pts[k + 1][i]],
				[Vector2(u0, v0), Vector2(u1, v0), Vector2(u1, v1), Vector2(u0, v1)],
				[aneis[k][3], aneis[k][3], aneis[k + 1][3], aneis[k + 1][3]], fora)
		v0 = v1
	for ponta in [0, aneis.size() - 1]:
		var viz: int = 1 if ponta == 0 else ponta - 1
		var c: Vector3 = aneis[ponta][0]
		var fora: Vector3 = c - (aneis[viz][0] as Vector3)
		if fora.length() < 0.0001:
			continue
		st.set_smooth_group(-1)
		for i in range(lados):
			_tri(st, [c, pts[ponta][i], pts[ponta][i + 1]], [Vector2(0.5, 0.5), Vector2(0, 0), Vector2(0.1, 0)],
				[aneis[ponta][3], aneis[ponta][3], aneis[ponta][3]], fora)
		st.set_smooth_group(0)

static func _quad(st: SurfaceTool, p: Array, uv: Array, cor: Array, fora: Vector3) -> void:
	_tri(st, [p[0], p[1], p[2]], [uv[0], uv[1], uv[2]], [cor[0], cor[1], cor[2]], fora)
	_tri(st, [p[0], p[2], p[3]], [uv[0], uv[2], uv[3]], [cor[0], cor[2], cor[3]], fora)

static func _tri(st: SurfaceTool, p: Array, uv: Array, cor: Array, fora: Vector3) -> void:
	var n: Vector3 = (p[0] - p[2]).cross(p[0] - p[1])
	if n.length() < 1e-10:
		return
	var ordem := [0, 1, 2] if n.dot(fora) > 0.0 else [0, 2, 1]
	for i in ordem:
		st.set_color(cor[i])
		st.set_uv(uv[i])
		st.add_vertex(p[i])
