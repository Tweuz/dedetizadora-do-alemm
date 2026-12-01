extends Node

# ==============================================================================
# HISTÓRIA E PUZZLES (o servidor decide; todos os jogadores recebem o resultado)
# ==============================================================================
# Cada coisa que pode mudar no jogo tem um "id" (ex.: "banco_secreto").
# O jogador pede (pedir), o servidor confere as regras, e manda aplicar pra todos.
# Os visuais (velas acendendo, portas abrindo...) ficam no puzzles_mundo.gd, que
# escuta o sinal "mudou". Este script tem a lógica, os textos e a tela de leitura.
#
# Fluxo do jogo:
#   1. Velas do altar (ordem certa)  -> chave do subsolo   (e o PADRE ACORDA)
#   2. Cofre do coveiro (3 dígitos)  -> chave da cripta
#   3. Cripta (precisa da chave)     -> pertence 1
#   4. Subsolo (precisa da chave): retratos -> pertence 2, alavancas (2 pessoas)
#      -> pertence 3, caixa de ferro (4 dígitos) -> pertence 4
#   5. Pertence 5 está nas ruínas da igreja queimada
#   6. Pentagrama (subsolo): colocar os 5 pertences -> aparece o diário -> FIM

const SoundBank = preload("res://scripts/sound_bank.gd")

signal mudou(id: String, valor)

const CORES_VELAS: Array[String] = ["vermelha", "azul", "âmbar", "verde"]
const VITIMAS: Array[String] = ["Marta", "Aurélio", "Clara", "Tomás"]
const NOMES_PERTENCES: Array[String] = [
	"Aliança de Marta", "Chapéu de Aurélio", "Medalhão de Clara",
	"Relógio de Tomás", "Boneco de Lia",
]

var estado: Dictionary = {}
var dados: Dictionary = {}          # tudo que depende da semente (iguais em todos os jogadores)

# Só o servidor usa:
var _prog_velas: Array[int] = []
var _prog_retratos: Array[int] = []
var _alavanca_ms: Dictionary = {"alavanca_a": -99999, "alavanca_b": -99999}
var _fixos_criados: bool = false

# Só o cliente (tela de leitura):
var _camada: CanvasLayer
var _painel: PanelContainer
var _texto: Label
var _aviso: Label
var _fade: ColorRect
var _final_label: Label
var _nota_aberta: String = ""
var _nota_pos: Vector3 = Vector3.ZERO
var _aviso_ate: float = 0.0

func _ready() -> void:
	_montar_ui()

func tem(id: String) -> bool:
	return estado.get(id, false) == true

# ==============================================================================
# INÍCIO DA PARTIDA (servidor sorteia a semente; todos geram os mesmos puzzles)
# ==============================================================================

func iniciar_partida(semente: int = 0) -> void:
	if not multiplayer.is_server():
		return
	if semente == 0:
		semente = randi() % 900000 + 100000
	_definir("semente", semente)
	print("[HISTÓRIA] Semente da partida: %d | velas=%s cofre=%s retratos=%s caixa=%s" % [
		semente, dados.get("ordem_velas"), dados.get("cofre"), dados.get("ordem_retratos"), dados.get("caixa")])

func _gerar_dados(semente: int) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = semente
	var velas: Array[int] = [0, 1, 2, 3]
	var retr: Array[int] = [0, 1, 2, 3]
	_embaralhar(velas, r)
	_embaralhar(retr, r)
	var cofre: Array[int] = []
	for i in range(3):
		cofre.append(r.randi_range(1, 9))
	var caixa: Array[int] = []
	for i in range(4):
		caixa.append(r.randi_range(1, 9))
	dados = {"ordem_velas": velas, "ordem_retratos": retr, "cofre": cofre, "caixa": caixa}

func _embaralhar(a: Array, r: RandomNumberGenerator) -> void:
	for i in range(a.size() - 1, 0, -1):
		var j: int = r.randi_range(0, i)
		var t = a[i]
		a[i] = a[j]
		a[j] = t

# Itens que já ficam no mapa desde o começo (pertence na cripta e nas ruínas)
func spawn_fixos() -> void:
	if not multiplayer.is_server() or _fixos_criados:
		return
	_fixos_criados = true
	_spawn_pertence(1, Vector3(-18.0, 1.15, -25.5))
	_spawn_pertence(5, Vector3(0.0, 1.35, -83.5))

