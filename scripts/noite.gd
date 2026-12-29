extends Node

# ==============================================================================
# NOITE (Vigília): relógio, chamados, Observador e diretor de medo
# ==============================================================================
# O SERVIDOR decide tudo; os clientes só mostram (sons, luzes, HUD, Observador visual).
# O nó se chama "Noite" e fica ao lado do "Historia" (mesmo nome em todos os PCs, por causa
# dos RPCs). Só liga se a partida for iniciada em modo noite (iniciar()). Sem isso, não faz nada.
#
# Fluxo: 0h calma -> a cada badalada (1h..5h) nasce 1 chamado (2 se 3+ jogadores) -> 6h amanhece.
# Chamado não cumprido a tempo = "pressao" sobe (sinal pressao_mudou) e as luzes caem.
# Contrato com a casa (marcadores em grupos): ver docs/PLANO_VIGILIA.md, seção 20.

const Catalogo := preload("res://scripts/noite_catalogo.gd")
const Diretor := preload("res://scripts/diretor_medo.gd")
const ObsLogica := preload("res://scripts/observador_logica.gd")
const SoundBank := preload("res://scripts/sound_bank.gd")
const Interagivel := preload("res://scripts/interagivel.gd")
const ObsCena := preload("res://scenes/observador.tscn")
const BaldeMao := preload("res://scripts/balde_mao.gd")
const CasaVelorio := preload("res://scripts/casa_velorio.gd")

signal hora_mudou(hora: int)
signal chamado_novo(tipo: String)
signal chamado_concluido(tipo: String)
signal chamado_falhou(tipo: String)
signal amanheceu
signal pressao_mudou(nivel: int)
signal luzes_piscaram
signal evento_disparado(id: String, alvo: int)
signal mundo_pronto_sinal
signal cliente_pronto(peer: int)

const HORAS := 6
const PRIMEIRA_BADALADA := 60.0
const BADALADA := [210.0, 180.0, 150.0]   # segundos por hora (casual, médio, pesadelo)
const ALCANCE := 5.0
const REZAR_TEMPO := 8.0
const VEL_CORRENDO := 4.8                 # m/s (andar é 3,5; correr é 6)

var ativa: bool = false
var monta_casa: bool = false        # modo Vigília completo: troca o cemitério pela casa (menu "Nova noite")
var mundo_pronto: bool = false
var hora: int = 0
var t_noite: float = 0.0
var t_prox: float = PRIMEIRA_BADALADA
var semente: int = 0
var dificuldade: int = 1
var solo: bool = true
var regra: String = ""
var pressao: int = 0
var escala_tempo: float = 1.0
var chamados: Dictionary = {}       # tipo -> {restante, centro, extra, ...}
var info_teste: Array = []          # testes: jogadores falsos para o diretor (vazio = jogadores reais)

var diretor = Diretor.new()
var obs = ObsLogica.new()
var _fila: Array = []
var _rng := RandomNumberGenerator.new()
var _t_diretor: float = 0.0
var _obs_pos: Vector3 = Vector3.ZERO
var _agenda_obs: Dictionary = {}
var _rezar: Dictionary = {}
var _agua: Dictionary = {}          # peer -> tempo correndo com a água (-1 = sem água)
var _baldes: Array = []             # peers que todos já veem com o balde na mão
var _capela_apagada: bool = false   # velas da capela: apagam no chamado e só voltam quando ele é cumprido
var _pos_ant: Dictionary = {}
var _vel: Dictionary = {}
var _vel_t: Dictionary = {}
var _correndo_t: Dictionary = {}
var _barulho_cd: Dictionary = {}
var _sozinho_t: Dictionary = {}
var _vela_acesa: Dictionary = {}
var _fus_ordem: Array = []         # ordem certa dos fusíveis (0..2)
var _fus_prox := 0
var _esp_feitos: Dictionary = {}
var _ghost_provocado: bool = false
var _acordar_em: float = -1.0
const FOLGA_PADRE := 25.0           # segundos entre a 1ª badalada e o padre acordar

# Só cliente/visual
var _obs_no: Node3D = null
var _interativos: Dictionary = {}   # tipo -> Array de nós
var _hud: Label = null
var _hud_lista: Array = []          # [{nome, restante}]
var _hud_hora: int = 0
var _carregando: CanvasLayer = null

func _ready() -> void:
	_montar_hud()
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(func(id: int) -> void: cliente_pronto.emit(id))   # caiu carregando: solta a espera

# Pedido por argumento de linha de comando: godot -- --noite
static func modo_noite_pedido() -> bool:
	return "--noite" in OS.get_cmdline_user_args() or "--noite" in OS.get_cmdline_args() \
		or (Engine.has_meta("modo_noite") and Engine.get_meta("modo_noite") == true)

func _on_peer_connected(peer: int) -> void:
	# Com a casa: quem recebe o estado é o preparar_cliente (depois de montar o mundo lá)
	if ativa and multiplayer.is_server() and not monta_casa:
		_rpc_estado.rpc_id(peer, semente, regra, dificuldade, hora, _lista_hud())
		_enviar_chamados(peer)

# Quem entra no meio da noite vê os objetos dos chamados abertos, as velas já acesas e o Observador
func _enviar_chamados(peer: int) -> void:
	for tipo in chamados:
		_rpc_montar_chamado.rpc_id(peer, tipo, chamados[tipo]["centro"], chamados[tipo]["extra"])
		if tipo == "velas":
			for i in _vela_acesa:
				_rpc_vela.rpc_id(peer, i)
		if tipo == "espelhos":
			for i in _esp_feitos:
				_rpc_inter_off.rpc_id(peer, "espelhos", i)
		if tipo == "fusiveis":
			for k in _fus_prox:
				_rpc_inter_off.rpc_id(peer, "fusiveis", int(_fus_ordem[k]))
	if _capela_apagada:
		_rpc_capela.rpc_id(peer, false)
	_rpc_baldes.rpc_id(peer, _baldes)
	if obs.estado == ObsLogica.Estado.ENCARANDO:
		var j: Node3D = _jogador(obs.alvo)
		_rpc_obs_aparecer.rpc_id(peer, _obs_pos, j.global_position if j else _obs_pos + Vector3(0, 0, 1))

# ==============================================================================
# INÍCIO
# ==============================================================================

func iniciar(sem: int, dif: int, modo_solo: bool) -> void:
	if not multiplayer.is_server():
		return
	if monta_casa:
		await _montar_mundo()
		mundo_pronto = true
		mundo_pronto_sinal.emit()
	semente = sem if sem != 0 else randi() % 900000 + 100000
	dificuldade = clampi(dif, 0, 2)
	solo = modo_solo
	hora = 0
	t_noite = 0.0
	t_prox = PRIMEIRA_BADALADA
	pressao = 0
	chamados.clear()
	_rezar.clear()
	_agua.clear()
	_agenda_obs.clear()
	_ghost_provocado = false
	_rng.seed = semente + 99
	_fila = Catalogo.sortear_chamados(semente, 12)
	regra = Catalogo.sortear_regra(semente, 1 if solo else 2)
	diretor.iniciar(semente, dificuldade)
	obs = ObsLogica.new()
	ativa = true
	print("[NOITE] semente=%d dif=%d solo=%s regra=%s fila=%s" % [semente, dificuldade, solo, regra, _fila.slice(0, 6)])
	if monta_casa:
		_spawn_pilhas(PILHAS_INICIO[dificuldade])
		_spawn_pes_de_cabra()
	_rpc_estado.rpc(semente, regra, dificuldade, 0, [])

# ==============================================================================
# MUNDO: a casa no lugar do cemitério (só no modo Vigília completo)
# ==============================================================================

const CASA_OUVIDO := 0.4          # andar ~5,6 m, correr ~11 m (no cemitério era 14 e 28)
const PILHAS_INICIO := [9, 7, 5]
const PILHAS_POR_HORA := [2, 1, 1]

