extends RefCounted
# ==============================================================================
# FORMA DE MONSTRO DO PADRE (o ghost.gd chama daqui: montar, animar e a transição)
# ==============================================================================
# Conceitos; para trocar, mude só FORMA:
#   "magro"      = (APLICADO, rodada 14) corcunda, magro, branco, braços compridos quase no chão e uma
#                  boca enorme ("Hollow Stalker", CC0; assets/monstro/monstro.glb). Esqueleto e clipes
#                  (parado, andar, correr, atacar, atordoado) feitos por tools/rig_padre_monstro.py.
#                  Se o .glb faltar, monta o "esticado" (plano B).
#   "esticado"   = (plano B) alto demais, magro, curvado; braços até os joelhos com dedos
#                  compridos; rosto de porcelana trincada com órbitas fundas e um ponto
#                  vermelho fosco lá dentro; cabeça deitada de lado num pescoço comprido.
#                  O queixo de porcelana se solta e abre devagar. Batina queimada e rasgada.
#   "sem_rosto"  = corcunda, cabeça lisa de pele sem nariz nem boca normal, só um sorriso
#                  largo demais (de orelha a orelha) cheio de dentinhos; olhos minúsculos e
#                  fundos lá no alto; braços arrastando.
#   "rastejante" = de costas para o chão (ponte, como quem anda virado), juntas ao contrário,
#                  batina queimada colada na pele; a cabeça vem de cabeça para baixo na frente,
#                  boca escancarada.
# Referências (só inspiração, nada copiado): máscaras de porcelana/bonecas antigas, a lenda
# japonesa noppera-bō (rosto liso) e a kuchisake-onna (boca rasgada), o "andar de aranha"
# do cinema de possessão, criaturas altas e magras de creepypasta (The Rake), wendigo.
#
# Contrato com o ghost.gd / olhos_padre.gd / padre_textura.gd (não mudar):
#   g._creature_root ("FormaBicho"), g._creature_head, g._creature_jaw,
#   g._creature_limbs = [{pivo, cot, fase, base, ...}]
#   olho do bicho = esfera emissiva de raio < 0.03 (olhos_padre troca pela brasa fosca)
#   dente = material com cor (0.82, 0.78, 0.6) (padre_textura pinta)
#   meta "porcelana" e "manter" = padre_textura não troca o material

const FORMA := "magro"
static var forma: String = FORMA        # (os prints de comparação trocam antes de criar)

const TRANSICAO := 1.1                  # segundos da troca padre -> bicho (sem "pop")
const COR_DENTE := Color(0.82, 0.78, 0.6)

static var _tex_porcelana: Texture2D
static var _tex_queimado: Texture2D