func _spawn_pertence(n: int, pos: Vector3) -> void:
	_spawn_item("pertence_%d" % n, NOMES_PERTENCES[n - 1], pos, Color(0.95, 0.8, 0.35))

func _spawn_item(item_id: String, nome: String, pos: Vector3, cor: Color) -> void:
	var nm: Node = get_tree().current_scene
	if nm and nm.has_method("spawn_item_in_world"):
		nm.spawn_item_in_world(item_id, nome, pos, cor)

# ==============================================================================
# PEDIDOS DOS JOGADORES
# ==============================================================================

# Qualquer jogador pede pra interagir; só o servidor decide
@rpc("any_peer", "call_local", "reliable")
func pedir(id: String) -> void:
	if not multiplayer.is_server():
		return
	var remetente: int = multiplayer.get_remote_sender_id()
	if remetente == 0:
		remetente = 1
	_servidor_processa(id, remetente)

func _jogador(peer: int) -> Node:
	for p in get_tree().get_nodes_in_group("players"):
		if str(p.name).to_int() == peer:
			return p
	return null

func _servidor_processa(id: String, remetente: int) -> void:
	var jogador: Node = _jogador(remetente)
	if id == "banco_secreto":
		if not tem(id):
			_definir(id, true)
	elif id.begins_with("vela_"):
		_pedido_vela(id, jogador)
	elif id == "porta_subsolo":
		_pedido_porta(id, "chave_subsolo", remetente, jogador, "Está trancada. Falta uma chave.")
	elif id == "porta_cripta":
		_pedido_porta(id, "chave_cripta", remetente, jogador, "Trancada. O coveiro deve ter guardado a chave.")
	elif id.begins_with("cofre_d") or id.begins_with("caixa_d"):
		_pedido_digito(id)
	elif id.begins_with("retrato_"):
		_pedido_retrato(id)
	elif id.begins_with("alavanca_"):
		_pedido_alavanca(id)
	elif id == "pentagrama":
		_pedido_pentagrama(remetente, jogador)
	elif id == "diario_lido":
		if tem("pentagrama_completo") and not tem("final"):
			_definir("final", true)

func _definir(id: String, valor) -> void:
	estado[id] = valor
	aplicar.rpc(id, valor)

@rpc("authority", "call_local", "reliable")
func aplicar(id: String, valor) -> void:
	if multiplayer.get_remote_sender_id() not in [0, 1]:
		return
	estado[id] = valor
	if id == "semente":
		_gerar_dados(int(valor))
	_efeito(id, valor)
	mudou.emit(id, valor)

# Quem entra no meio da partida recebe tudo que já aconteceu
func enviar_estado_para(peer: int) -> void:
	# a semente vai primeiro, pra os dados existirem antes dos outros estados
	if estado.has("semente"):
		aplicar.rpc_id(peer, "semente", estado["semente"])
	for k in estado:
		if k != "semente":
			aplicar.rpc_id(peer, k, estado[k])

# Mensagem curta só pra um jogador ("Está trancada...")
@rpc("authority", "call_local", "reliable")
func avisar(texto: String) -> void:
	if multiplayer.get_remote_sender_id() not in [0, 1]:
		return
	mostrar_aviso(texto)

func _avisar_peer(peer: int, texto: String) -> void:
	avisar.rpc_id(peer, texto)

# ==============================================================================
# REGRAS DOS PUZZLES (servidor)
# ==============================================================================

func _pedido_vela(id: String, jogador: Node) -> void:
	if tem("altar_aberto") or tem(id):
		return
	var idx: int = id.get_slice("_", 1).to_int()
	var ordem: Array = dados.get("ordem_velas", [])
	if ordem.is_empty():
		return
	if idx == ordem[_prog_velas.size()]:
		_prog_velas.append(idx)
		_definir(id, true)
		if _prog_velas.size() >= ordem.size():
			_resolver_altar(jogador)
	else:
		# Errou: as velas se apagam e a capela faz um barulho
		_prog_velas.clear()
		_barulho_em(Vector3(0, 1, -40), 30.0)
		var t := get_tree().create_timer(0.9)
		t.timeout.connect(func():
			for i in range(4):
				if tem("vela_%d" % i):
					_definir("vela_%d" % i, false))