func _montar_mundo() -> void:
	_tela_carregando(true)
	await get_tree().process_frame
	await get_tree().process_frame
	var main: Node = get_parent()
	for nome in ["Cemiterio", "Abertura", "WorldEnvironment", "DirectionalLight3D", "VisualPolish"]:
		var n: Node = main.get_node_or_null(nome)
		if n:
			main.remove_child(n)
			n.free()
	var casa: Node = load("res://scenes/casa_velorio.tscn").instantiate()
	casa.name = "CasaVelorio"
	main.add_child(casa)
	# O padre patrulha pela rota da casa e dorme na cripta até a 1ª badalada
	for m in get_tree().get_nodes_in_group("rota_cacador"):
		m.add_to_group("patrol_points")
	var vigia := Marker3D.new()
	vigia.name = "VigiaPadre"
	casa.add_child(vigia)
	vigia.position = Vector3(-5.0, -3.2, -3.0)   # o padre nasce 0,2 acima do marcador: assim o pé fica no chão (-3,0)
	vigia.add_to_group("ghost_vigil")
	await get_tree().physics_frame
	await get_tree().physics_frame
	_montar_jaulas(main)
	var esc := Node3D.new()
	esc.set_script(preload("res://scripts/esconderijos_mundo.gd"))
	esc.set("modo_casa", true)
	main.add_child(esc)
	_tela_carregando(false)
	print("[NOITE] casa montada.")

# 4 jaulas no porão, encostadas em parede, em lugar livre e LONGE dos pontos de patrulha
# (senão o padre tenta andar para dentro delas) e do pé da escada. Varre por física.
func _montar_jaulas(main: Node) -> void:
	var espaco: PhysicsDirectSpaceState3D = get_viewport().world_3d.direct_space_state
	var rota: Array = get_tree().get_nodes_in_group("rota_cacador")
	var cand: Array[Dictionary] = []
	var dirs := [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)]
	var x := -9.0
	while x <= 9.0:
		var z := -7.0
		while z <= 7.0:
			var c := Vector3(x, -3.0, z)
			z += 0.5
			if not _caixa_livre(espaco, c + Vector3(0, 1.15, 0), Vector3(1.8, 2.1, 1.8)):
				continue
			# tem chão firme embaixo e laje por cima (é dentro do porão, não terra ao lado)
			var chao := PhysicsRayQueryParameters3D.create(c + Vector3(0, 0.4, 0), c + Vector3(0, -0.3, 0), 1)
			var r_chao: Dictionary = espaco.intersect_ray(chao)
			if r_chao.is_empty() or r_chao["normal"].y < 0.9:
				continue
			var teto := PhysicsRayQueryParameters3D.create(c + Vector3(0, 0.5, 0), c + Vector3(0, 3.6, 0), 1)
			if espaco.intersect_ray(teto).is_empty():
				continue
			var longe := 99.0
			for r in rota:
				var rp: Vector3 = (r as Node3D).global_position
				if absf(rp.y - c.y) < 1.5:
					longe = minf(longe, Vector2(rp.x, rp.z).distance_to(Vector2(c.x, c.z)))
			if longe < 1.8 or Vector2(c.x - 1.4, c.z + 0.5).length() < 4.0:
				continue
			# também longe dos TRECHOS entre pontos de rota seguidos (o padre anda em linha reta entre eles)
			var no_trecho := false
			for ri in rota.size() * rota.size():
				var ra: Vector3 = (rota[ri / rota.size()] as Node3D).global_position
				var rb: Vector3 = (rota[ri % rota.size()] as Node3D).global_position
				if ri / rota.size() >= ri % rota.size() or absf(ra.y - c.y) > 1.5 or absf(rb.y - c.y) > 1.5:
					continue
				var pa := Vector2(ra.x, ra.z)
				var pb := Vector2(rb.x, rb.z)
				var cc := Vector2(c.x, c.z)
				var ab := pb - pa
				var tt: float = clampf((cc - pa).dot(ab) / maxf(ab.length_squared(), 0.0001), 0.0, 1.0)
				if (pa + ab * tt).distance_to(cc) < 1.5:
					no_trecho = true
					break
			if no_trecho:
				continue
			var perto_esc := false
			for em in get_tree().get_nodes_in_group("esconderijo"):
				var en := em as Node3D
				if absf(en.global_position.y - c.y) < 1.5 and Vector2(en.global_position.x, en.global_position.z).distance_to(Vector2(c.x, c.z)) < 2.2:
					perto_esc = true
			if perto_esc:
				continue
			var perto_porta := false
			for porta in get_tree().get_nodes_in_group("porta_casa"):
				var pn := porta as Node3D
				var pc: Vector3 = pn.global_position + pn.global_transform.basis.x * (float(porta.get("largura")) * 0.5)
				if absf(pc.y - c.y) < 1.5 and Vector2(pc.x, pc.z).distance_to(Vector2(c.x, c.z)) < 2.0:
					perto_porta = true
			if perto_porta:
				continue
			for d in dirs:
				var q := PhysicsRayQueryParameters3D.create(c + Vector3(0, 1.0, 0), c + Vector3(0, 1.0, 0) + d * 1.3, 1)
				if espaco.intersect_ray(q).is_empty():
					continue
				var f: Vector3 = -d
				if _caixa_livre(espaco, c + f * 1.5 + Vector3(0, 1.0, 0), Vector3(1.1, 1.8, 1.1)):
					cand.append({"pos": c, "frente": f, "nota": longe})
					break
		x += 0.5
	cand.sort_custom(func(a, b): return a["nota"] > b["nota"])
	var lugares: Array[Dictionary] = []
	for c in cand:
		var longe_dos_outros := true
		for l in lugares:
			if (l["pos"] as Vector3).distance_to(c["pos"]) < 4.0:
				longe_dos_outros = false
		if longe_dos_outros:
			lugares.append({"pos": c["pos"], "frente": c["frente"]})
		if lugares.size() >= 4:
			break
	if lugares.size() < 4:   # segunda passada: aceita jaulas mais juntas
		for c in cand:
			var ok_c := true
			for l in lugares:
				if (l["pos"] as Vector3).distance_to(c["pos"]) < 2.6:
					ok_c = false
			if ok_c:
				lugares.append({"pos": c["pos"], "frente": c["frente"]})
			if lugares.size() >= 4:
				break
	print("[NOITE] jaulas em: ", lugares.map(func(l): return l["pos"]))
	var fallback := [Vector3(-7.5, -3, 4.5), Vector3(-7.5, -3, -5), Vector3(7.5, -3, 4.5), Vector3(7.5, -3, -5)]
	while lugares.size() < 4:
		lugares.append({"pos": fallback[lugares.size()], "frente": Vector3(1, 0, 0) if fallback[lugares.size()].x < 0 else Vector3(-1, 0, 0)})
		print("[NOITE] aviso: jaula sem lugar ideal, usando ", fallback[lugares.size() - 1])
	var j := Node3D.new()
	j.set_script(preload("res://scripts/jaulas_mundo.gd"))
	j.set("lugares_casa", lugares)
	main.add_child(j)

func _caixa_livre(espaco: PhysicsDirectSpaceState3D, centro: Vector3, tam: Vector3) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	var b := BoxShape3D.new()
	b.size = tam
	q.shape = b
	q.transform = Transform3D(Basis.IDENTITY, centro)
	q.collision_mask = 1
	return espaco.intersect_shape(q, 1).is_empty()

func _spawn_pes_de_cabra() -> void:
	var pontos: Array = get_tree().get_nodes_in_group("ponto_item")
	var nm: Node = get_parent()
	if pontos.is_empty() or nm == null or not nm.has_method("spawn_item_in_world"):
		return
	# ponto que já tem item (pilha) não recebe pé de cabra por cima
	var itens: Array = get_tree().get_nodes_in_group("items")
	var ordem: Array = pontos.filter(func(m: Node3D) -> bool:
		return itens.all(func(i) -> bool: return not (i is Node3D) or i.global_position.distance_to(m.global_position) > 0.6))
	Catalogo._embaralhar(ordem, _rng)
	for i in mini(4, ordem.size()):
		nm.spawn_item_in_world("pe_de_cabra", "Pé de Cabra", (ordem[i] as Node3D).global_position + Vector3(0, 0.12, 0), Color(0.56, 0.58, 0.63))