# ------------------------------------------------------------------------------
# MONTAGEM
# ------------------------------------------------------------------------------
static func construir(g: Node, manto: Material, pele: Material) -> void:
	var raiz := Node3D.new()
	raiz.name = "FormaBicho"
	raiz.visible = false
	g._visual.add_child(raiz)
	g._creature_root = raiz
	g._creature_limbs.clear()
	match forma:
		"magro":
			if not _magro(g, raiz):
				forma = "esticado"
				_esticado(g, raiz, manto, pele)
		"sem_rosto":
			_sem_rosto(g, raiz, manto, pele)
		"rastejante":
			_rastejante(g, raiz, manto, pele)
		_:
			_esticado(g, raiz, manto, pele)
	raiz.set_meta("escala", raiz.scale)
	# a aura vermelha deixava a cara e o peito vermelhos de frente: vira contraluz fraca, alta e atrás
	var aura = g.get("aura_light")
	if aura is OmniLight3D:
		(aura as OmniLight3D).position = Vector3(0, 2.5, 0.7)
		(aura as OmniLight3D).light_energy = 0.3
		(aura as OmniLight3D).light_color = Color(0.7, 0.12, 0.1)
	for mi in raiz.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if forma == "magro":
		# uma malha só: a sombra é a dele mesmo (a cápsula não combina com o corpo curvado)
		for mi in raiz.find_children("Monstro", "MeshInstance3D", true, false):
			(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		return
	# uma sombra só (cápsula barata), em vez de 60 pecinhas
	var sombra := MeshInstance3D.new()
	var cap := CapsuleMesh.new()
	cap.radius = 0.3
	cap.height = 2.0 if forma != "rastejante" else 0.9
	cap.radial_segments = 6
	cap.rings = 2
	sombra.mesh = cap
	sombra.position = Vector3(0, 1.0 if forma != "rastejante" else 0.4, 0)
	if forma == "rastejante":
		sombra.rotation.x = PI / 2.0
	sombra.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	raiz.add_child(sombra)

# Detalhes na forma de padre (em pé), coerentes com o monstro escolhido
static func vestir_em_pe(g: Node, manto: Material, pele: Material) -> void:
	var queimado := _mat_queimado()
	# barra da batina queimada e rasgada (tiras penduradas)
	var barra := Node3D.new()
	barra.name = "BarraQueimada"
	g._visual.add_child(barra)
	g._stand_parts.append(barra)
	for i in range(14):
		var a := TAU * i / 14.0 + 0.2 * sin(i * 3.1)
		var comp := 0.12 + 0.14 * absf(sin(i * 2.3))
		var m := _caixa(barra, queimado, Vector3(0.12, comp, 0.02), Vector3(sin(a) * 0.5, 0.09 - comp * 0.5, cos(a) * 0.5))
		m.rotation.y = a
		m.rotation.x = 0.12 * sin(i * 1.7)
	var cabecas = g._head_meshes
	if not (cabecas is Array) or cabecas.is_empty():
		return
	var rosto: Node3D = cabecas[0]
	match forma:
		"esticado":
			# uma trinca fina começando na testa e descendo pelo olho (o rosto já é de "louça")
			var preto := _mat_preto()
			var pontos := [Vector2(0.03, 0.17), Vector2(0.05, 0.11), Vector2(0.035, 0.07), Vector2(0.075, 0.02), Vector2(0.065, -0.05)]
			for i in range(pontos.size() - 1):
				_risco(rosto, preto, pontos[i], pontos[i + 1], 0.2, 0.006)
			_risco(rosto, preto, Vector2(0.05, 0.11), Vector2(0.1, 0.13), 0.2, 0.005)
		"sem_rosto":
			# sorriso fechado comprido demais
			var preto2 := _mat_preto()
			var ant := Vector2(-0.13, -0.035)
			for i in range(1, 9):
				var x := -0.13 + 0.26 * i / 8.0
				var p := Vector2(x, -0.075 + 0.05 * pow(absf(x) / 0.13, 2.0))
				_risco(rosto, preto2, ant, p, 0.2, 0.007)
				ant = p
		"rastejante":
			# manchas de queimado na batina
			for i in range(6):
				var a := TAU * i / 6.0
				var mm := _caixa(barra, queimado, Vector3(0.16, 0.22, 0.02), Vector3(sin(a) * 0.4, 0.5 + 0.25 * sin(i * 1.3), cos(a) * 0.4))
				mm.rotation.y = a

# --- 0. MAGRO (modelo 3D) -------------------------------------------------------
const CENA_MAGRO := "res://assets/monstro/monstro.glb"
const CLIPES_LOOP := ["parado", "andar", "correr"]
# m/s em que cada clipe casa com o chão (passada / tempo de apoio, do tools/rig_padre_monstro.py).
const VEL_ANDAR := 1.6
const VEL_CORRER := 5.3
# órbitas, no espaço do modelo (frente +Z, cima +Y)
const OLHOS_MAGRO := [Vector3(-0.06, 1.867, 0.617), Vector3(0.08, 1.867, 0.612)]
const OLHOS_HUMANO := [Vector3(-0.0997, 1.868, 0.164), Vector3(-0.0116, 1.88, 0.152)]

static func _magro(g: Node, raiz: Node3D) -> bool:
	var cena = load(CENA_MAGRO) if ResourceLoader.exists(CENA_MAGRO) else null
	if not (cena is PackedScene):
		return false
	var m := (cena as PackedScene).instantiate() as Node3D
	m.name = "Magro"
	m.rotation.y = PI   # o modelo olha para +Z; a frente do padre é -Z
	raiz.add_child(m)
	_tom(m, Color(0.66, 0.63, 0.6), 0.15)
	var ap := m.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if ap:
		for n in CLIPES_LOOP:
			if ap.has_animation(n):
				ap.get_animation(n).loop_mode = Animation.LOOP_LINEAR
		ap.play("parado")
		raiz.set_meta("anim", ap)
	# cabeça: segue o osso (o resto do jogo lê g._creature_head / g._head)
	var esqs := m.find_children("*", "Skeleton3D", true, false)
	if not esqs.is_empty():
		var sk := esqs[0] as Skeleton3D
		var cab := _preso(sk, "cabeca", "CabecaMagro")
		g._creature_head = cab
		raiz.set_meta("brasa", _olhos_brasa(sk, cab, OLHOS_MAGRO, 0.009))
		# boca, cabeça, tronco torto/inclinado e estalos por cima da animação
		var mod := SkeletonModifier3D.new()
		mod.set_script(preload("res://scripts/monstro_mod.gd"))
		mod.name = "AjusteMonstro"
		sk.add_child(mod)
		raiz.set_meta("mod", mod)
	else:
		g._creature_head = _no(raiz, Vector3(0, 1.8, -0.4))
	g._creature_jaw = null
	return true

static func _preso(sk: Skeleton3D, osso: String, nome: String) -> BoneAttachment3D:
	var cab := BoneAttachment3D.new()
	cab.name = nome
	cab.bone_name = osso
	sk.add_child(cab)
	return cab

# Tom e brilho do modelo: sem isso a lanterna de perto estoura a pele clara
static func _tom(m: Node, cor: Color, brilho: float) -> void:
	for mi in m.find_children("*", "MeshInstance3D", true, false):
		var mt = (mi as MeshInstance3D).mesh.surface_get_material(0)
		if mt is StandardMaterial3D:
			var s := mt as StandardMaterial3D
			s.albedo_color = cor
			s.metallic = 0.0
			s.metallic_specular = brilho
			s.roughness = 0.95

# Dois pontos de brasa presos na cabeça; a cor do material é o brilho (preto = apagado)
static func _olhos_brasa(sk: Skeleton3D, cab: Node3D, pos: Array, raio: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color.BLACK
	var esf := SphereMesh.new()
	esf.radius = raio
	esf.height = raio * 2.0
	esf.radial_segments = 8
	esf.rings = 4
	var inv := sk.get_bone_global_rest(sk.find_bone("cabeca")).affine_inverse()
	for p in pos:
		var o := MeshInstance3D.new()
		o.name = "Brasa"
		o.mesh = esf
		o.material_override = mat
		o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		o.position = inv * (p as Vector3)
		cab.add_child(o)
	return mat

# Escolhe o clipe pelo que o padre está fazendo (roda em todos os PCs: só usa o que todos sabem)
static func _animar_magro(g: Node, cb: float) -> void:
	var raiz: Node3D = g._creature_root
	g._visual.position.y = 0.0
	g._visual.rotation = Vector3.ZERO
	g._visual.scale = Vector3.ONE
	# chegando da troca: começa esticado e fino, assenta no tamanho certo
	var k := clampf((cb - 0.5) * 2.0, 0.0, 1.0)
	var esc: Vector3 = raiz.get_meta("escala", Vector3.ONE)
	raiz.scale = esc * Vector3(0.7, 1.45, 0.7).lerp(Vector3.ONE, k * k * (3.0 - 2.0 * k))
	var ap = raiz.get_meta("anim", null)
	if ap is AnimationPlayer:
		var vel: float = g._anim_speed
		var quer := "parado"
		var ritmo := 1.0
		if g._stun_vis > 0.0:
			quer = "atordoado"
		elif g._grin_t > 0.0:
			quer = "atacar"
		elif vel > 3.3:
			quer = "correr"
			ritmo = clampf(vel / VEL_CORRER, 0.6, 1.4)
		elif vel > 0.35:
			quer = "andar"
			# ritmo constante = velocidade / passo do clipe (o "acelera e trava" fazia o pé patinar)
			ritmo = clampf(vel / VEL_ANDAR, 0.5, 2.0)
		var a := ap as AnimationPlayer
		var uma_vez: String = raiz.get_meta("uma_vez", "")
		if quer in CLIPES_LOOP:
			raiz.set_meta("uma_vez", "")
			if a.current_animation != quer:
				a.play(quer, 0.25)
			a.speed_scale = ritmo
		elif uma_vez != quer:
			# atacar/atordoado tocam uma vez e ficam no último quadro até mudar de estado
			raiz.set_meta("uma_vez", quer)
			a.play(quer, 0.15)
			a.speed_scale = 1.0
	_ajustar_magro(g, raiz, cb)
	# brasas no fundo das órbitas: acendem devagar depois de virar bicho, mais fortes na perseguição
	var br = raiz.get_meta("brasa", null)
	if br is StandardMaterial3D:
		var kb: float = move_toward(float(raiz.get_meta("brasa_k", 0.0)), (1.0 if g._anim_speed > 3.3 else 0.45) if cb >= 0.99 else 0.0, g.get_process_delta_time() * 0.7)
		raiz.set_meta("brasa_k", kb)
		(br as StandardMaterial3D).albedo_color = Color(0.9, 0.1, 0.03) * kb
	var cab: Node3D = g._creature_head
	if g._head and cab:
		g._head.position = g._visual.to_local(cab.global_position)
		g._head.rotation = Vector3.ZERO

# Rodada 10: o que o AnimationPlayer não faz (monstro_mod.gd mexe nos ossos)
#   transformação: 2,6 s de estalos, cabeça jogada para trás e boca escancarada (grito)
#   andar: torto e arrastado, cabeça deitada; parado: vira a cabeça aos trancos, escutando
#   correr: tronco inclinado para a frente, cabeça erguida olhando a presa
#   grito (perseguição, ambiente, captura) e ataque: boca aberta
static func _ajustar_magro(g: Node, raiz: Node3D, cb: float) -> void:
	var mod = raiz.get_meta("mod", null)
	if mod == null or not is_instance_valid(mod):
		return
	var dt: float = g.get_process_delta_time()
	var t: float = g._anim_t
	var vel: float = g._anim_speed
	var nasc: float = raiz.get_meta("t_bicho", 0.0) + dt if cb >= 0.5 else 0.0
	raiz.set_meta("t_bicho", nasc)
	var boca := 0.06 + 0.04 * sin(t * 0.7)       # respira de boca entreaberta
	var giro := 0.0
	var incl := 0.0
	var baixa := 0.0
	var inclinar := 0.0
	var torto := 0.0
	var estalo := 0.0
	if nasc < 2.6:
		# acordando: estala, joga a cabeça para trás e grita
		estalo = 1.0 - nasc / 2.6
		baixa = -0.45 * smoothstep(0.2, 0.7, nasc) * (1.0 - smoothstep(2.0, 2.6, nasc))
		boca = maxf(boca, smoothstep(0.3, 0.6, nasc) * (1.0 - smoothstep(2.1, 2.6, nasc)))
	elif g._stun_vis > 0.0:
		incl = 0.3
	elif vel > 3.3:
		inclinar = 0.03                            # o clipe já corre de quatro (mais que isso, os dedos entram no chão)
		baixa = -0.18                              # cabeça erguida para olhar para frente
		torto = 0.02 * sin(t * 1.7)
	elif vel > 0.35:
		# rodada 11: bem menos torto (antes 0,13 de lado + cabeça deitada 0,22 parecia quebrado)
		torto = 0.035 + 0.015 * sin(t * 1.1)
		incl = 0.07 + 0.03 * sin(t * 0.6)
		giro = 0.08 * sin(t * 0.35)
	else:
		# parado escutando: a cabeça vira aos trancos para um ponto e fica lá
		var prox: float = raiz.get_meta("giro_t", 0.0) - dt
		if prox <= 0.0:
			prox = randf_range(0.8, 2.2)
			raiz.set_meta("giro_alvo", randf_range(-1.1, 1.1))
		raiz.set_meta("giro_t", prox)
		giro = raiz.get_meta("giro_alvo", 0.0)
		incl = 0.28
		torto = 0.08
	if g._boca_t > 0.0 or g._grin_t > 0.0:
		boca = 1.0
		baixa = minf(baixa, -0.2)
	# suaviza (a cabeça do "parado" vira rápido: tranco)
	var k_giro := 1.0 - exp(-(9.0 if vel <= 0.35 else 3.0) * dt)
	var k := 1.0 - exp(-6.0 * dt)
	mod.giro_cab = lerpf(mod.giro_cab, giro, k_giro)
	mod.incl_cab = lerpf(mod.incl_cab, incl, k)
	mod.baixa_cab = lerpf(mod.baixa_cab, baixa, k)
	mod.inclinar = lerpf(mod.inclinar, inclinar, k)
	mod.torto = lerpf(mod.torto, torto, k)
	mod.boca = lerpf(mod.boca, boca, 1.0 - exp(-14.0 * dt))
	mod.estalo = estalo

# --- 1. ESTICADO --------------------------------------------------------------
static func _esticado(g: Node, raiz: Node3D, manto: Material, pele: Material) -> void:
	raiz.scale = Vector3.ONE * 0.88
	var queimado := _mat_queimado()
	var porcelana := _mat_porcelana()
	var preto := _mat_preto()
	var olho := _mat_olho()
	var dente := _mat_dente()
	var manga := _manter(manto)
	# saia da batina (rasgada, em tiras) e pernas finas por baixo
	_cil(raiz, manto, 0.2, 0.34, 0.6, Vector3(0, 0.98, 0.04))
	for i in range(12):
		var a := TAU * i / 12.0
		var comp := 0.25 + 0.3 * absf(sin(i * 2.7))
		var t := _caixa(raiz, queimado, Vector3(0.13, comp, 0.02), Vector3(sin(a) * 0.32, 0.7 - comp * 0.5, cos(a) * 0.32 + 0.04))
		t.rotation.y = a
		t.rotation.x = 0.1 * sin(i * 1.9)
	for s in [-1.0, 1.0]:
		var pv := _no(raiz, Vector3(s * 0.12, 1.2, 0.05))
		_cil(pv, pele, 0.05, 0.04, 0.72, Vector3(0, -0.36, 0))
		var ct := _no(pv, Vector3(0, -0.72, 0))
		_cil(ct, pele, 0.04, 0.03, 0.68, Vector3(0, -0.34, 0))
		_caixa(ct, pele, Vector3(0.07, 0.035, 0.26), Vector3(0, -0.69, -0.08))
		g._creature_limbs.append({"pivo": pv, "cot": ct, "fase": 0.0 if s < 0 else PI, "base": 0.0, "tipo": "perna"})
	# tronco curvado para a frente (pivô no quadril)
	var tronco := _no(raiz, Vector3(0, 1.2, 0.05))
	tronco.name = "Tronco"
	tronco.rotation.x = -0.42
	_cil(tronco, manto, 0.12, 0.21, 1.05, Vector3(0, 0.52, 0))
	# ombros caídos e estreitos, corcunda nas costas
	for s in [-1.0, 1.0]:
		var o := _esf(tronco, manto, 0.11, 0.2, Vector3(s * 0.17, 0.98, 0.02))
		o.scale = Vector3(1.0, 0.8, 1.0)
	var corc := _esf(tronco, manto, 0.2, 0.3, Vector3(0, 0.95, 0.1))
	corc.scale = Vector3(1.1, 0.9, 0.9)
	# colarinho branco (o mesmo padre), encardido
	_cil(tronco, _mat_colarinho(), 0.06, 0.07, 0.05, Vector3(0, 1.06, -0.08))
	# pescoço projetado para a frente e para baixo (a cabeça pende)
	var pesc := _cil(tronco, pele, 0.04, 0.055, 0.34, Vector3(0, 1.12, -0.2))
	pesc.rotation.x = -1.15
	# cabeça
	var cab := _no(tronco, Vector3(0, 1.2, -0.4))
	g._creature_head = cab
	var mascara := _esf(cab, porcelana, 0.15, 0.34, Vector3(0, 0.035, 0))   # termina na boca: o queixo é outra peça
	mascara.scale = Vector3(0.82, 1.0, 0.8)
	mascara.set_meta("porcelana", true)
	var capuz := _esf(cab, manga, 0.17, 0.42, Vector3(0, 0.04, 0.07))
	capuz.scale = Vector3(1.02, 1.08, 0.95)
	capuz.set_meta("manter", true)
	for s in [-1.0, 1.0]:
		# órbita em fenda, caída para fora (olhar cansado e vazio)
		var orb := _esf(cab, preto, 0.03, 0.05, Vector3(s * 0.05, 0.04, -0.106))
		orb.scale = Vector3(1.35, 0.55, 0.55)
		orb.rotation.z = -s * 0.25
		_esf(cab, olho, 0.016, 0.03, Vector3(s * 0.05, 0.039, -0.1))
	# boca: rasgo fino; o queixo de porcelana é a mandíbula (abre e mostra o escuro e os dentes)
	var goela := _esf(cab, preto, 0.065, 0.1, Vector3(0, -0.13, -0.05))
	goela.scale = Vector3(1.0, 0.9, 0.9)   # escuro da boca (só aparece com o queixo aberto)
	for i in range(6):
		var d := _cil(cab, dente, 0.006, 0.0, 0.03 + 0.01 * (i % 2), Vector3(-0.035 + i * 0.014, -0.115, -0.1))
		d.rotation.z = 0.12 * sin(i * 2.1)
	var mand := _no(cab, Vector3(0, -0.03, 0.05))   # dobradiça atrás, perto da orelha
	g._creature_jaw = mand
	var queixo := _esf(mand, porcelana, 0.1, 0.12, Vector3(0, -0.095, -0.115))
	queixo.scale = Vector3(0.95, 0.75, 0.8)
	queixo.set_meta("porcelana", true)
	for i in range(6):
		_cil(mand, dente, 0.0, 0.007, 0.03 + 0.01 * (i % 2), Vector3(-0.035 + i * 0.014, -0.065, -0.18))
	# braços compridos até os joelhos, dedos longos
	for s in [-1.0, 1.0]:
		var pv := _no(tronco, Vector3(s * 0.2, 0.95, 0))
		_cil(pv, manga, 0.055, 0.045, 0.78, Vector3(0, -0.39, 0))
		var ct := _no(pv, Vector3(0, -0.78, 0))
		_cil(ct, pele, 0.035, 0.025, 0.8, Vector3(0, -0.4, 0))
		_mao(ct, pele, Vector3(0, -0.8, 0), 0.24)
		g._creature_limbs.append({"pivo": pv, "cot": ct, "fase": 0.0 if s > 0 else PI, "base": s * 0.06, "base_x": 0.5, "base_cot": 0.2, "tipo": "braco"})
	raiz.set_meta("incl", 0.5)
	raiz.set_meta("cab_x", 0.75)    # rosto erguido: olha para cima, para quem está na frente

# --- 2. SEM ROSTO -------------------------------------------------------------
static func _sem_rosto(g: Node, raiz: Node3D, manto: Material, pele: Material) -> void:
	raiz.scale = Vector3.ONE * 0.95
	var queimado := _mat_queimado()
	var preto := _mat_preto()
	var olho := _mat_olho()
	var dente := _mat_dente()
	var manga := _manter(manto)
	_cil(raiz, manto, 0.22, 0.4, 0.75, Vector3(0, 0.9, 0.06))
	for i in range(10):
		var a := TAU * i / 10.0
		var comp := 0.2 + 0.25 * absf(sin(i * 1.9))
		var t := _caixa(raiz, queimado, Vector3(0.15, comp, 0.02), Vector3(sin(a) * 0.37, 0.55 - comp * 0.5, cos(a) * 0.37 + 0.06))
		t.rotation.y = a
	for s in [-1.0, 1.0]:
		var pv := _no(raiz, Vector3(s * 0.13, 1.05, 0.06))
		_cil(pv, pele, 0.06, 0.045, 0.62, Vector3(0, -0.31, 0))
		var ct := _no(pv, Vector3(0, -0.62, 0))
		_cil(ct, pele, 0.045, 0.035, 0.6, Vector3(0, -0.3, 0))
		_caixa(ct, pele, Vector3(0.08, 0.04, 0.24), Vector3(0, -0.61, -0.07))
		g._creature_limbs.append({"pivo": pv, "cot": ct, "fase": 0.0 if s < 0 else PI, "base": 0.0, "tipo": "perna"})
	var tronco := _no(raiz, Vector3(0, 1.05, 0.06))
	tronco.name = "Tronco"
	tronco.rotation.x = -0.6
	_cil(tronco, manto, 0.17, 0.25, 0.95, Vector3(0, 0.47, 0))
	var corcunda := _esf(tronco, manto, 0.26, 0.4, Vector3(0, 0.85, 0.1))
	corcunda.scale = Vector3(1.3, 0.9, 1.0)
	_cil(tronco, _mat_colarinho(), 0.07, 0.08, 0.05, Vector3(0, 1.02, -0.06))
	var pesc := _cil(tronco, pele, 0.05, 0.065, 0.3, Vector3(0, 1.12, -0.12))
	pesc.rotation.x = -0.7
	var cab := _no(tronco, Vector3(0, 1.28, -0.28))
	g._creature_head = cab
	var ovo := _esf(cab, pele, 0.17, 0.46, Vector3.ZERO)
	ovo.scale = Vector3(0.9, 1.0, 0.9)
	# olhos minúsculos e fundos, bem no alto da cabeça
	for s in [-1.0, 1.0]:
		var orb := _esf(cab, preto, 0.014, 0.024, Vector3(s * 0.035, 0.12, -0.132))
		orb.scale = Vector3(1.0, 1.3, 0.6)
		_esf(cab, olho, 0.009, 0.018, Vector3(s * 0.035, 0.12, -0.128))
	# sorriso de orelha a orelha: lábio de cima fixo, de baixo na mandíbula
	var n := 11
	for i in range(n):
		var u := -1.0 + 2.0 * i / float(n - 1)
		var x := u * 0.14
		var y := -0.06 + 0.06 * u * u
		var z := -0.15 * sqrt(maxf(0.0, 1.0 - u * u * 0.85)) - 0.005
		var b := _caixa(cab, preto, Vector3(0.03, 0.016, 0.03), Vector3(x, y, z))
		b.rotation.y = -u * 1.0
		var d := _cil(cab, dente, 0.005, 0.003, 0.018, Vector3(x, y + 0.004, z - 0.004))
		d.rotation.y = -u * 1.0
	var mand := _no(cab, Vector3(0, -0.06, -0.02))
	g._creature_jaw = mand
	for i in range(n):
		var u := -1.0 + 2.0 * i / float(n - 1)
		var x := u * 0.135
		var y := -0.018 + 0.06 * u * u
		var z := -0.14 * sqrt(maxf(0.0, 1.0 - u * u * 0.85)) - 0.01
		var b := _caixa(mand, preto, Vector3(0.03, 0.014, 0.03), Vector3(x, y, z))
		b.rotation.y = -u * 1.0
		b.set_meta("manter", true)
		var d := _cil(mand, dente, 0.003, 0.005, 0.016, Vector3(x, y + 0.008, z - 0.004))
		d.rotation.y = -u * 1.0
	for s in [-1.0, 1.0]:
		var pv := _no(tronco, Vector3(s * 0.3, 0.85, 0))
		_cil(pv, manga, 0.065, 0.05, 0.72, Vector3(0, -0.36, 0))
		var ct := _no(pv, Vector3(0, -0.72, 0))
		_cil(ct, pele, 0.04, 0.03, 0.78, Vector3(0, -0.39, 0))
		_mao(ct, pele, Vector3(0, -0.78, 0), 0.22)
		g._creature_limbs.append({"pivo": pv, "cot": ct, "fase": 0.0 if s > 0 else PI, "base": s * 0.15, "base_x": 0.55, "base_cot": 0.1, "tipo": "braco"})
	raiz.set_meta("incl", 0.2)
	raiz.set_meta("cab_x", 0.5)

# --- 3. RASTEJANTE ------------------------------------------------------------
static func _rastejante(g: Node, raiz: Node3D, manto: Material, pele: Material) -> void:
	raiz.scale = Vector3.ONE * 1.1
	var queimado := _mat_queimado()
	var preto := _mat_preto()
	var olho := _mat_olho()
	var dente := _mat_dente()
	# tronco de barriga para cima (ponte), batina queimada colada
	var tronco := _cil(raiz, queimado, 0.2, 0.24, 1.0, Vector3(0, 0.72, 0.05))
	tronco.rotation.x = PI / 2.0 + 0.12
	tronco.set_meta("manter", true)
	var peito := _esf(raiz, pele, 0.22, 0.3, Vector3(0, 0.82, -0.3))
	peito.scale = Vector3(1.2, 0.7, 1.1)
	for i in range(4):
		_caixa(raiz, pele, Vector3(0.3 - i * 0.02, 0.025, 0.035), Vector3(0, 0.9, -0.42 + i * 0.09))   # costelas
	# pescoço dobrado para baixo e cabeça de ponta-cabeça na frente
	var pesc := _cil(raiz, pele, 0.055, 0.07, 0.45, Vector3(0, 0.62, -0.68))
	pesc.rotation.x = 0.9
	var cab := _no(raiz, Vector3(0, 0.46, -0.86))
	g._creature_head = cab
	var cr := _esf(cab, pele, 0.17, 0.4, Vector3.ZERO)
	cr.scale = Vector3(0.85, 1.0, 0.85)
	for s in [-1.0, 1.0]:
		var orb := _esf(cab, preto, 0.028, 0.05, Vector3(s * 0.055, -0.04, -0.125))
		orb.scale = Vector3(1.3, 0.6, 0.55)
		_esf(cab, olho, 0.02, 0.04, Vector3(s * 0.06, -0.04, -0.12))
	_caixa(cab, preto, Vector3(0.12, 0.08, 0.06), Vector3(0, 0.07, -0.11))
	for i in range(7):
		_cil(cab, dente, 0.0, 0.009, 0.04, Vector3(-0.045 + i * 0.015, 0.03, -0.13))
	var mand := _no(cab, Vector3(0, 0.08, -0.03))
	g._creature_jaw = mand
	var queixo := _esf(mand, pele, 0.09, 0.12, Vector3(0, 0.05, -0.05))
	queixo.scale = Vector3(1.0, 0.7, 0.85)
	for i in range(6):
		_cil(mand, dente, 0.009, 0.0, 0.035, Vector3(-0.04 + i * 0.016, 0.0, -0.1))
	# quatro membros grossos com as juntas ao contrário (cotovelo/joelho para cima)
	var pts := [Vector3(-0.27, 0.78, -0.38), Vector3(0.27, 0.78, -0.38), Vector3(-0.24, 0.72, 0.48), Vector3(0.24, 0.72, 0.48)]
	for idx in range(4):
		var lado: float = -1.0 if idx % 2 == 0 else 1.0
		var pv := _no(raiz, pts[idx])
		var base_z := lado * 0.75
		pv.rotation.z = base_z
		_cil(pv, queimado, 0.07, 0.06, 0.55, Vector3(0, 0.27, 0)).set_meta("manter", true)
		var ct := _no(pv, Vector3(0, 0.55, 0))
		ct.rotation.z = lado * 2.4
		_cil(ct, pele, 0.055, 0.04, 0.95, Vector3(0, 0.47, 0))
		_mao(ct, pele, Vector3(0, 0.95, 0), 0.16, true)
		g._creature_limbs.append({"pivo": pv, "cot": ct, "fase": 0.0 if idx % 3 == 0 else PI, "base": base_z, "base_cot_z": lado * 2.4, "tipo": "pata"})
	raiz.set_meta("incl", PI)
	raiz.set_meta("cab_x", -0.2)

# ------------------------------------------------------------------------------
# ANIMAÇÃO (roda em todos os PCs, chamada pelo ghost._process)
# ------------------------------------------------------------------------------
# Velocidade da troca padre <-> bicho
static func blend(atual: float, bicho: bool, delta: float) -> float:
	return move_toward(atual, 1.0 if bicho else 0.0, delta / TRANSICAO)

# Em pé, durante a troca: o padre estica, afina e treme antes de virar bicho
static func esticar(g: Node, cb: float) -> void:
	var k := clampf(cb * 2.0, 0.0, 1.0)
	k = k * k
	g._visual.scale = Vector3(1.0 - 0.3 * k, 1.0 + 0.45 * k, 1.0 - 0.3 * k)
	g._visual.rotation.z += sin(g._anim_t * 37.0) * 0.06 * k

static func animar(g: Node, delta: float, anda: float, cb: float) -> void:
	if forma == "magro":
		_animar_magro(g, cb)
		return
	var raiz: Node3D = g._creature_root
	var t: float = g._anim_t
	g._visual.position.y = 0.0
	g._visual.rotation = Vector3.ZERO
	# chegando da troca: começa esticado e fino, assenta no tamanho certo
	var k := clampf((cb - 0.5) * 2.0, 0.0, 1.0)
	var esc: Vector3 = raiz.get_meta("escala", Vector3.ONE)
	var est := Vector3(0.7, 1.45, 0.7).lerp(Vector3.ONE, k * k * (3.0 - 2.0 * k))
	g._visual.scale = Vector3.ONE
	raiz.scale = esc * est
	var passo := t * 2.2
	var rast := forma == "rastejante"
	if rast:
		raiz.position.y = -0.1 + sin(passo * 2.0) * 0.03 * anda
		raiz.rotation.z = sin(passo) * 0.05 * anda
	else:
		raiz.position.y = absf(sin(passo)) * 0.035 * anda - 0.02
		raiz.rotation.z = sin(passo) * 0.04 * anda
	for l in g._creature_limbs:
		var pv: Node3D = l["pivo"]
		var ct: Node3D = l["cot"]
		var f: float = l["fase"]
		match l.get("tipo", "pata"):
			"perna":
				pv.rotation.x = sin(passo + f) * 0.5 * anda
				ct.rotation.x = -maxf(0.0, sin(passo + f + 1.3)) * 0.8 * anda - 0.06
			"braco":
				pv.rotation.x = l["base_x"] + sin(passo + f) * 0.22 * anda + sin(t * 0.9 + f) * 0.04
				pv.rotation.z = l["base"]
				ct.rotation.x = l["base_cot"] + sin(t * 1.3 + f) * 0.05
			_:
				pv.rotation.x = sin(passo + f) * 0.6 * (0.25 + anda)
				pv.rotation.z = l["base"] + sin(passo + f + 1.2) * 0.12 * anda
				ct.rotation.z = l["base_cot_z"] - signf(l["base"]) * maxf(0.0, sin(passo + f + 1.2)) * 0.5 * anda
	var cab: Node3D = g._creature_head
	var mand: Node3D = g._creature_jaw
	var incl: float = raiz.get_meta("incl", 0.0)
	var cab_x: float = raiz.get_meta("cab_x", 0.0)
	# tranco de vez em quando (a cabeça dá um estalo e volta)
	var tranco := 0.0
	var ciclo := fmod(t, 4.3)
	if ciclo < 0.12:
		tranco = sin(ciclo / 0.12 * PI) * 0.22
	if g._grin_t > 0.0:
		# encarando: cabeça parada, mais deitada, boca abre devagar
		cab.rotation = Vector3(cab_x - 0.1, 0.0, incl + (0.25 if not rast else 0.0))
		if mand:
			mand.rotation.x = _boca_aberta(1.0)
	else:
		cab.rotation = Vector3(cab_x + sin(t * 1.1) * 0.04, sin(t * 0.45) * 0.2, incl + sin(t * 0.37) * 0.06 + tranco)
		if mand:
			mand.rotation.x = _boca_aberta(0.3 + 0.3 * (0.5 + 0.5 * sin(t * 0.8)) * (0.5 + anda))
	if g._head:
		g._head.position = g._visual.to_local(cab.global_position)
		g._head.rotation = cab.rotation

static func _boca_aberta(a: float) -> float:
	match forma:
		"sem_rosto":
			return -0.35 * a
		"rastejante":
			return 0.8 * a
		_:
			return -0.5 * a

# ------------------------------------------------------------------------------
# PEÇAS E MATERIAIS
# ------------------------------------------------------------------------------
static func _no(pai: Node3D, pos: Vector3) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	pai.add_child(n)
	return n

static func _cil(pai: Node3D, mat: Material, topo: float, base: float, alt: float, pos: Vector3) -> MeshInstance3D:
	var m := CylinderMesh.new()
	m.top_radius = topo
	m.bottom_radius = base
	m.height = alt
	m.radial_segments = 7
	m.rings = 1
	var n := MeshInstance3D.new()
	n.mesh = m
	n.material_override = mat
	n.position = pos
	pai.add_child(n)
	return n

static func _esf(pai: Node3D, mat: Material, raio: float, alt: float, pos: Vector3) -> MeshInstance3D:
	var m := SphereMesh.new()
	m.radius = raio
	m.height = alt
	m.radial_segments = 10
	m.rings = 6
	var n := MeshInstance3D.new()
	n.mesh = m
	n.material_override = mat
	n.position = pos
	pai.add_child(n)
	return n

static func _caixa(pai: Node3D, mat: Material, tam: Vector3, pos: Vector3) -> MeshInstance3D:
	var m := BoxMesh.new()
	m.size = tam
	var n := MeshInstance3D.new()
	n.mesh = m
	n.material_override = mat
	n.position = pos
	pai.add_child(n)
	return n

# Mão: palma + 4 dedos compridos + polegar (pendurada para baixo, ou para cima se `cima`)
static func _mao(pai: Node3D, pele: Material, pos: Vector3, dedo: float, cima: bool = false) -> void:
	var s := 1.0 if cima else -1.0
	var mao := _no(pai, pos)
	_caixa(mao, pele, Vector3(0.075, 0.1, 0.03), Vector3(0, s * 0.05, 0))
	for i in range(4):
		var d := _cil(mao, pele, 0.011, 0.007, dedo * (0.85 + 0.15 * float(i % 3 != 0)), Vector3(-0.03 + i * 0.02, s * (0.1 + dedo * 0.45), -0.005 * i))
		d.rotation.z = (i - 1.5) * 0.08
		d.rotation.x = 0.15
	var pol := _cil(mao, pele, 0.012, 0.008, dedo * 0.5, Vector3(0.05, s * 0.07, -0.02))
	pol.rotation.z = -0.6 * s

# Risco fino colado na superfície da cabeça em pé (esfera de raio r, em coords locais)
static func _risco(rosto: Node3D, mat: Material, a: Vector2, b: Vector2, r: float, larg: float) -> void:
	var meio := (a + b) * 0.5
	var z := -sqrt(maxf(0.0, r * r - meio.x * meio.x - meio.y * meio.y)) - 0.003
	var d := b - a
	var m := _caixa(rosto, mat, Vector3(larg, d.length() + larg, 0.004), Vector3(meio.x, meio.y, z))
	m.rotation.z = atan2(-d.x, d.y)
	m.set_meta("manter", true)

static func _manter(m: Material) -> Material:
	return m

static func _mat_preto() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.012, 0.006, 0.006)
	m.roughness = 1.0
	m.metallic_specular = 0.0
	return m

static func _mat_olho() -> StandardMaterial3D:
	# esfera "emissiva" pequena: o olhos_padre.gd troca pela brasa fosca (sem brilho)
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.3, 0.035, 0.02)
	m.emission_enabled = true
	m.emission = Color(0.3, 0.035, 0.02)
	m.emission_energy_multiplier = 0.0
	return m