func _resolver_altar(jogador: Node) -> void:
	_definir("altar_aberto", true)
	_spawn_item("chave_subsolo", "Chave do Subsolo", Vector3(0, 1.4, -44.3), Color(0.2, 0.8, 0.9))
	# A cadeira range... e o padre levanta
	var t := get_tree().create_timer(1.2)
	t.timeout.connect(func():
		var f: Node = get_tree().get_first_node_in_group("ghost")
		if f and f.has_method("provoke"):
			f.provoke(jogador, "primeiro puzzle (velas)"))

func _pedido_porta(id: String, chave: String, peer: int, jogador: Node, msg_trancada: String) -> void:
	if tem(id + "_aberta"):
		return
	if jogador and jogador.has_method("tem_item") and jogador.tem_item(chave):
		jogador.server_remove_item(chave)
		_definir(id + "_aberta", true)
	else:
		_avisar_peer(peer, msg_trancada)

func _pedido_digito(id: String) -> void:
	var prefixo: String = "cofre" if id.begins_with("cofre") else "caixa"
	if tem(prefixo + "_aberto"):
		return
	var atual: int = int(estado.get(id, 0))
	_definir(id, (atual + 1) % 10)
	var codigo: Array = dados.get(prefixo, [])
	if codigo.is_empty():
		return
	for i in range(codigo.size()):
		if int(estado.get("%s_d%d" % [prefixo, i], 0)) != codigo[i]:
			return
	_definir(prefixo + "_aberto", true)
	if prefixo == "cofre":
		_spawn_item("chave_cripta", "Chave da Cripta", Vector3(-18.0, 0.6, 17.2), Color(0.9, 0.85, 0.1))
	else:
		_spawn_pertence(4, Vector3(15.0, -3.1, -21.6))

func _pedido_retrato(id: String) -> void:
	if tem("retratos_ok") or tem(id):
		return
	var idx: int = id.get_slice("_", 1).to_int()
	var ordem: Array = dados.get("ordem_retratos", [])
	if ordem.is_empty():
		return
	if idx == ordem[_prog_retratos.size()]:
		_prog_retratos.append(idx)
		_definir(id, true)
		if _prog_retratos.size() >= ordem.size():
			_definir("retratos_ok", true)
			_spawn_pertence(2, Vector3(15.0, -3.1, -26.6))
	else:
		_prog_retratos.clear()
		_barulho_em(Vector3(15, -3, -24), 20.0)
		var t := get_tree().create_timer(0.8)
		t.timeout.connect(func():
			for i in range(4):
				if tem("retrato_%d" % i):
					_definir("retrato_%d" % i, false))

func _pedido_alavanca(id: String) -> void:
	if tem("alavancas_ok") or not _alavanca_ms.has(id):
		return
	_alavanca_ms[id] = Time.get_ticks_msec()
	_definir(id, true)
	var t := get_tree().create_timer(2.6)
	t.timeout.connect(func():
		if not tem("alavancas_ok") and tem(id):
			_definir(id, false))
	var outra: String = "alavanca_b" if id == "alavanca_a" else "alavanca_a"
	if tem(outra) and Time.get_ticks_msec() - int(_alavanca_ms[outra]) < 2600:
		_definir("alavancas_ok", true)
		_spawn_pertence(3, Vector3(19.0, -3.1, -24.0))

func _pedido_pentagrama(peer: int, jogador: Node) -> void:
	if tem("pentagrama_completo") or jogador == null:
		return
	var colocados: int = int(estado.get("pentagrama_n", 0))
	var novos: int = 0
	for n in range(1, 6):
		var item_id: String = "pertence_%d" % n
		if jogador.has_method("tem_item") and jogador.tem_item(item_id):
			jogador.server_remove_item(item_id)
			_definir("pentagrama_p%d" % n, true)
			novos += 1
	if novos == 0:
		_avisar_peer(peer, "O pentagrama está vazio. Faltam os pertences das vítimas.")
		return
	colocados += novos
	_definir("pentagrama_n", colocados)
	if colocados >= 5:
		_definir("pentagrama_completo", true)