func _tela_carregando(ligar: bool) -> void:
	if not ligar:
		if _carregando and is_instance_valid(_carregando):
			_carregando.queue_free()
		_carregando = null
		return
	_carregando = CanvasLayer.new()
	_carregando.layer = 100
	var fundo := ColorRect.new()
	fundo.color = Color(0, 0, 0, 1)
	fundo.set_anchors_preset(Control.PRESET_FULL_RECT)
	_carregando.add_child(fundo)
	var l := Label.new()
	l.text = "Preparando a vigília..."
	l.set_anchors_preset(Control.PRESET_CENTER)
	l.grow_horizontal = Control.GROW_DIRECTION_BOTH
	l.grow_vertical = Control.GROW_DIRECTION_BOTH
	l.add_theme_font_size_override("font_size", 28)
	l.add_theme_color_override("font_color", Color(0.7, 0.6, 0.5))
	_carregando.add_child(l)
	add_child(_carregando)

# Depois que o servidor e o fantasma existem: o padre dorme na cripta até 1h
func preparar_padre() -> void:
	var g: Node = get_tree().get_first_node_in_group("ghost")
	if g and monta_casa:
		# Corpo mais fino que o raio da navegação da casa (0,3): com 0,35 ele raspava nas quinas e travava
		var cs := g.get_node_or_null("CollisionShape3D") as CollisionShape3D
		if cs and cs.shape is CapsuleShape3D:
			var fina := cs.shape.duplicate() as CapsuleShape3D
			fina.radius = 0.26
			fina.height = 1.7
			cs.shape = fina
			cs.position.y = 0.87
		var ag := g.get_node_or_null("NavigationAgent3D") as NavigationAgent3D
		if ag:
			ag.path_desired_distance = 0.25   # com 0,6 ele pulava o ponto da quina e empurrava a parede
		g.set("_chao_off", 0.0)   # pé no chão: flutuando, a cabeça batia na laje da escada e ele ficava preso
	if g and g.has_method("_start_vigil"):
		g.set("_gate_clock_started", true)
		g.set("casa_ouvido", CASA_OUVIDO)
		g._start_vigil()

# Servidor: um cliente entrou. Manda montar a casa, espera ele ficar pronto e só então ele nasce.
func preparar_cliente(peer: int) -> void:
	if monta_casa and not mundo_pronto:
		await mundo_pronto_sinal
	if peer not in multiplayer.get_peers():
		return   # desistiu enquanto a casa do anfitrião montava
	if monta_casa:
		_rpc_montar_mundo.rpc_id(peer, semente, regra, dificuldade, hora, _lista_hud())
		while true:
			var quem: int = await cliente_pronto
			if quem == peer:
				break
	if not is_inside_tree() or peer not in multiplayer.get_peers():
		return   # caiu enquanto montava a casa: não nasce um jogador sem dono
	var nm: Node = get_parent()
	if nm and nm.has_method("_concluir_entrada"):
		nm._concluir_entrada(peer)
	_rpc_estado.rpc_id(peer, semente, regra, dificuldade, hora, _lista_hud())
	_enviar_chamados(peer)

@rpc("authority", "call_remote", "reliable")
func _rpc_montar_mundo(sem: int, r: String, dif: int, h: int, lista: Array) -> void:
	monta_casa = true
	await _montar_mundo()
	mundo_pronto = true
	_rpc_mundo_pronto.rpc_id(1)

@rpc("any_peer", "call_remote", "reliable")
func _rpc_mundo_pronto() -> void:
	if multiplayer.is_server():
		cliente_pronto.emit(multiplayer.get_remote_sender_id())

# Pilhas da lanterna nos pontos de item da casa (sem pilha a lanterna morre)
func _spawn_pilhas(qtd: int) -> void:
	var pontos: Array = get_tree().get_nodes_in_group("ponto_item")
	if pontos.is_empty():
		return
	# ponto que já tem item não recebe outro (nasciam pilhas uma dentro da outra)
	var itens: Array = get_tree().get_nodes_in_group("items")
	var ordem: Array = pontos.filter(func(m: Node3D) -> bool:
		return itens.all(func(i) -> bool: return not (i is Node3D) or i.global_position.distance_to(m.global_position) > 0.6))
	Catalogo._embaralhar(ordem, _rng)
	var nm: Node = get_parent()
	for i in mini(qtd, ordem.size()):
		var pos: Vector3 = (ordem[i] as Node3D).global_position + Vector3(0, 0.12, 0)
		if nm and nm.has_method("spawn_item_in_world"):
			nm.spawn_item_in_world("pilha", "Pilha", pos, Color(0.2, 0.7, 0.3))

@rpc("authority", "call_local", "reliable")
func _rpc_estado(sem: int, r: String, dif: int, h: int, lista: Array) -> void:
	semente = sem
	regra = r
	dificuldade = dif
	ativa = true
	_hud_hora = h
	_hud_lista = lista
	_atualizar_hud()
	var txt: String = Catalogo.REGRAS.get(r, {}).get("texto", "")
	_aviso("Vigília. Sobrevivam até o amanhecer.\nRegra da noite: %s" % txt, 7.0)

# ==============================================================================
# RELÓGIO
# ==============================================================================

var _t_colisao: float = 0.0

func _process(delta: float) -> void:
	if monta_casa:
		_t_colisao -= delta
		if _t_colisao <= 0.0:
			_t_colisao = 1.0
			for p in get_tree().get_nodes_in_group("players"):
				if p is CollisionObject3D:
					(p as CollisionObject3D).collision_mask = 1   # jogadores não se bloqueiam nas portas
	if ativa and multiplayer.has_multiplayer_peer() and multiplayer.is_server():
		_avancar(delta * escala_tempo)
	# Cliente: contagem regressiva do HUD
	if ativa:
		for c in _hud_lista:
			c["restante"] = maxf(0.0, float(c["restante"]) - delta)
		_atualizar_hud()

func _avancar(delta: float) -> void:
	if not ativa:
		return
	t_noite += delta
	t_prox -= delta
	if t_prox <= 0.0:
		t_prox += BADALADA[dificuldade]
		_badalada()
		if not ativa:
			return
	for tipo in chamados.keys():
		if chamados.has(tipo):
			chamados[tipo]["restante"] = float(chamados[tipo]["restante"]) - delta
			if float(chamados[tipo]["restante"]) <= 0.0:
				_falhar(tipo)
	_atualizar_jogadores(delta / maxf(escala_tempo, 0.001))   # velocidade é no tempo real, não no acelerado dos testes
	_tick_rezar(delta)
	_tick_agua(delta)
	_tick_regra(delta)
	_tick_observador(delta)
	_tick_agenda(delta)
	_tick_portas()
	if _acordar_em > 0.0:
		_acordar_em -= delta
		if _acordar_em <= 0.0:
			_acordar_padre()
	_t_diretor += delta
	if _t_diretor >= 0.5:
		var passo: float = _t_diretor
		_t_diretor = 0.0
		diretor.observador_ocupado = obs.ativo()
		for d in diretor.atualizar(passo, _jogadores_info()):
			_executar_evento(d["id"], int(d["alvo"]))

func _badalada() -> void:
	hora += 1
	print("[NOITE] %dh" % hora)
	hora_mudou.emit(hora)
	_rpc_badalada.rpc(hora)
	if hora == 1:
		_acordar_em = FOLGA_PADRE
	if hora >= HORAS:
		_amanhecer()
		return
	var qtd: int = 2 if _jogadores_vivos().size() >= 3 else 1
	var feitos := 0
	var tentativas := 0
	while feitos < qtd and tentativas < 12:
		tentativas += 1
		var tipo: String = _fila.pop_front()
		_fila.append(tipo)
		if chamados.has(tipo):
			continue
		_novo_chamado(tipo)
		feitos += 1
	_rpc_hud.rpc(hora, _lista_hud())
	if monta_casa:
		_spawn_pilhas(PILHAS_POR_HORA[dificuldade])