static func _mat_dente() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = COR_DENTE
	return m

static func _mat_colarinho() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.62, 0.6, 0.55)
	m.roughness = 0.8
	return m

static func _mat_porcelana() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = _porcelana_tex()
	m.albedo_color = Color(0.62, 0.6, 0.56)
	m.roughness = 0.45
	m.metallic_specular = 0.45
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	return m

static func _mat_queimado() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = _queimado_tex()
	m.albedo_color = Color.WHITE
	m.roughness = 1.0
	m.uv1_triplanar = true
	m.uv1_scale = Vector3.ONE * 2.5
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	return m

# Porcelana encardida com trincas pretas (pintada por código, 256 px, uma vez só)
static func _porcelana_tex() -> Texture2D:
	if _tex_porcelana:
		return _tex_porcelana
	var n := 256
	var img := Image.create(n, n, false, Image.FORMAT_RGB8)
	var ruido := FastNoiseLite.new()
	ruido.seed = 13
	ruido.frequency = 0.02
	for y in range(n):
		for x in range(n):
			var v := 0.5 + 0.5 * ruido.get_noise_2d(x, y)
			var c := Color(0.92, 0.9, 0.85).lerp(Color(0.62, 0.58, 0.5), v * v)
			img.set_pixel(x, y, c)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	# trincas: caminhos tortos que se ramificam (o rosto fica na faixa do meio da textura)
	var pilha := []
	for i in range(7):
		pilha.append([Vector2(rng.randf_range(60, 196), rng.randf_range(40, 216)), rng.randf_range(0, TAU), 60 + rng.randi_range(0, 60)])
	while not pilha.is_empty():
		var c = pilha.pop_back()
		var p: Vector2 = c[0]
		var ang: float = c[1]
		for k in range(int(c[2])):
			ang += rng.randf_range(-0.5, 0.5)
			p += Vector2(cos(ang), sin(ang)) * 1.5
			var xi := posmod(int(p.x), n)
			var yi := posmod(int(p.y), n)
			img.set_pixel(xi, yi, Color(0.05, 0.04, 0.04))
			img.set_pixel(posmod(xi + 1, n), yi, Color(0.25, 0.22, 0.2))
			if rng.randf() < 0.035 and pilha.size() < 40:
				pilha.append([p, ang + rng.randf_range(-1.2, 1.2), int(c[2] * 0.5)])
	_tex_porcelana = ImageTexture.create_from_image(img)
	return _tex_porcelana