func _barulho_em(pos: Vector3, raio: float) -> void:
	var f: Node = get_tree().get_first_node_in_group("ghost")
	if f and f.has_method("hear_noise"):
		f.hear_noise(pos, raio)

# ==============================================================================
# EFEITOS (rodam em todos os jogadores)
# ==============================================================================

func _efeito(id: String, valor) -> void:
	match id:
		"banco_secreto":
			if valor == true:
				_abrir_banco_secreto()
		"altar_aberto":
			if valor == true:
				_som_3d("rangido", Vector3(0, 1.0, -43.5), 6.0)
		"vela_0", "vela_1", "vela_2", "vela_3":
			if valor == true:
				_som_3d("pancada", Vector3(0, 1.0, -43.0), -12.0)
		"final":
			if valor == true:
				_rodar_final()

func _abrir_banco_secreto() -> void:
	var banco: Node3D = get_tree().get_first_node_in_group("banco_secreto") as Node3D
	if banco == null:
		return
	var tw := create_tween()
	tw.tween_property(banco, "position:z", banco.position.z - 3.4, 1.6).set_trans(Tween.TRANS_SINE)
	var p := AudioStreamPlayer3D.new()
	p.stream = SoundBank.get_sound("rangido")
	p.unit_size = 10.0
	p.volume_db = 3.0
	banco.add_child(p)
	p.finished.connect(p.queue_free)
	p.play()

func _som_3d(nome: String, pos: Vector3, volume_db: float) -> void:
	var cena: Node = get_tree().current_scene
	if cena == null:
		return
	var p := AudioStreamPlayer3D.new()
	p.stream = SoundBank.get_sound(nome)
	p.unit_size = 10.0
	p.volume_db = volume_db
	cena.add_child(p)
	p.global_position = pos
	p.finished.connect(p.queue_free)
	p.play()

func _rodar_final() -> void:
	# O fantasma finalmente descansa
	if multiplayer.is_server():
		for f in get_tree().get_nodes_in_group("ghost"):
			if is_instance_valid(f):
				f.queue_free()
	if _fade == null:
		return
	_fade.visible = true
	_final_label.visible = true
	_fade.color.a = 0.0
	_final_label.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(_fade, "color:a", 1.0, 5.0)
	tw.tween_property(_final_label, "modulate:a", 1.0, 3.0)

# ==============================================================================
# TELA DE LEITURA (bilhetes e diário) E AVISOS
# ==============================================================================

func _montar_ui() -> void:
	_camada = CanvasLayer.new()
	_camada.layer = 40
	add_child(_camada)

	_painel = PanelContainer.new()
	_painel.visible = false
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.80, 0.74, 0.58, 0.96)
	sb.border_color = Color(0.25, 0.1, 0.08)
	sb.set_border_width_all(3)
	sb.set_content_margin_all(22)
	_painel.add_theme_stylebox_override("panel", sb)
	_painel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_painel.custom_minimum_size = Vector2(560, 0)
	_painel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_painel.grow_vertical = Control.GROW_DIRECTION_BOTH
	_camada.add_child(_painel)
	_texto = Label.new()
	_texto.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_texto.custom_minimum_size = Vector2(520, 0)
	_texto.add_theme_color_override("font_color", Color(0.12, 0.07, 0.05))
	_texto.add_theme_font_size_override("font_size", 19)
	_painel.add_child(_texto)

	_aviso = Label.new()
	_aviso.visible = false
	_aviso.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_aviso.position.y -= 110
	_aviso.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_aviso.add_theme_font_size_override("font_size", 22)
	_aviso.add_theme_color_override("font_color", Color(1, 0.85, 0.6))
	_aviso.add_theme_color_override("font_outline_color", Color.BLACK)
	_aviso.add_theme_constant_override("outline_size", 6)
	_camada.add_child(_aviso)

	_fade = ColorRect.new()
	_fade.color = Color(0, 0, 0, 0)
	_fade.visible = false
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_camada.add_child(_fade)
	_final_label = Label.new()
	_final_label.visible = false
	_final_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_final_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_final_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_final_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_final_label.add_theme_font_size_override("font_size", 26)
	_final_label.add_theme_color_override("font_color", Color(0.9, 0.85, 0.8))
	_final_label.text = "O Padre Eugênio finalmente descansa.\n\nOs pertences voltaram aos mortos.\nO envelope anônimo nunca teve remetente.\n\nVocês saem do cemitério antes do amanhecer.\n\n\nFIM"
	_camada.add_child(_final_label)