func _acordar_padre() -> void:
	var g: Node = get_tree().get_first_node_in_group("ghost") if is_inside_tree() else null
	if g and g.has_method("provoke"):
		g.provoke(null, "primeira badalada")

# A noite acaba nesta máquina sem amanhecer (todos morreram)
func encerrar() -> void:
	ativa = false
	if _hud:
		_hud.visible = false

func _amanhecer() -> void:
	for tipo in chamados.keys():
		_limpar_chamado(tipo)
	ativa = false
	print("[NOITE] Amanheceu.")
	# O padre some com o sol: solto, ele ainda pegava alguém nos segundos antes da tela final
	var g: Node = get_tree().get_first_node_in_group("ghost") if is_inside_tree() else null
	if g and g.get("current_phase") != null:
		g.set("current_phase", 0)   # 0 = CALM: parado, invisível, sem colisão
	amanheceu.emit()
	_rpc_amanheceu.rpc()

@rpc("authority", "call_local", "reliable")
func _rpc_badalada(h: int) -> void:
	_hud_hora = h
	var som: Node = get_tree().root.find_child("Som", true, false) if is_inside_tree() else null
	if som and som.has_method("tocar_horas"):
		som.tocar_horas(h)
	else:
		_tocar_som("res://audio/efeitos/sino.ogg", Vector3.ZERO, -2.0, false)

@rpc("authority", "call_local", "reliable")
func _rpc_amanheceu() -> void:
	ativa = false
	if _hud:
		_hud.text = "06:00"
	_aviso("Amanheceu. Vocês sobreviveram à vigília.", 10.0)
	var tf: Node = get_tree().get_first_node_in_group("tela_fim") if is_inside_tree() else null
	if tf and tf.has_method("amanheceu"):
		get_tree().create_timer(4.0).timeout.connect(func() -> void:
			if is_instance_valid(tf):
				tf.amanheceu())

@rpc("authority", "call_local", "reliable")
func _rpc_hud(h: int, lista: Array) -> void:
	_hud_hora = h
	_hud_lista = lista
	_atualizar_hud()

func _lista_hud() -> Array:
	var r: Array = []
	for tipo in chamados:
		r.append({"nome": Catalogo.CHAMADOS[tipo]["nome"], "restante": float(chamados[tipo]["restante"])})
	return r

# ==============================================================================
# CHAMADOS
# ==============================================================================

func _novo_chamado(tipo: String) -> void:
	var def: Dictionary = Catalogo.CHAMADOS[tipo]
	var lugar: Dictionary = _lugar_do_chamado(tipo)
	chamados[tipo] = {"restante": float(def["limite"]), "centro": lugar["centro"], "extra": lugar["extra"], "acesas": 0}
	if tipo == "agua":
		for p in _jogadores_vivos():
			_agua[int(str(p.name))] = -1.0
	if tipo == "velas":
		_capela_apagada = true
		_rpc_capela.rpc(false)
	if tipo == "fusiveis":
		_fus_ordem = [0, 1, 2]
		Catalogo._embaralhar(_fus_ordem, _rng)
		_fus_prox = 0
	if tipo == "espelhos":
		_esp_feitos.clear()
	print("[NOITE] chamado novo: %s em %v" % [tipo, lugar["centro"]])
	chamado_novo.emit(tipo)
	_rpc_montar_chamado.rpc(tipo, lugar["centro"], lugar["extra"])
	_rpc_aviso.rpc("Chamado: %s\n%s" % [def["nome"], def["dica"]], 6.0)
	if tipo == "fusiveis":
		get_tree().create_timer(6.5).timeout.connect(func() -> void:
			if chamados.has("fusiveis"):
				_rpc_aviso.rpc("Ordem dos fusíveis: %d, %d, %d" % [_fus_ordem[0] + 1, _fus_ordem[1] + 1, _fus_ordem[2] + 1], 8.0))

# Onde fica o chamado: marcador do grupo (se a casa já tiver) ou um lugar perto de um jogador
func _lugar_do_chamado(tipo: String) -> Dictionary:
	var def: Dictionary = Catalogo.CHAMADOS[tipo]
	var centro: Vector3 = Vector3.ZERO
	var extra: Vector3 = Vector3.ZERO
	var achou := false
	var marcadores: Array = get_tree().get_nodes_in_group(def["grupo"]) if is_inside_tree() else []
	if not marcadores.is_empty():
		var m: Node3D = marcadores[_rng.randi() % marcadores.size()]
		centro = m.global_position
		achou = true
	if tipo == "agua":
		var altares: Array = get_tree().get_nodes_in_group("chamado_altar") if is_inside_tree() else []
		if not altares.is_empty():
			extra = (altares[0] as Node3D).global_position
		elif achou:
			extra = centro + Vector3(14, 0, 0)
	if not achou:
		var base: Vector3 = Vector3.ZERO
		var frente: Vector3 = Vector3(0, 0, -1)
		var vivos: Array = _jogadores_vivos()
		if not vivos.is_empty():
			var p: Node3D = vivos[_rng.randi() % vivos.size()]
			base = p.global_position
			frente = _frente_horizontal(p)
		centro = base + frente * 9.0
		if tipo == "agua":
			extra = base - frente * 9.0
	return {"centro": centro, "extra": extra}

@rpc("authority", "call_local", "reliable")
func _rpc_montar_chamado(tipo: String, centro: Vector3, extra: Vector3) -> void:
	_limpar_nos(tipo)
	var nos: Array = []
	match tipo:
		"velas":
			if _luzes_da_casa():
				# na casa as velas são os três castiçais altos na frente do caixão
				for i in 3:
					nos.append(_criar_inter("ch_vela_%d" % i, "Acender a vela", centro + Vector3(-1.45 + 1.45 * i, 0, -0.6), Vector3(1.1, 1.9, 1.1), 0.95))
				_interativos[tipo] = nos
				return
			var offs := [Vector3(-1.3, 0, 0), Vector3(0, 0, 1.1), Vector3(1.3, 0, 0)]
			for i in 3:
				var v := _criar_inter("ch_vela_%d" % i, "Acender a vela", centro + offs[i])
				_malha(v, 0.09, 0.11, 0.05, 0.0, Color(0.3, 0.24, 0.13))   # pratinho
				_malha(v, 0.035, 0.042, 0.3, 0.05, Color(0.86, 0.8, 0.66))  # vela
				_malha(v, 0.004, 0.004, 0.03, 0.35, Color(0.05, 0.04, 0.03))  # pavio
				nos.append(v)
		"sino":
			nos.append(_criar_inter("ch_sino", "Tocar a sineta", centro, Vector3(2.2, 2.0, 2.2), 1.0))
		"espelhos":
			for i in 2:
				nos.append(_criar_inter("ch_esp_%d" % i, "Cobrir o espelho", centro + Vector3(-0.8 + 1.6 * i, 0, 0), Vector3(1.4, 2.0, 1.4), 1.0))
		"fusiveis":
			for i in 3:
				nos.append(_criar_inter("ch_fus_%d" % i, "Fusível %d" % (i + 1), centro + Vector3(0, 0, -0.6 + 0.6 * i), Vector3(1.0, 1.4, 0.6), 1.2))
		"radio":
			nos.append(_criar_inter("ch_radio", "Desligar o rádio", centro, Vector3(1.6, 1.8, 1.6), 0.9))
		"rezar":
			nos.append(_criar_inter("ch_rezar", "Rezar", centro))   # o altar já está lá: só a área
		"agua":
			nos.append(_criar_inter("ch_poco", "Pegar a água benta", centro))
			nos.append(_criar_inter("ch_agua_altar", "Entregar a água benta", extra))
	_interativos[tipo] = nos

func _luzes_da_casa() -> Node:
	return get_parent().get_node_or_null("CasaVelorio/Luzes") if get_parent() else null

@rpc("authority", "call_local", "reliable")
func _rpc_capela(acesas: bool) -> void:
	var l: Node = _luzes_da_casa()
	if l == null:
		return
	l.velas_do_comodo("capela", CasaVelorio.CAPELA, acesas)
	_tocar_som("res://audio/efeitos/vela_%s.ogg" % ("acende" if acesas else "apaga"), Vector3(5.0, 1.6, -2.6), 0.0, true)