static func _queimado_tex() -> Texture2D:
	if _tex_queimado:
		return _tex_queimado
	var r := NoiseTexture2D.new()
	var n := FastNoiseLite.new()
	n.noise_type = FastNoiseLite.TYPE_CELLULAR
	n.frequency = 0.04
	n.fractal_octaves = 3
	n.seed = 21
	r.noise = n
	r.width = 256
	r.height = 256
	r.seamless = true
	var gr := Gradient.new()
	gr.set_color(0, Color(0.02, 0.018, 0.016))
	gr.set_color(1, Color(0.09, 0.07, 0.06))
	gr.add_point(0.55, Color(0.045, 0.035, 0.03))
	gr.add_point(0.85, Color(0.16, 0.08, 0.05))
	r.color_ramp = gr
	_tex_queimado = r
	return r

# ------------------------------------------------------------------------------
# PADRE HUMANO (rodada 10): sentado no banco e levantando, antes de virar o queimado
# ------------------------------------------------------------------------------
# assets/padre/padre.glb: "Père Matthieu" (CC0), batina preta rasgada, careca, mãos juntas. Esqueleto e
# clipes por tools/rig_padre_monstro.py: sentado (respira, a cabeça estala), levantar (2,3 s: sobe e
# estala), em_pe (encara de frente). Os olhos acendem em brasa enquanto ele acorda.
# Sem o .glb, o ghost.gd usa o corpo antigo.
const CENA_HUMANO := "res://assets/padre/padre.glb"
const ESCALA_HUMANO := 0.95            # 1,9 m em pé
const DESCE_SENTADO := 0.2             # sentado, a origem do padre fica 0,2 m acima do chão