func _process(_delta: float) -> void:
	if _aviso and _aviso.visible and Time.get_ticks_msec() / 1000.0 > _aviso_ate:
		_aviso.visible = false
	# Fecha o bilhete se a pessoa se afastar
	if _nota_aberta != "" and _painel.visible:
		var eu: Node3D = _meu_jogador()
		if eu and eu.global_position.distance_to(_nota_pos) > 4.0:
			fechar_nota()

func _meu_jogador() -> Node3D:
	for p in get_tree().get_nodes_in_group("players"):
		if p is Node3D and p.is_multiplayer_authority():
			return p
	return null

func mostrar_aviso(texto: String, segundos: float = 3.0) -> void:
	if _aviso == null:
		return
	_aviso.text = texto
	_aviso.visible = true
	_aviso_ate = Time.get_ticks_msec() / 1000.0 + segundos

# Chamado pelo interagível: aperta E de novo pra fechar
func ler_nota(id: String, pos: Vector3) -> void:
	if _nota_aberta == id and _painel.visible:
		fechar_nota()
		return
	_nota_aberta = id
	_nota_pos = pos
	_texto.text = texto_nota(id)
	_painel.visible = true
	_painel.reset_size()
	_painel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	if id == "diario":
		pedir.rpc_id(1, "diario_lido")

func fechar_nota() -> void:
	_nota_aberta = ""
	if _painel:
		_painel.visible = false

func _ordem_texto(ordem: Array, nomes: Array) -> String:
	var partes: Array[String] = []
	for i in ordem:
		partes.append(str(nomes[i]))
	return ", ".join(partes)