@rpc("authority", "call_local", "reliable")
func _rpc_baldes(peers: Array) -> void:
	BaldeMao.atualizar(get_tree(), peers, multiplayer.get_unique_id())

# Todos veem o balde na mão de quem leva a água (e some se derramar, entregar, morrer ou sair)
func _mostrar_baldes() -> void:
	var agora: Array = []
	for peer in _agua:
		if float(_agua[peer]) >= 0.0:
			agora.append(int(peer))
	if agora != _baldes:
		_baldes = agora
		_rpc_baldes.rpc(_baldes)

func _criar_inter(id: String, texto: String, pos: Vector3, area := Vector3(1.6, 1.6, 1.6), area_y := 0.0) -> Node3D:
	var n := Node3D.new()
	n.set_script(Interagivel)
	n.set("id", id)
	n.set("prompt_text", texto)
	n.set("area_size", area)
	n.position = pos
	add_child(n)
	n.get_node("InteractionArea").position.y = area_y
	return n

func _malha(pai: Node3D, r_topo: float, r_base: float, altura: float, y: float, cor: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cil := CylinderMesh.new()
	cil.top_radius = r_topo
	cil.bottom_radius = r_base
	cil.height = altura
	cil.radial_segments = 12
	cil.rings = 1
	mi.mesh = cil
	var mat := StandardMaterial3D.new()
	mat.albedo_color = cor
	mat.roughness = 0.9
	mi.material_override = mat
	mi.position = Vector3(0, y + altura * 0.5, 0)
	pai.add_child(mi)
	return mi

func _limpar_nos(tipo: String) -> void:
	for n in _interativos.get(tipo, []):
		if is_instance_valid(n):
			n.queue_free()
	_interativos.erase(tipo)

@rpc("authority", "call_local", "reliable")
func _rpc_limpar_chamado(tipo: String) -> void:
	_limpar_nos(tipo)

func _limpar_chamado(tipo: String) -> void:
	chamados.erase(tipo)
	_rpc_limpar_chamado.rpc(tipo)
	if tipo == "velas":
		_vela_acesa.clear()   # falhou com vela acesa: na próxima vez essa vela não acendia e o chamado ficava impossível
	if tipo == "rezar":
		_rezar.clear()
	if tipo == "fusiveis":
		_fus_prox = 0
	if tipo == "espelhos":
		_esp_feitos.clear()
	if tipo == "agua":
		_agua.clear()
		_mostrar_baldes()

func _concluir(tipo: String) -> void:
	if not chamados.has(tipo):
		return
	var peer_obs: int = 0
	_limpar_chamado(tipo)
	if tipo == "velas":
		_capela_apagada = false
		_rpc_capela.rpc(true)
	print("[NOITE] chamado cumprido: %s" % tipo)
	chamado_concluido.emit(tipo)
	_rpc_aviso.rpc("Cumprido: %s" % Catalogo.CHAMADOS[tipo]["nome"], 3.0)
	_rpc_hud.rpc(hora, _lista_hud())
	# O momento clássico: terminou a tarefa, vira, ele está atrás de você
	var vivos: Array = _jogadores_vivos()
	if not vivos.is_empty() and not obs.ativo() and diretor.t_obs > 40.0 and _rng.randf() < 0.5:
		peer_obs = int(str(vivos[_rng.randi() % vivos.size()].name))
		_agenda_obs = {"t": _rng.randf_range(1.5, 3.0), "peer": peer_obs}

func _falhar(tipo: String) -> void:
	if not chamados.has(tipo):
		return
	_limpar_chamado(tipo)
	pressao += 1
	var gp: Node = get_tree().get_first_node_in_group("ghost") if is_inside_tree() else null
	if gp and gp.has_method("aplicar_pressao"):
		gp.aplicar_pressao(pressao)
	print("[NOITE] chamado FALHOU: %s (pressão %d)" % [tipo, pressao])
	chamado_falhou.emit(tipo)
	pressao_mudou.emit(pressao)
	_rpc_aviso.rpc("Vocês demoraram. A casa fica pior.", 4.0)
	_rpc_piscar.rpc(Vector3.ZERO, 0.0, 2.5)
	_rpc_hud.rpc(hora, _lista_hud())

# ==============================================================================
# PEDIDOS DOS JOGADORES (chega do Historia.pedir com ids "ch_*")
# ==============================================================================

func processar(id: String, peer: int) -> void:
	if not ativa or not multiplayer.is_server():
		return
	var jogador: Node3D = _jogador(peer)
	if jogador == null or jogador.get("is_dead") == true:
		return
	if not _perto_de(id, jogador):
		return
	if id.begins_with("ch_vela_"):
		_pedido_vela(id, peer)
	elif id == "ch_sino":
		_pedido_sino(peer)
	elif id.begins_with("ch_esp_"):
		_pedido_espelho(id, peer)
	elif id.begins_with("ch_fus_"):
		_pedido_fusivel(id, peer)
	elif id == "ch_radio":
		_pedido_radio(peer)
	elif id == "ch_rezar":
		_pedido_rezar(peer, jogador)
	elif id == "ch_poco":
		_pedido_poco(peer)
	elif id == "ch_agua_altar":
		_pedido_agua_altar(peer)

func _perto_de(id: String, jogador: Node3D) -> bool:
	for n in get_children():
		if n is Node3D and n.get("id") == id:
			return jogador.global_position.distance_to((n as Node3D).global_position) <= ALCANCE
	return false

func _pedido_vela(id: String, peer: int) -> void:
	if not chamados.has("velas"):
		return
	var partes: PackedStringArray = id.split("_")
	if partes.size() != 3 or not partes[2].is_valid_int():
		return
	var i: int = partes[2].to_int()
	if i < 0 or i > 2 or _vela_acesa.get(i, false) == true:
		return
	_vela_acesa[i] = true
	chamados["velas"]["acesas"] = int(chamados["velas"]["acesas"]) + 1
	_rpc_vela.rpc(i)
	_ruido(peer, 12.0)
	if int(chamados["velas"]["acesas"]) >= 3:
		_vela_acesa.clear()
		_concluir("velas")

@rpc("authority", "call_local", "reliable")
func _rpc_vela(i: int) -> void:
	var nos: Array = _interativos.get("velas", [])
	if i < nos.size() and is_instance_valid(nos[i]):
		var luz := OmniLight3D.new()
		luz.light_color = Color(1.0, 0.65, 0.3)
		luz.light_energy = 1.6
		luz.omni_range = 6.0
		luz.position = Vector3(0, 0.5, 0)
		nos[i].add_child(luz)
		nos[i].set("enabled", false)
		var casa: Node = _luzes_da_casa()
		if casa:
			luz.position.y = 1.72
			luz.light_energy = 0.9
			luz.omni_range = 5.0
			var ch: MeshInstance3D = casa.nova_chama()
			ch.position = Vector3(0, 1.655, 0)
			ch.visible = true
			nos[i].add_child(ch)
			_tocar_som("res://audio/efeitos/vela_acende.ogg", nos[i].global_position + Vector3(0, 1.6, 0), 0.0, true)
			return
		var chama := _malha(nos[i], 0.002, 0.014, 0.07, 0.36, Color(1.0, 0.75, 0.35))
		var m := chama.material_override as StandardMaterial3D
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = Color(1.0, 0.8, 0.45)
		chama.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

@rpc("authority", "call_local", "reliable")
func _rpc_inter_off(tipo: String, i: int) -> void:
	var nos: Array = _interativos.get(tipo, [])
	if i < nos.size() and is_instance_valid(nos[i]):
		nos[i].set("enabled", false)

@rpc("authority", "call_local", "reliable")
func _rpc_sineta() -> void:
	var som: Node = get_tree().root.find_child("Som", true, false) if is_inside_tree() else null
	if som and som.has_method("tocar_horas"):
		som.tocar_horas(3)

func _pedido_sino(peer: int) -> void:
	if not chamados.has("sino"):
		return
	_rpc_sineta.rpc()
	_ruido(peer, 40.0)    # sineta é alta: o padre vem
	_concluir("sino")

func _pedido_espelho(id: String, peer: int) -> void:
	if not chamados.has("espelhos"):
		return
	var partes: PackedStringArray = id.split("_")
	if partes.size() != 3 or not partes[2].is_valid_int():
		return
	var i: int = partes[2].to_int()
	if i < 0 or i > 1 or _esp_feitos.has(i):
		return
	_esp_feitos[i] = true
	_rpc_inter_off.rpc("espelhos", i)
	_ruido(peer, 4.0)
	if _esp_feitos.size() >= 2:
		_concluir("espelhos")

func _pedido_fusivel(id: String, peer: int) -> void:
	if not chamados.has("fusiveis"):
		return
	var partes: PackedStringArray = id.split("_")
	if partes.size() != 3 or not partes[2].is_valid_int():
		return
	var i: int = partes[2].to_int()
	if i < 0 or i > 2 or _fus_ordem.size() < 3:
		return
	if i == int(_fus_ordem[_fus_prox]):
		_rpc_inter_off.rpc("fusiveis", i)
		_fus_prox += 1
		_ruido(peer, 6.0)
		if _fus_prox >= 3:
			_concluir("fusiveis")
	else:
		# errou: tudo desliga e recomeça (com estalo e um pisco)
		for k in 3:
			_rpc_inter_on.rpc("fusiveis", k)
		_fus_prox = 0
		_aviso_peer(peer, "Fusível errado. Recomece.", 3.0)
		_ruido(peer, 18.0)
		_rpc_piscar.rpc(Vector3.ZERO, 0.0, 1.5)

@rpc("authority", "call_local", "reliable")
func _rpc_inter_on(tipo: String, i: int) -> void:
	var nos: Array = _interativos.get(tipo, [])
	if i < nos.size() and is_instance_valid(nos[i]):
		nos[i].set("enabled", true)

func _pedido_radio(peer: int) -> void:
	if not chamados.has("radio"):
		return
	_ruido(peer, 22.0)   # o estalo do botão atrai quem está perto
	_concluir("radio")

func _pedido_rezar(peer: int, jogador: Node3D) -> void:
	if not chamados.has("rezar") or _rezar.has(peer):
		return
	_rezar[peer] = {"t": 0.0, "dir": _frente_horizontal(jogador), "centro": jogador.global_position}
	_aviso_peer(peer, "Reze. Fique parado e não olhe pra trás.", 3.0)

func _tick_rezar(delta: float) -> void:
	for peer in _rezar.keys():
		var j: Node3D = _jogador(int(peer))
		if j == null or j.get("is_dead") == true:
			_rezar.erase(peer)
			continue
		var r: Dictionary = _rezar[peer]
		r["t"] = float(r["t"]) + delta
		if j.global_position.distance_to(r["centro"]) > 3.5:
			_rezar.erase(peer)
			_aviso_peer(int(peer), "Você saiu do altar. Recomece.", 3.0)
			continue
		if _frente_horizontal(j).dot(r["dir"]) < 0.17:
			_rezar.erase(peer)
			_aviso_peer(int(peer), "Você olhou pra trás.", 3.0)
			_spawn_observador(int(peer), true)
			continue
		if float(r["t"]) >= REZAR_TEMPO:
			_rezar.erase(peer)
			_concluir("rezar")
			return

func _pedido_poco(peer: int) -> void:
	if not chamados.has("agua"):
		return
	_agua[peer] = 0.0
	_vel[peer] = 0.0        # chegou correndo ao poço: a corrida de antes não derrama a água de agora
	_pos_ant.erase(peer)
	_aviso_peer(peer, "Você pegou a água benta. Não corra.", 3.0)

func _pedido_agua_altar(peer: int) -> void:
	if not chamados.has("agua"):
		return
	if float(_agua.get(peer, -1.0)) < 0.0:
		_aviso_peer(peer, "Falta a água benta. Pegue no poço.", 3.0)
		return
	_concluir("agua")

func _tick_agua(delta: float) -> void:
	for peer in _agua.keys():
		if float(_agua[peer]) < 0.0:
			continue
		var j: Node3D = _jogador(int(peer))
		if j == null or j.get("is_dead") == true:
			_agua.erase(peer)      # morreu ou saiu com a água: o balde some
			continue
		if float(_vel.get(peer, 0.0)) > VEL_CORRENDO:
			_agua[peer] = float(_agua[peer]) + delta
			if float(_agua[peer]) >= 0.3:
				_agua[peer] = -1.0
				_aviso_peer(int(peer), "A água derramou. Volte ao poço e não corra.", 4.0)
				_ruido(int(peer), 18.0)
		else:
			_agua[peer] = 0.0
	_mostrar_baldes()

# ==============================================================================
# REGRA DA NOITE
# ==============================================================================

func _tick_regra(delta: float) -> void:
	for p in _jogadores_vivos():
		var peer: int = int(str(p.name))
		match regra:
			"nao_correr":
				if float(_vel.get(peer, 0.0)) > VEL_CORRENDO:
					_correndo_t[peer] = float(_correndo_t.get(peer, 0.0)) + delta
					_barulho_cd[peer] = float(_barulho_cd.get(peer, 0.0)) - delta
					if float(_correndo_t[peer]) > 0.5 and float(_barulho_cd[peer]) <= 0.0:
						_barulho_cd[peer] = 3.0
						_ruido(peer, 26.0)
				else:
					_correndo_t[peer] = 0.0
			"nao_sozinho":
				var sozinho := true
				for q in _jogadores_vivos():
					if q != p and q.global_position.distance_to(p.global_position) < 15.0:
						sozinho = false
				_sozinho_t[peer] = (float(_sozinho_t.get(peer, 0.0)) + delta) if sozinho else 0.0
				if float(_sozinho_t[peer]) > 45.0:
					_sozinho_t[peer] = 0.0
					_spawn_observador(peer, true)

func _ruido(peer: int, raio: float) -> void:
	var g: Node = get_tree().get_first_node_in_group("ghost") if is_inside_tree() else null
	var j: Node3D = _jogador(peer)
	if g and j and g.has_method("hear_noise"):
		g.hear_noise(j.global_position, raio)

# O padre abre (e destranca) as portas da casa quando chega perto delas
func _tick_portas() -> void:
	if not monta_casa or not is_inside_tree():
		return
	var g: Node3D = get_tree().get_first_node_in_group("ghost") as Node3D
	if g == null or g.get("current_phase") != 2:   # 2 = ACTIVE
		return
	for porta in get_tree().get_nodes_in_group("porta_casa"):
		if not (porta is Node3D) or porta.get("aberta") == true:
			continue
		var larg: float = float(porta.get("largura"))
		var centro: Vector3 = (porta as Node3D).global_position + (porta as Node3D).global_transform.basis.x * (larg * 0.5)
		if centro.distance_to(g.global_position + Vector3(0, 1.0, 0)) < 3.2 and absf(centro.y - 1.0 - g.global_position.y) < 2.5:
			porta.set("trancada", false)
			porta.definir(true)

# ==============================================================================
# OBSERVADOR
# ==============================================================================

func _spawn_observador(peer: int, atras: bool) -> void:
	if obs.ativo():
		return
	var j: Node3D = _jogador(peer)
	if j == null or j.get("is_dead") == true:
		return
	_obs_pos = _pos_observador(j, atras)
	if _obs_pos == Vector3.INF:
		return   # nenhum lugar livre em volta (encostado num canto): melhor não aparecer do que nascer na parede
	obs.aparecer(peer)
	diretor.t_obs = 0.0
	diretor.observador_ocupado = true
	print("[NOITE] Observador aparece em %v para %d" % [_obs_pos, peer])
	_rpc_obs_aparecer.rpc(_obs_pos, j.global_position)

func _pos_observador(j: Node3D, atras: bool) -> Vector3:
	var cabeca: Vector3 = j.global_position + Vector3(0, 1.5, 0)
	var frente: Vector3 = _frente_horizontal(j)
	if not atras and is_inside_tree():
		var bons: Array = []
		for m in get_tree().get_nodes_in_group("ponto_observador"):
			if not (m is Node3D):
				continue
			var d: Vector3 = m.global_position - j.global_position
			var dist: float = d.length()
			if dist < 7.0 or dist > 28.0:
				continue
			d.y = 0.0
			if d.length() > 0.1 and frente.dot(d.normalized()) > 0.35:
				continue   # dentro da visão: o susto seria ver ele aparecer
			if _raio_bloqueado(cabeca, m.global_position + Vector3(0, 1.2, 0), j):
				continue   # sem linha de visão: ele nunca seria visto
			bons.append(m.global_position)
		if not bons.is_empty():
			return bons[_rng.randi() % bons.size()]
	if monta_casa and is_inside_tree():
		return _lugar_em_volta(j, cabeca, frente)
	# Atrás do jogador
	var alvo: Vector3 = j.global_position - frente * 7.0
	if is_inside_tree():
		var meio: Vector3 = j.global_position + Vector3(0, 1.0, 0)
		var fim: Vector3 = alvo + Vector3(0, 1.0, 0)
		var hit: Dictionary = _raio(meio, fim, j)
		if not hit.is_empty():
			var ate: float = maxf(3.0, meio.distance_to(hit["position"]) - 0.7)
			alvo = j.global_position - frente * ate
	return alvo

# Dentro da casa: chão no mesmo andar, corpo cabendo e à vista do jogador. Atrás primeiro, depois dos lados, por fim na frente.
func _lugar_em_volta(j: Node3D, cabeca: Vector3, frente: Vector3) -> Vector3:
	var espaco := get_viewport().world_3d.direct_space_state
	var forma := CapsuleShape3D.new()
	forma.radius = 0.3
	forma.height = 1.7
	for graus in [0.0, 25.0, -25.0, 50.0, -50.0, 80.0, -80.0, 180.0, 150.0, -150.0]:
		var dir: Vector3 = (-frente).rotated(Vector3.UP, deg_to_rad(graus))
		for dist in [7.0, 6.0, 5.0, 4.0, 3.2]:
			var p: Vector3 = j.global_position + dir * dist
			var chao: Dictionary = _raio(p + Vector3(0, 1.2, 0), p + Vector3(0, -0.8, 0), j)
			if chao.is_empty() or (chao["normal"] as Vector3).y < 0.95:
				continue   # buraco da escada, rampa ou dentro de um móvel
			p = chao["position"]
			if absf(p.y - j.global_position.y) > 0.35:
				continue   # em cima de móvel
			var q := PhysicsShapeQueryParameters3D.new()
			q.shape = forma
			q.collision_mask = 1
			q.transform = Transform3D(Basis.IDENTITY, p + Vector3(0, 0.95, 0))
			if not espaco.intersect_shape(q, 1).is_empty():
				continue
			if _raio_bloqueado(cabeca, p + Vector3(0, 1.4, 0), j):
				continue
			return p
	return Vector3.INF

func _tick_observador(delta: float) -> void:
	if not obs.ativo():
		return
	var j: Node3D = _jogador(obs.alvo)
	if j == null or j.get("is_dead") == true:
		obs.estado = ObsLogica.Estado.AUSENTE
		diretor.observador_ocupado = false
		_rpc_obs_sumiu.rpc(false)
		return
	var dist: float = j.global_position.distance_to(_obs_pos)
	var r: String = obs.atualizar(delta, _olha_para(j, _obs_pos + Vector3(0, 1.4, 0)), dist)
	match r:
		"desvanecer":
			_rpc_obs_desvanecer.rpc(ObsLogica.DURACAO_FADE)
		"sumiu":
			diretor.observador_ocupado = false
			_rpc_obs_sumiu.rpc(true)
			luzes_piscaram.emit()
		"ignorado":
			diretor.observador_ocupado = false
			diretor.tensao[obs.alvo] = minf(100.0, diretor.tensao_de(obs.alvo) + 15.0)
			_rpc_obs_sumiu.rpc(false)

func _tick_agenda(delta: float) -> void:
	if _agenda_obs.is_empty():
		return
	_agenda_obs["t"] = float(_agenda_obs["t"]) - delta
	if float(_agenda_obs["t"]) <= 0.0:
		var peer: int = int(_agenda_obs["peer"])
		_agenda_obs = {}
		_spawn_observador(peer, true)

# O jogador está olhando para o ponto (cone de ~20 graus) e a parede não atrapalha?
func _olha_para(j: Node3D, ponto: Vector3) -> bool:
	var cam := j.get_node_or_null("Head/Camera3D") as Camera3D
	var origem: Vector3 = cam.global_position if cam else j.global_position + Vector3(0, 1.6, 0)
	var dir: Vector3 = (ponto - origem)
	var dist: float = dir.length()
	if dist < 0.1 or dist > 40.0:
		return false
	dir /= dist
	var frente: Vector3 = -cam.global_transform.basis.z if cam else -j.global_transform.basis.z
	if frente.dot(dir) < 0.93:
		return false
	return not _raio_bloqueado(origem, ponto, j)

func _raio(de: Vector3, ate: Vector3, ignorar: Node) -> Dictionary:
	if not is_inside_tree() or get_viewport() == null or get_viewport().world_3d == null:
		return {}
	var q := PhysicsRayQueryParameters3D.create(de, ate, 1)
	if ignorar is CollisionObject3D:
		q.exclude = [(ignorar as CollisionObject3D).get_rid()]
	return get_viewport().world_3d.direct_space_state.intersect_ray(q)

func _raio_bloqueado(de: Vector3, ate: Vector3, ignorar: Node) -> bool:
	return not _raio(de, ate, ignorar).is_empty()

@rpc("authority", "call_local", "reliable")
func _rpc_obs_aparecer(pos: Vector3, pos_alvo: Vector3) -> void:
	_remover_obs_visual()
	var n: Node3D = ObsCena.instantiate()
	add_child(n)
	n.global_position = pos
	if n.has_method("encarar"):
		n.encarar(pos_alvo)
	_obs_no = n

@rpc("authority", "call_local", "reliable")
func _rpc_obs_desvanecer(dur: float) -> void:
	if _obs_no and is_instance_valid(_obs_no) and _obs_no.has_method("desvanecer"):
		_obs_no.desvanecer(dur)

@rpc("authority", "call_local", "reliable")
func _rpc_obs_sumiu(piscar: bool) -> void:
	_remover_obs_visual()
	if piscar:
		_piscar_luzes(Vector3.ZERO, 0.0, 1.4)

func _remover_obs_visual() -> void:
	if _obs_no and is_instance_valid(_obs_no):
		_obs_no.queue_free()
	_obs_no = null

# ==============================================================================
# EVENTOS DO DIRETOR (ver diretor_medo.gd)
# ==============================================================================

func _executar_evento(id: String, peer: int) -> void:
	var j: Node3D = _jogador(peer)
	if j == null:
		return
	print("[NOITE] evento %s -> %d" % [id, peer])
	evento_disparado.emit(id, peer)
	var pos: Vector3 = _pos_em_volta(j, _rng.randf_range(9.0, 16.0))
	match id:
		"passos":
			_rpc_som.rpc("passos", pos + Vector3(0, 3.2, 0), -3.0)
		"rangido":
			_rpc_som.rpc("rangido", pos, -2.0)
		"sussurro":
			_rpc_som.rpc("sussurro", _pos_em_volta(j, 3.5), -4.0)
		"pancada":
			_rpc_som.rpc("pancada", pos, 0.0)
		"vento":
			_rpc_som.rpc("vento", pos, -4.0)
		"luz_piscar_local":
			_rpc_piscar.rpc(j.global_position, 14.0, 1.2)
		"apagao":
			_rpc_piscar.rpc(Vector3.ZERO, 0.0, 4.0)
		"observador":
			_spawn_observador(peer, false)

func _pos_em_volta(j: Node3D, dist: float) -> Vector3:
	var a: float = _rng.randf() * TAU
	return j.global_position + Vector3(cos(a), 0, sin(a)) * dist

@rpc("authority", "call_local", "reliable")
func _rpc_som(nome: String, pos: Vector3, vol: float) -> void:
	var st: AudioStream = SoundBank.get_sound(nome)
	if st == null or not is_inside_tree() or get_tree().current_scene == null:
		return
	var p := AudioStreamPlayer3D.new()
	p.stream = st
	p.volume_db = vol
	p.max_distance = 45.0
	p.unit_size = 6.0
	get_tree().current_scene.add_child(p)
	p.global_position = pos
	p.finished.connect(p.queue_free)
	p.play()

func _tocar_som(caminho: String, pos: Vector3, vol: float, em_3d: bool) -> void:
	if not ResourceLoader.exists(caminho) or not is_inside_tree() or get_tree().current_scene == null:
		return
	var st: AudioStream = load(caminho)
	if em_3d:
		var p3 := AudioStreamPlayer3D.new()
		p3.stream = st
		p3.volume_db = vol
		get_tree().current_scene.add_child(p3)
		p3.global_position = pos
		p3.finished.connect(p3.queue_free)
		p3.play()
	else:
		var p := AudioStreamPlayer.new()
		p.stream = st
		p.volume_db = vol
		get_tree().current_scene.add_child(p)
		p.finished.connect(p.queue_free)
		p.play()

# Luzes do grupo "luz_piscar" (a casa marca; sem a casa usa os postes). raio 0 = todas.
@rpc("authority", "call_local", "reliable")
func _rpc_piscar(centro: Vector3, raio: float, duracao: float) -> void:
	_piscar_luzes(centro, raio, duracao)

func _piscar_luzes(centro: Vector3, raio: float, duracao: float) -> void:
	if not is_inside_tree():
		return
	var nos: Array = get_tree().get_nodes_in_group("luz_piscar")
	if nos.is_empty():
		nos = get_tree().get_nodes_in_group("street_lights")
	var luzes: Array = []
	for n in nos:
		_coletar_luzes(n, luzes)
	for l in luzes:
		var luz: Light3D = l
		if raio > 0.0 and luz.global_position.distance_to(centro) > raio:
			continue
		if luz.has_meta("noite_tw"):
			var tw_antigo = luz.get_meta("noite_tw")
			if tw_antigo is Tween and (tw_antigo as Tween).is_valid():
				(tw_antigo as Tween).kill()
		if not luz.has_meta("noite_e0"):
			luz.set_meta("noite_e0", luz.light_energy)
		var e0: float = float(luz.get_meta("noite_e0"))
		var tw: Tween = luz.create_tween()
		luz.set_meta("noite_tw", tw)
		for k in 3:
			tw.tween_property(luz, "light_energy", 0.0, 0.05)
			tw.tween_interval(randf_range(0.05, 0.12))
			tw.tween_property(luz, "light_energy", e0 * 0.6, 0.04)
			tw.tween_interval(randf_range(0.04, 0.1))
		tw.tween_property(luz, "light_energy", 0.0, 0.05)
		tw.tween_interval(maxf(0.1, duracao - 1.0))
		tw.tween_property(luz, "light_energy", e0, 0.25)

func _coletar_luzes(n: Node, saida: Array) -> void:
	if n is Light3D:
		saida.append(n)
	for c in n.get_children():
		_coletar_luzes(c, saida)

# ==============================================================================
# JOGADORES
# ==============================================================================

func _jogador(peer: int) -> Node3D:
	if not is_inside_tree():
		return null
	for p in get_tree().get_nodes_in_group("players"):
		if str(p.name).to_int() == peer:
			return p as Node3D
	return null

func _jogadores_vivos() -> Array:
	var r: Array = []
	if not is_inside_tree():
		return r
	for p in get_tree().get_nodes_in_group("players"):
		if p is Node3D and p.get("is_dead") != true:
			r.append(p)
	return r

func _frente_horizontal(j: Node3D) -> Vector3:
	var cam := j.get_node_or_null("Head/Camera3D") as Camera3D
	var f: Vector3 = -cam.global_transform.basis.z if cam else -j.global_transform.basis.z
	f.y = 0.0
	return f.normalized() if f.length() > 0.01 else Vector3(0, 0, -1)

func _atualizar_jogadores(delta: float) -> void:
	for p in _jogadores_vivos():
		var peer: int = int(str(p.name))
		var pos: Vector3 = (p as Node3D).global_position
		if not _pos_ant.has(peer):
			_pos_ant[peer] = pos
			_vel_t[peer] = 0.0
			continue
		# Mede em janelas de 0,25 s: a posição do cliente chega aos pulos, e quadro a quadro
		# o pulo parecia teletransporte (correr não contava) ou corrida (andar derramava a água)
		_vel_t[peer] = float(_vel_t.get(peer, 0.0)) + delta
		if float(_vel_t[peer]) < 0.25:
			continue
		var d: Vector3 = pos - _pos_ant[peer]
		d.y = 0.0
		var v: float = d.length() / float(_vel_t[peer])
		_vel[peer] = 0.0 if v > 15.0 else v   # teletransporte (renascer, captura): não é correr
		_pos_ant[peer] = pos
		_vel_t[peer] = 0.0

func _jogadores_info() -> Array:
	if not info_teste.is_empty():
		return info_teste
	var r: Array = []
	var g: Node3D = get_tree().get_first_node_in_group("ghost") as Node3D if is_inside_tree() else null
	var vivos: Array = _jogadores_vivos()
	for p in vivos:
		var pn := p as Node3D
		var perseguido := false
		if g:
			perseguido = g.get("current_state") == 1 and (g.get("_current_target_player") == p)
		var sozinho := true
		for q in vivos:
			if q != p and (q as Node3D).global_position.distance_to(pn.global_position) < 15.0:
				sozinho = false
		var luz = p.get("flashlight")
		r.append({
			"id": int(str(p.name)),
			"vivo": true,
			"distancia_cacador": pn.global_position.distance_to(g.global_position) if g else 999.0,
			"perseguido": perseguido,
			"escondido": p.get("escondido_em") != null and int(p.get("escondido_em")) >= 0,
			"no_escuro": luz != null and not luz.visible,
			"sozinho": sozinho and vivos.size() > 1,
		})
	return r

# ==============================================================================
# HUD (cliente): relógio e chamados, discreto no canto
# ==============================================================================

func _montar_hud() -> void:
	var camada := CanvasLayer.new()
	camada.layer = 5
	add_child(camada)
	_hud = Label.new()
	_hud.anchor_left = 1.0
	_hud.anchor_right = 1.0
	_hud.offset_left = -560.0
	_hud.grow_horizontal = Control.GROW_DIRECTION_BEGIN   # nome comprido cresce para a esquerda (saía da tela pela direita)
	_hud.offset_right = -16.0
	_hud.offset_top = 14.0
	_hud.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_hud.add_theme_font_size_override("font_size", 18)
	_hud.add_theme_color_override("font_color", Color(0.85, 0.8, 0.7, 0.75))
	_hud.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	_hud.visible = false
	camada.add_child(_hud)

func _atualizar_hud() -> void:
	if _hud == null:
		return
	_hud.visible = ativa
	var t: String = "%02d:00" % _hud_hora
	for c in _hud_lista:
		var s: int = int(ceil(float(c["restante"])))
		t += "\n%s (%d:%02d)" % [c["nome"], s / 60, s % 60]
	_hud.text = t

func _aviso(texto: String, segundos: float) -> void:
	var h: Node = get_parent().get_node_or_null("Historia") if get_parent() else null
	if h and h.has_method("mostrar_aviso"):
		h.mostrar_aviso(texto, segundos)

@rpc("authority", "call_local", "reliable")
func _rpc_aviso(texto: String, segundos: float) -> void:
	_aviso(texto, segundos)

func _aviso_peer(peer: int, texto: String, segundos: float) -> void:
	if peer == multiplayer.get_unique_id():
		_aviso(texto, segundos)
	else:
		_rpc_aviso.rpc_id(peer, texto, segundos)