# (tela_fim.gd usa o mesmo tom)
static func tom_padre(m: Node) -> void:
	_tom(m, Color(0.55, 0.53, 0.52), 0.25)

static func construir_humano(g: Node) -> Node3D:
	var cena = load(CENA_HUMANO) if ResourceLoader.exists(CENA_HUMANO) else null
	if not (cena is PackedScene):
		return null
	var m := (cena as PackedScene).instantiate() as Node3D
	m.name = "PadreHumano"
	m.rotation.y = PI       # o modelo olha para +Z; a frente do padre é -Z
	m.scale = Vector3.ONE * ESCALA_HUMANO
	m.visible = false
	g._visual.add_child(m)
	tom_padre(m)
	var ap := m.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if ap:
		for n in ["sentado", "em_pe"]:
			if ap.has_animation(n):
				ap.get_animation(n).loop_mode = Animation.LOOP_LINEAR
		ap.play("sentado")
		m.set_meta("anim", ap)
	var esqs := m.find_children("*", "Skeleton3D", true, false)
	if not esqs.is_empty():
		var sk := esqs[0] as Skeleton3D
		var cab := _preso(sk, "cabeca", "CabecaHumano")
		m.set_meta("cabeca", cab)
		m.set_meta("brasa", _olhos_brasa(sk, cab, OLHOS_HUMANO, 0.008))
	return m