func texto_nota(id: String) -> String:
	var velas: String = _ordem_texto(dados.get("ordem_velas", [0, 1, 2, 3]), CORES_VELAS)
	var mortes: String = _ordem_texto(dados.get("ordem_retratos", [0, 1, 2, 3]), VITIMAS)
	var cofre: Array = dados.get("cofre", [0, 0, 0])
	var caixa: Array = dados.get("caixa", [0, 0, 0, 0])
	match id:
		"n_portao":
			return "ORDEM DE SERVIÇO — Pragas & Cia\n\nCliente: ANÔNIMO. Pagou adiantado, em dinheiro: 40 mil.\nLocal: cemitério. Praga: \"umas coisinhas\".\n\nObs.: nunca me pagaram tanto pra matar barata. Se der certo, compro uma churrasqueira.\n\n(Gil disse que o portão fechou sozinho atrás da gente. Gil exagera.)\n\n— Ivo"
		"n_tumulo_1":
			return "Gil sumiu faz uma hora.\n\nDisse que ia \"só ali na capela ver que barulho era aquele de cadeira arrastando\".\n\nQuem em sã consciência vai ver barulho de cadeira em cemitério?\n\nVou atrás dele. Se eu não voltar, a van tá destravada.\n\n— Ivo"
		"n_capela_1":
			return "Achei isto colado atrás de um banco, letra de coroinha:\n\n\"Na missa dos mortos o padre acendia as velas do altar sempre nesta ordem:\n\n%s.\n\nErrar a ordem era chamar ELE.\"\n\nNão sei quem é ELE. Já tô com medo de descobrir.\n\n— Ivo" % velas
		"n_capela_2":
			return "O padre Eugênio sumiu em 1987, depois do incêndio da igreja velha.\n\nA cadeira atrás do altar é a dele. Ninguém mexe nela. Ela ainda está QUENTE.\n\nSe vocês acenderem as velas, ELE levanta. Eu vi.\n\nFiquem perto da saída quando fizerem isso.\n\n— Ivo"
		"n_tumulo_2":
			return "Da equipe de 2019 (acharam o caderno deles na terra):\n\n\"Ele sabe o nosso nome. Chama a gente pelo nome, com a voz de quem a gente ama.\n\nSe ouvir seu nome vindo do escuro, não responda. CORRA.\""
		"n_tumulo_3":
			return "Anotei o que aprendi:\n\n- Ele ouve passos e objetos caindo.\n- Ele não vê no escuro, mas sente onde você está parado.\n- Ele APRENDE. Se você se esconde no mesmo lugar duas vezes, ele já vai direto lá.\n\nMude de esconderijo.\n\n— Ivo"
		"n_coveiro_1":
			return "Caderno do coveiro, Seu Amâncio:\n\n\"Guardei a chave da cripta no cofre, aqui na casa. A combinação é a data do enterro da Marta.\n\nOs dois primeiros números são %d e %d.\n\nOs outros eu esqueci de propósito. Quem sabe demais, o padre leva.\"" % [cofre[0], cofre[1]]
		"n_galpao":
			return "Mais um papel do coveiro:\n\n\"... e o último número eu colei no cabo da pá mais velha: %d.\n\nO padre pagava bem pra eu cavar de noite. Nunca perguntei pra quem era a cova.\"\n\nP.S. do Ivo: achei 3 ratos mortos aqui. Finalmente algo que eu sei resolver." % cofre[2]
		"n_coveiro_2":
			return "CONTRATO (rasgado ao meio)\n\nContratante: \"um amigo da paróquia\".\nPrazo: \"enquanto houver pragas\".\nPagamento: 40 mil.\n\nA letra é a mesma dos bilhetes de NÃO ENTRE.\n\nQuem escreve um bilhete com sangue e depois contrata dedetizador?"
		"n_cripta":
			return "As gavetas da cripta têm plaquinhas. Pela data, estes morreram nesta ordem:\n\n%s.\n\nO padre mandou pintar o retrato de cada um. Os quadros estão no subsolo.\n\nE o pertence de cada um ficou guardado com ele. Ele não era um padre. Era um colecionador.\n\n— Ivo" % mortes
		"n_ruinas":
			return "Escrito com carvão na parede da igreja queimada:\n\nA CAIXA DE FERRO LÁ EMBAIXO.\nOs dois primeiros números: %d e %d.\n\n(Embaixo, em letra de criança: \"o boneco da Lia ainda tá aqui, achem ele\")" % [caixa[0], caixa[1]]
		"n_subsolo_1":
			return "As alavancas da parede leste. Uma de cada lado.\n\nO mecanismo é velho e solta em dois segundinhos. Precisa de DUAS pessoas, ao mesmo tempo.\n\nEu estou sozinho. Gil, se você estiver me ouvindo... ainda dá tempo de me ajudar."
		"n_subsolo_2":
			return "Os dois últimos números da caixa de ferro: %d e %d.\n\nFoi o Gil quem me contou, antes de... enfim.\n\nNão é só dinheiro que tem lá dentro." % [caixa[2], caixa[3]]
		"n_subsolo_3":
			return "EU ENTENDI TUDO.\n\nO padre matou quem veio ajudar na reforma, em 87. Cinco pessoas. Ele guardou o que era de cada uma.\n\nCinco pertences. Coloquem no pentagrama. DEPOIS leiam o diário dele.\n\nEle não quer matar a gente. Ele quer que alguém LEIA.\n\nA cadeira tá arrastando de novo\n\nele tá na escada\n\nele sabe meu nome"
		"diario":
			return "DIÁRIO DO PADRE EUGÊNIO — última página\n\nEu botei fogo na igreja velha para esconder o que fiz. Cinco pessoas vieram me ajudar a reformar a casa de Deus. Eu as matei, uma a uma, porque descobriram que eu desviei o dinheiro dos pobres.\n\nGuardei o que era de cada uma, porque não consegui jogar fora. Marta, Aurélio, Clara, Tomás. E a pequena Lia, que só queria brincar.\n\nDesde então eu me sento aqui, na minha cadeira, e espero alguém me dizer que acabou. Chamo gente de fora, pago com o que sobrou, e todos fogem — ou eu os assusto de tanta vergonha.\n\nSe você leu isto, eu não preciso mais esperar.\n\nPerdão."
	return "(o papel está ilegível)"