# Roda todo quadro enquanto o padre não é bicho. sb: 1 sentado, 0 em pé. cb: troca para bicho (0..0,5).
static func animar_humano(g: Node, h: Node3D, delta: float, sb: float, cb: float) -> void:
	var sentado := sb >= 0.5
	h.position.y = -DESCE_SENTADO * clampf(sb * 1.5 - 0.25, 0.0, 1.0)
	var ap = h.get_meta("anim", null)
	if ap is AnimationPlayer:
		var a := ap as AnimationPlayer
		if sentado:
			if a.current_animation != "sentado":
				a.play("sentado", 0.3)
		elif a.current_animation == "sentado" or a.current_animation == "":
			# acordou: levanta (mais rápido quando a cena de acordar é curta) e fica em pé dando trancos
			var dur: float = maxf(0.8, float(g.wake_duration))
			a.play("levantar", 0.1, clampf(2.3 / dur, 0.9, 1.3))
			a.queue("em_pe")
	# brasas: apagadas sentado; acendem durante a cena de acordar
	var mat = h.get_meta("brasa", null)
	if mat is StandardMaterial3D:
		var alvo := 0.0
		if not sentado:
			var dur2: float = maxf(0.1, float(g.wake_duration))
			var t: float = float(g._wake_timer_visual)
			alvo = clampf(1.0 - t / dur2, 0.15, 1.0)
		var k: float = move_toward(float(h.get_meta("brasa_k", 0.0)), alvo, delta * 0.9)
		h.set_meta("brasa_k", k)
		var pisca := 0.85 + 0.15 * sin(float(g._anim_t) * 9.0)
		(mat as StandardMaterial3D).albedo_color = Color(1.0, 0.25, 0.06) * (k * pisca)
		for o in (h.get_meta("cabeca") as Node3D).get_children():
			(o as Node3D).visible = k > 0.02
	# a cabeça do jogo (g._head: olhar, voz, sussurro) segue o osso
	var cab = h.get_meta("cabeca", null)
	if cab is Node3D and g._head:
		var c := cab as Node3D
		g._head.position = g._visual.to_local(c.global_position + c.global_basis.y.normalized() * 0.1)
		g._head.rotation = Vector3.ZERO
