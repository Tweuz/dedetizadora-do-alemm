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

const CORES_VELAS: Array[String] = ["vermelha", "azul", "âmbar", "verde", "roxa"]
const VITIMAS: Array[String] = ["Marta", "Aurélio", "Clara", "Tomás"]
const NOMES_PERTENCES: Array[String] = [
	"Aliança de Marta", "Chapéu de Aurélio", "Medalhão de Clara",
	"Relógio de Tomás", "Boneco de Lia",
]

# Lugares onde bilhetes podem aparecer: id -> [zona, posição, modo]
# modo: poste_s/n/e/w = papel colado na face do poste de luz; vazio = folha deitada (altar/subsolo).
# UM bilhete por poste. Em cima (s_cima_*) só entram os bilhetes de NOTAS_CIMA; embaixo (s_sub_*)
# só os de NOTAS_BAIXO. Os bilhetes de história fixos ficam sempre no mesmo lugar.
const SPOTS: Dictionary = {
	"s_portao": ["livre", Vector3(2.8, 0.0, 21.0), "poste_s"],
	"s_banco_leste": ["capela", Vector3(-4.5, 0.0, -18.0), "poste_s"],
	"s_altar": ["capela", Vector3(-0.9, 1.13, -43.3), ""],
	"s_cima_1": ["livre", Vector3(-38.0, 0.0, 15.0), "poste_e"],
	"s_cima_2": ["livre", Vector3(38.0, 0.0, 15.0), "poste_w"],
	"s_cima_3": ["livre", Vector3(-38.0, 0.0, -15.0), "poste_e"],
	"s_cima_4": ["livre", Vector3(38.0, 0.0, -15.0), "poste_w"],
	"s_cima_5": ["livre", Vector3(-15.0, 0.0, -3.0), "poste_e"],
	"s_cima_6": ["livre", Vector3(15.0, 0.0, -3.0), "poste_w"],
	"s_cima_7": ["coveiro", Vector3(-57.0, 0.0, -16.0), "poste_e"],
	"s_cima_8": ["galpao", Vector3(58.0, 0.0, -29.0), "poste_w"],
	"s_cima_9": ["cripta", Vector3(-31.0, 0.0, -100.0), "poste_s"],
	"s_cima_10": ["livre", Vector3(12.0, 0.0, -62.0), "poste_s"],
	"s_cima_11": ["livre", Vector3(-36.0, 0.0, -50.0), "poste_e"],
	"s_cima_12": ["livre", Vector3(33.5, 0.0, -50.0), "poste_w"],
	"s_cima_13": ["livre", Vector3(-30.0, 0.0, -80.0), "poste_e"],
	"s_cima_14": ["livre", Vector3(30.0, 0.0, -80.0), "poste_w"],
	"s_sub_1": ["subsolo", Vector3(17.5, -3.47, -16.0), ""],
	"s_sub_2": ["subsolo", Vector3(13.2, -3.47, -21.6), ""],
	"s_sub_3": ["subsolo", Vector3(15.5, -3.47, -24.0), ""],
	"s_sub_4": ["subsolo", Vector3(23.5, -3.47, -21.0), ""],
	"s_sub_5": ["subsolo", Vector3(22.0, -3.47, -35.5), ""],
	"s_sub_6": ["fundo", Vector3(33.5, -6.97, -50.0), ""],
	"s_sub_7": ["fundo", Vector3(4.0, -6.97, -60.0), ""],
	"s_sub_8": ["fundo", Vector3(46.0, -6.97, -51.0), ""],
}
# Bilhetes que sempre ficam no mesmo lugar (história)
const SPOTS_FIXOS: Dictionary = {"s_portao": "n_portao", "s_altar": "n_capela_2", "s_sub_3": "n_subsolo_3", "s_banco_leste": "n_banco"}
# Só aparecem EM CIMA (a ordem das velas é obrigatória lá: sem ela não se abre a grade do subsolo)
const NOTAS_CIMA: Array[String] = ["n_h_seq_0", "n_h_seq_1", "n_h_seq_2", "n_h_seq_3", "n_h_velas", "n_h_retratos", "n_h_alavancas", "n_h_cofre_0", "n_h_caixa_0",
	"n_tumulo_1", "n_tumulo_2", "n_tumulo_3", "n_coveiro_2"]
# Só aparecem EMBAIXO (no subsolo)
const NOTAS_BAIXO: Array[String] = ["n_h_cofre_1", "n_h_caixa_1", "n_subsolo_1", "n_subsolo_2", "n_h_fusiveis", "n_subsolo_4", "n_subsolo_5"]
# Onde cada pista NÃO pode ficar (zonas que só abrem depois da própria pista)
const PROIBIDO: Dictionary = {
	"n_h_velas": ["capela", "cripta"],
	"n_h_cofre_0": ["coveiro", "cripta"],
}
# Os 4 SELOS: construções nas pontas do cemitério. Cada uma tem 4 peças que se tocam numa ordem (sorteada
# pela semente, dita num bilhete). Com os 4 selos acesos, algo se abre nas ruínas e aparece o 5º pertence.
const Sub2 := preload("res://scripts/subsolo2.gd")
const SEQ_POS: Array[Vector3] = [Vector3(-58, 0, -110), Vector3(58, 0, -110), Vector3(-62, 0, -60), Vector3(62, 0, -60)]
const SEQ_NOMES: Array = [
	["Corda do Corvo", "Corda do Anjo", "Corda da Coroa", "Corda da Cruz"],
	["Pedra Vermelha", "Pedra Azul", "Pedra Branca", "Pedra Preta"],
	["Lápide do Menino", "Lápide da Freira", "Lápide do Coveiro", "Lápide do Soldado"],
	["Espelho Rachado", "Espelho Embaçado", "Espelho Dourado", "Espelho Negro"],
]
const SEQ_TITULO: Array[String] = ["a torre dos sinos", "o poço seco", "o jardim das lápides", "a sala dos espelhos"]
const MAX_ERROS: int = 2
const TEMPO_TRAVADO: float = 45.0

var estado: Dictionary = {}
var dados: Dictionary = {}          # tudo que depende da semente (iguais em todos os jogadores)

# Só o servidor usa:
var _prog_velas: Array[int] = []
var _erros_velas: int = 0
var _velas_resetando: bool = false
const MAX_ERROS_VELAS: int = 3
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
var _leitura_t: float = 0.0
var _travei_jogador: bool = false
var _nota_pos: Vector3 = Vector3.ZERO
var _aviso_ate: float = 0.0
var _dica: Label = null
var _dica_ate: float = 0.0
var _dica_tempo: float = 0.0

func _ready() -> void:
	_montar_ui()

# 0 = Casual, 1 = Médio, 2 = Pesadelo
func dificuldade() -> int:
	return int(estado.get("dificuldade", 1))

func tem(id: String) -> bool:
	return estado.get(id, false) == true

# ==============================================================================
# INÍCIO DA PARTIDA (servidor sorteia a semente; todos geram os mesmos puzzles)
# ==============================================================================

func solo() -> bool:
	return estado.get("solo", false) == true

func iniciar_partida(semente: int = 0, dif: int = 1, modo_solo: bool = false) -> void:
	if not multiplayer.is_server():
		return
	_definir("dificuldade", clampi(dif, 0, 2))
	_definir("solo", modo_solo)
	if semente == 0:
		semente = randi() % 900000 + 100000
	_definir("semente", semente)
	print("[HISTÓRIA] Semente da partida: %d | velas=%s cofre=%s retratos=%s caixa=%s" % [
		semente, dados.get("ordem_velas"), dados.get("cofre"), dados.get("ordem_retratos"), dados.get("caixa")])

func _gerar_dados(semente: int) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = semente
	var velas: Array[int] = [0, 1, 2, 3, 4]
	var retr: Array[int] = [0, 1, 2, 3]
	_embaralhar(velas, r)
	_embaralhar(retr, r)
	var cofre: Array[int] = []
	var caixa: Array[int] = []
	for i in range(6):
		cofre.append(r.randi_range(0, 9))
	for i in range(6):
		caixa.append(r.randi_range(0, 9))
	var seqs: Array = []
	for k in range(4):
		var o: Array[int] = [0, 1, 2, 3]
		_embaralhar(o, r)
		seqs.append(o)
	# Fusíveis: quais dos 5 interruptores ficam LIGADOS (2 ou 3)
	var fus: Array = [false, false, false, false, false]
	var idx: Array = [0, 1, 2, 3, 4]
	_embaralhar(idx, r)
	for q in range(r.randi_range(2, 3)):
		fus[idx[q]] = true
	dados = {"fusiveis": fus, "ordem_velas": velas, "ordem_retratos": retr, "cofre": cofre, "caixa": caixa, "ordem_seq": seqs}
	dados["notas"] = _sortear_notas(r)
	dados["semente_pilhas"] = semente + 777
	# Espelhos (3): ângulo certo de cada um, em passos de 45 graus (1..7; todos começam em 0)
	var esp: Array = []
	var rr := RandomNumberGenerator.new()
	rr.seed = semente + 4242
	for q in range(3):
		esp.append(rr.randi_range(1, 7))
	dados["espelhos"] = esp

# Sorteia onde cada bilhete fica. Devolve {spot_id: nota_id}
func _sortear_notas(r: RandomNumberGenerator) -> Dictionary:
	for tentativa in range(40):
		var mapa: Dictionary = SPOTS_FIXOS.duplicate()
		var deu_certo: bool = true
		for grupo in [[NOTAS_CIMA, "s_cima_"], [NOTAS_BAIXO, "s_sub_"]]:
			var livres: Array = []
			for k in SPOTS:
				if String(k).begins_with(grupo[1]) and not mapa.has(k):
					livres.append(k)
			var notas: Array = (grupo[0] as Array).duplicate()
			# as que têm restrição primeiro
			notas.sort_custom(func(x, y): return PROIBIDO.has(x) and not PROIBIDO.has(y))
			for nota in notas:
				var candidatos: Array = []
				for k in livres:
					if not (PROIBIDO.get(nota, []) as Array).has(SPOTS[k][0]):
						candidatos.append(k)
				if candidatos.is_empty():
					deu_certo = false
					break
				var escolhido: String = candidatos[r.randi_range(0, candidatos.size() - 1)]
				mapa[escolhido] = nota
				livres.erase(escolhido)
			if not deu_certo:
				break
		if deu_certo:
			return mapa
	push_error("Sorteio de bilhetes falhou 40 vezes: só os bilhetes fixos foram colocados")
	return SPOTS_FIXOS.duplicate()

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
	_spawn_pertence(1, Vector3(-32.0, 1.15, -106.5))
	_spawn_pilhas()

# Pilhas da lanterna: ficam no chão ao lado de lugares de bilhete (mesma semente = mesmos lugares).
# Casual tem mais, Pesadelo menos. Gerador próprio para não mexer nos sorteios dos puzzles.
const PILHAS_POR_DIF: Array[int] = [7, 5, 3]
func _spawn_pilhas() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = int(dados.get("semente_pilhas", 1))
	var lugares: Array = SPOTS.keys()
	lugares.sort()
	_embaralhar(lugares, r)
	var n: int = PILHAS_POR_DIF[clampi(dificuldade(), 0, 2)]
	for i in range(mini(n, lugares.size())):
		_spawn_item("pilha", "Pilha", pos_pilha(lugares[i]), Color(0.2, 0.7, 0.3))

# Onde fica a pilha de um lugar de bilhete: no chão, ao lado do bilhete (não em cima do poste).
# Deslocamento por lugar conferido em tests/pilhas_lugares.gd (Claude Code, rodada 9).
const PILHA_DESLOC: Dictionary = {}
func pos_pilha(spot: String) -> Vector3:
	var p: Vector3 = SPOTS[spot][1]
	var d: Vector3 = PILHA_DESLOC.get(spot, Vector3(0.8, 0.0, 0.5))
	return Vector3(p.x + d.x, p.y + 0.3 + d.y, p.z + d.z)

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

# ---------------- ESCONDERIJOS (ver esconderijos_mundo.gd e ghost.State.ESCONDERIJO) ----------------
var _esc_cd: Dictionary = {}

func _no_esconderijo(id: String) -> Node:
	for n in get_tree().get_nodes_in_group("interactables"):
		if n.get("id") == id:
			return n
	return null

func _pedido_esc(id: String, jogador: Node) -> void:
	if jogador == null or jogador.get("is_dead") == true or jogador.get("_em_captura") == true:
		return
	if int(jogador.get("escondido_em")) >= 0:
		return
	var no: Node = _no_esconderijo(id)
	if no == null:
		return
	var k: int = id.get_slice("_", 1).to_int()
	var ocupado := false
	for p in get_tree().get_nodes_in_group("players"):
		if p != jogador and int(p.get("escondido_em")) == k:
			ocupado = true
	if ocupado:
		_avisar_peer(str(jogador.name).to_int(), "Já tem alguém escondido aqui.")
		return
	jogador.rpc_esconder.rpc(k, no.get_meta("dentro"), no.get_meta("frente_pos"), float(no.get_meta("yaw")))
	var padre: Node = get_tree().get_first_node_in_group("ghost")
	if padre and padre.has_method("jogador_escondeu"):
		var visto: bool = padre.current_state == 1 and padre._current_target_player == jogador
		if not visto and (padre as Node3D).global_position.distance_to((jogador as Node3D).global_position) < 18.0 and padre.has_method("_has_line_of_sight"):
			visto = padre._has_line_of_sight(jogador)
		padre.jogador_escondeu(jogador, visto)

func _pedido_esc_sair(jogador: Node) -> void:
	if jogador == null or int(jogador.get("escondido_em")) < 0:
		return
	var t: float = Time.get_ticks_msec() / 1000.0
	if t < float(_esc_cd.get(jogador, 0.0)):
		return
	var padre: Node = get_tree().get_first_node_in_group("ghost")
	if padre and padre.get("_esc_player") == jogador and int(padre.get("_esc_fase")) >= 1:
		_avisar_peer(str(jogador.name).to_int(), "Ele está bem do lado de fora. Fique quieto.")
		return
	_esc_cd[jogador] = t + 1.0
	jogador.rpc_esconder.rpc(-1, jogador.get("esc_dentro"), jogador.get("esc_frente"), 0.0)

func _jogador(peer: int) -> Node:
	for p in get_tree().get_nodes_in_group("players"):
		if str(p.name).to_int() == peer:
			return p
	return null

# Ids com número só valem dentro do intervalo (cliente malicioso/erro não cria estado novo)
# Inteiro escrito do jeito exato ("1", não "01" nem "+1") dentro de [0, limite)
func _int_exato(t: String, limite: int) -> bool:
	return t.is_valid_int() and str(t.to_int()) == t and t.to_int() >= 0 and t.to_int() < limite

func _id_valido(id: String) -> bool:
	var sufixo: String = id.get_slice("_", 1) if id.contains("_") else ""
	if id.begins_with("vela_"):
		return id.split("_").size() == 2 and _int_exato(sufixo, 5)
	if id.begins_with("retrato_") or id.begins_with("jaula_"):
		return id.split("_").size() == 2 and _int_exato(sufixo, 4)
	if id.begins_with("alavanca_"):
		return _alavanca_ms.has(id)
	if id.begins_with("seq_"):
		var partes: PackedStringArray = id.split("_")
		return partes.size() == 3 and _int_exato(partes[1], 4) and _int_exato(partes[2], 4)
	if id.begins_with("fus_") or id.begins_with("pent_"):
		return id.split("_").size() == 2 and _int_exato(sufixo, 5)
	if id.begins_with("espelho_"):
		return id.split("_").size() == 2 and _int_exato(sufixo, 3)
	if id.begins_with("esc_"):
		return id == "esc_sair" or (id.split("_").size() == 2 and _int_exato(sufixo, 16))
	if id.begins_with("cofre_d") or id.begins_with("caixa_d"):
		return _int_exato(id.substr(7), 6)
	return true

func _servidor_processa(id: String, remetente: int) -> void:
	if not _id_valido(id):
		return
	# Chamados da noite (Vigília): quem decide é o nó "Noite"
	if id.begins_with("ch_"):
		var noite: Node = get_parent().get_node_or_null("Noite") if get_parent() else null
		if noite and noite.has_method("processar"):
			noite.processar(id, remetente)
		return
	var jogador: Node = _jogador(remetente)
	if id == "esc_sair":
		_pedido_esc_sair(jogador)
		return
	# Distância: o servidor confere se quem pediu está perto do objeto (anti-trapaça/bug)
	if not _perto_do_objeto(id, jogador):
		return
	if id == "banco_secreto":
		if not tem(id):
			_definir(id, true)
	elif id.begins_with("vela_"):
		_pedido_vela(id, jogador)
	elif id == "porta_subsolo":
		_pedido_porta(id, "chave_subsolo", remetente, jogador, "A grade do subsolo está trancada com cadeado. Falta a chave.")
	elif id == "porta_cripta":
		_pedido_porta(id, "chave_cripta", remetente, jogador, "Trancada. O coveiro deve ter guardado a chave.")
	elif id.begins_with("cofre_d") or id.begins_with("caixa_d"):
		_pedido_digito(id)
	elif id == "cofre_ok" or id == "caixa_ok":
		_pedido_confirmar(id.get_slice("_", 0), remetente, jogador)
	elif id.begins_with("seq_"):
		_pedido_seq(id)
	elif id.begins_with("fus_"):
		_pedido_fusivel(id)
	elif id.begins_with("retrato_"):
		_pedido_retrato(id)
	elif id.begins_with("alavanca_"):
		_pedido_alavanca(id)
	elif id.begins_with("jaula_"):
		_pedido_jaula(id.get_slice("_", 1).to_int(), remetente, jogador)
	elif id.begins_with("esc_"):
		_pedido_esc(id, jogador)
	elif id == "sino":
		_pedido_sino()
	elif id.begins_with("espelho_"):
		_pedido_espelho(id.get_slice("_", 1).to_int(), remetente)
	elif id == "ritual_vela":
		_pedido_ritual(remetente, jogador)
	elif id.begins_with("pent_"):
		_pedido_pent(id.get_slice("_", 1).to_int(), remetente, jogador)
	elif id == "pentagrama":
		_pedido_pentagrama(remetente, jogador)
	elif id == "diario_lido":
		if tem("pentagrama_completo") and not tem("final"):
			_definir("final", true)

# Alcance máximo (m) entre o jogador e o objeto interagível. Sem nó com esse id = não checa.
const ALCANCE_INTERACAO: float = 5.0

func _perto_do_objeto(id: String, jogador: Node) -> bool:
	if not (jogador is Node3D):
		return false
	var alvo_id: String = "diario" if id == "diario_lido" else id
	for n in get_tree().get_nodes_in_group("interactables"):
		if n is Node3D and n.get("id") == alvo_id:
			return (jogador as Node3D).global_position.distance_to((n as Node3D).global_position) <= ALCANCE_INTERACAO
	# Sem nó com esse id: só passa quem não tem objeto no mundo (ids de puzzle sem nó são recusados)
	return not (id.begins_with("vela_") or id.begins_with("retrato_") or id.begins_with("jaula_") or id.begins_with("seq_") or id.begins_with("fus_") or id.begins_with("pent_") or id.begins_with("esc_") or id.begins_with("espelho_") or id == "sino" or id == "ritual_vela" or id.begins_with("cofre_") or id.begins_with("caixa_") or id.begins_with("alavanca_"))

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
		if k != "semente" and not str(k).ends_with("_alarme") and not str(k).ends_with("_batida"):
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
	if tem("altar_aberto") or tem(id) or _velas_resetando:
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
			var extra: String = "" if _prog_velas.size() > 1 else " Acenda na ordem do bilhete. Se errar, todas se apagam."
			avisar.rpc("Vela certa! (%d/%d)%s" % [_prog_velas.size(), ordem.size(), extra])
		return
	# Errou: a vela acende, depois TODAS se apagam e a capela faz barulho
	_definir(id, true)
	_prog_velas.clear()
	_erros_velas += 1
	_velas_resetando = true
	_barulho_em(Vector3(0, 1, -40), 30.0)
	avisar.rpc("Ordem errada! Erros: %d/%d. As velas se apagaram, recomece. A ordem está num bilhete fora da capela." % [mini(_erros_velas, MAX_ERROS_VELAS), MAX_ERROS_VELAS])
	if _erros_velas >= MAX_ERROS_VELAS:
		# Muitos erros: o padre acorda antes de o puzzle terminar
		var f: Node = get_tree().get_first_node_in_group("ghost")
		if f and f.has_method("provoke"):
			f.provoke(jogador, "errou as velas")
		avisar.rpc("A cadeira range. Algo se levanta atrás do altar...")
	var t := get_tree().create_timer(1.1)
	t.timeout.connect(func():
		for i in range(5):
			if tem("vela_%d" % i):
				_definir("vela_%d" % i, false)
		_velas_resetando = false)

func _resolver_altar(jogador: Node) -> void:
	_definir("altar_aberto", true)
	_spawn_item("chave_subsolo", "Chave do Subsolo", Vector3(0, 1.4, -43.3), Color(0.2, 0.8, 0.9))
	# A cadeira range e, depois de um tempo para pegar a chave e chegar na escada, o padre levanta
	# e vai até ONDE VOCÊ ESTAVA no altar (não até onde você está). Casual 30 s, Médio 20 s, Pesadelo 6 s (+10 s no solo)
	var atraso: float = [30.0, 20.0, 6.0][clampi(dificuldade(), 0, 2)] + (10.0 if solo() else 0.0)
	var onde: Vector3 = (jogador as Node3D).global_position if jogador is Node3D else Vector3.ZERO
	var t := get_tree().create_timer(atraso)
	t.timeout.connect(func():
		var f: Node = get_tree().get_first_node_in_group("ghost")
		if f and f.has_method("provoke") and is_instance_valid(jogador):
			f.provoke(jogador, "primeiro puzzle (velas)")
			if onde != Vector3.ZERO:
				f._last_seen_player_pos = onde)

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
	if tem(prefixo + "_aberto") or tem(prefixo + "_travado"):
		return
	var atual: int = int(estado.get(id, 0))
	_definir(id, (atual + 1) % 10)

func _pos_cofre(prefixo: String) -> Vector3:
	return Vector3(-58.0, 1.0, -9.0) if prefixo == "cofre" else Vector3(15.0, -3.0, -14.0)

func _pedido_confirmar(prefixo: String, peer: int, jogador: Node) -> void:
	if tem(prefixo + "_aberto"):
		return
	if tem(prefixo + "_travado"):
		_avisar_peer(peer, "O mecanismo travou. Espere um pouco...")
		return
	var codigo: Array = dados.get(prefixo, [])
	if codigo.is_empty():
		return
	var certo: bool = true
	for i in range(codigo.size()):
		if int(estado.get("%s_d%d" % [prefixo, i], 0)) != codigo[i]:
			certo = false
			break
	if certo:
		_definir(prefixo + "_aberto", true)
		if prefixo == "cofre":
			_spawn_item("chave_cripta", "Chave da Cripta", Vector3(-58.0, 0.6, -9.8), Color(0.9, 0.85, 0.1))
		else:
			_spawn_pertence(4, Vector3(15.0, -3.1, -14.3))
		return
	# Errou: os discos voltam a zero
	var erros: int = int(estado.get(prefixo + "_erros", 0)) + 1
	_definir(prefixo + "_erros", erros)
	for i in range(codigo.size()):
		_definir("%s_d%d" % [prefixo, i], 0)
	if erros < MAX_ERROS:
		# 1º erro: só um aviso, sem barulho
		_avisar_peer(peer, "Errado. Mais um erro e o alarme dispara!")
		return
	# 2º erro: BARULHÃO e o padre vem até aqui
	_definir(prefixo + "_alarme", Time.get_ticks_msec())
	var f: Node = get_tree().get_first_node_in_group("ghost")
	if f and f.has_method("alertar"):
		f.alertar(_pos_cofre(prefixo), jogador)
	_definir(prefixo + "_travado", true)
	var t := get_tree().create_timer(TEMPO_TRAVADO)
	t.timeout.connect(func():
		_definir(prefixo + "_erros", 0)
		_definir(prefixo + "_travado", false))

func _pedido_retrato(id: String) -> void:
	if tem("retratos_ok") or tem(id) or _resetando_retratos:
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
			_spawn_pertence(2, Vector3(10.8, -3.1, -26.5))
	else:
		_prog_retratos.clear()
		_barulho_em(Vector3(15, -3, -24), 20.0)
		_resetando_retratos = true
		var t := get_tree().create_timer(0.8)
		t.timeout.connect(func():
			_resetando_retratos = false
			for i in range(4):
				if tem("retrato_%d" % i):
					_definir("retrato_%d" % i, false))

# ---------------- SELOS (4 puzzles de sequência nas pontas do mapa) ----------------
var _prog_seq: Dictionary = {}   # k -> Array[int] das peças já tocadas na ordem certa

var _resetando_retratos: bool = false
var _resetando_seq: Dictionary = {}

func _pedido_seq(id: String) -> void:
	var partes: PackedStringArray = id.split("_")
	var k: int = partes[1].to_int()
	var i: int = partes[2].to_int()
	var seqs: Array = dados.get("ordem_seq", [])
	if seqs.is_empty() or tem("selo_%d" % k) or tem(id) or _resetando_seq.get(k, false):
		return
	var ordem: Array = seqs[k]
	var feitos: Array = _prog_seq.get(k, [])
	if i == ordem[feitos.size()]:
		feitos.append(i)
		_prog_seq[k] = feitos
		_definir(id, true)
		if feitos.size() >= ordem.size():
			_definir("selo_%d" % k, true)
			_checar_selos()
	else:
		_prog_seq[k] = []
		_barulho_em(SEQ_POS[k], 45.0)
		_resetando_seq[k] = true
		var t := get_tree().create_timer(0.8)
		t.timeout.connect(func():
			_resetando_seq[k] = false
			for j in range(4):
				if tem("seq_%d_%d" % [k, j]):
					_definir("seq_%d_%d" % [k, j], false))

func _checar_selos() -> void:
	if tem("selos_ok"):
		return
	for k in range(4):
		if not tem("selo_%d" % k):
			return
	_definir("selos_ok", true)
	for p in get_tree().get_nodes_in_group("players"):
		if is_instance_valid(p):
			_avisar_peer(str(p.name).to_int(), "Os quatro selos se acenderam. Lá embaixo, algo se mexeu no fundo do subsolo.")
	_checar_cofre_fundo()

# ---------------- FUSÍVEIS (2º subsolo): 5 interruptores, o bilhete diz quais ficam ligados ----------------
func _pedido_fusivel(id: String) -> void:
	if tem("fusiveis_ok"):
		return
	var certo: Array = dados.get("fusiveis", [])
	if certo.size() != 5:
		return
	_definir(id, not bool(estado.get(id, false)))
	_barulho_em(Sub2.fus_pos(2), 10.0)
	for i in range(5):
		if bool(estado.get("fus_%d" % i, false)) != bool(certo[i]):
			return
	_definir("fusiveis_ok", true)
	for p in get_tree().get_nodes_in_group("players"):
		if is_instance_valid(p):
			_avisar_peer(str(p.name).to_int(), "A energia voltou. Uma tranca pesada cedeu no fundo da sala ao norte.")
	_checar_cofre_fundo()

# O 5º pertence aparece na cela do fundo quando a energia voltou E os 4 selos estão acesos
func _checar_cofre_fundo() -> void:
	if tem("cofre_fundo_aberto") or not (tem("selos_ok") and tem("fusiveis_ok")):
		return
	_definir("cofre_fundo_aberto", true)
	_spawn_pertence(5, Sub2.PERTENCE_POS)

func _pedido_alavanca(id: String) -> void:
	if tem("alavancas_ok") or tem(id) or not _alavanca_ms.has(id):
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
		_spawn_pertence(3, Vector3(28.3, -3.1, -24.0))

# Um pertence por vez: cada ponta da estrela é de uma vítima (pent_0..4 = pertence_1..5)
func _pedido_pent(k: int, peer: int, jogador: Node) -> void:
	if tem("pentagrama_completo") or jogador == null or k < 0 or k > 4:
		return
	var n: int = k + 1
	if tem("pentagrama_p%d" % n):
		return
	var item_id: String = "pertence_%d" % n
	if not (jogador.has_method("tem_item") and jogador.tem_item(item_id)):
		_avisar_peer(peer, "Este lugar é de %s. Você ainda não tem o pertence." % VITIMAS_5[k])
		return
	jogador.server_remove_item(item_id)
	_definir("pentagrama_p%d" % n, true)
	var colocados: int = int(estado.get("pentagrama_n", 0)) + 1
	_definir("pentagrama_n", colocados)
	if colocados >= 5:
		_pentagrama_cheio(peer)

const VITIMAS_5: Array[String] = ["Marta", "Aurélio", "Clara", "Tomás", "Lia"]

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
		_pentagrama_cheio(peer)

# 5 pontas cheias: falta a PROCISSÃO DA VELA (ritual_vela) até o centro; só aí o pentagrama completa
func _pentagrama_cheio(peer: int) -> void:
	if tem("pentagrama_cheio"):
		return
	_definir("pentagrama_cheio", true)
	for p in get_tree().get_nodes_in_group("players"):
		_avisar_peer(str(p.name).to_int(), "As cinco pontas estão cheias. Falta a vela do altar da capela. Leve até o centro do pentagrama, andando, sem se esconder e sem deixar apagar.")

# ---------------- SINO E ÓRGÃO (no lugar da ordem dos retratos escrita no bilhete) ----------------
# O sino da capela toca as 4 notas na ordem certa; cada retrato do subsolo é um tubo do órgão com uma nota.
var _sino_cd: float = 0.0
func _pedido_sino() -> void:
	var t: float = Time.get_ticks_msec() / 1000.0
	if t < _sino_cd:
		return
	_sino_cd = t + 7.0
	_definir("sino_toque", int(estado.get("sino_toque", 0)) + 1)
	var padre: Node = get_tree().get_first_node_in_group("ghost")
	if padre and padre.has_method("hear_noise"):
		padre.hear_noise(SINO_POS, 45.0)

const SINO_POS := Vector3(-4.0, 1.2, -41.2)

# ---------------- ESPELHOS E LUZ (no lugar dos dígitos da caixa de ferro) ----------------
func _pedido_espelho(i: int, peer: int) -> void:
	if tem("caixa_aberto") or i < 0 or i > 2:
		return
	var novo: int = (int(estado.get("espelho_%d" % i, 0)) + 1) % 8
	_definir("espelho_%d" % i, novo)
	var alvo: Array = dados.get("espelhos", [])
	if alvo.size() < 3:
		return
	var alcance: int = 0
	for q in range(3):
		if int(estado.get("espelho_%d" % q, 0)) == int(alvo[q]):
			alcance += 1
		else:
			break
	if alcance != int(estado.get("espelhos_alcance", 0)):
		_definir("espelhos_alcance", alcance)
	if alcance >= 3:
		_definir("caixa_aberto", true)
		_spawn_pertence(4, Vector3(15.0, -3.1, -14.3))

# ---------------- PROCISSÃO DA VELA (último passo antes do pentagrama) ----------------
const PENT_CENTRO_POS := Vector3(25.0, -3.5, -33.0)
var _ritual_peer: int = 0
var _ritual_pos_ant: Vector3 = Vector3.ZERO
var _ritual_t: float = 0.0

func _pedido_ritual(peer: int, jogador: Node) -> void:
	if tem("pentagrama_completo") or jogador == null or int(estado.get("ritual_vela", 0)) > 0:
		return
	if not tem("pentagrama_cheio"):
		_avisar_peer(peer, "Uma vela velha, sem chama. Ainda não é a hora.")
		return
	_ritual_peer = peer
	_ritual_pos_ant = (jogador as Node3D).global_position
	_ritual_t = 0.0
	_definir("ritual_vela", peer)
	_avisar_peer(peer, "Você pegou a vela acesa. ANDE: se correr, se esconder ou for pego, ela apaga. Leve ao centro do pentagrama.")

func _apagar_ritual(motivo: String) -> void:
	var peer: int = _ritual_peer
	_ritual_peer = 0
	_definir("ritual_vela", 0)
	_avisar_peer(peer, motivo + " Volte ao altar da capela.")

func _vigiar_ritual(delta: float) -> void:
	if _ritual_peer <= 0:
		return
	var j: Node = _jogador(_ritual_peer)
	if j == null or j.get("is_dead") == true or j.get("_em_captura") == true:
		_apagar_ritual("A chama se apagou.")
		return
	if int(j.get("escondido_em")) >= 0:
		_apagar_ritual("Dentro do armário a chama se apagou.")
		return
	var pos: Vector3 = (j as Node3D).global_position
	if Vector2(pos.x - PENT_CENTRO_POS.x, pos.z - PENT_CENTRO_POS.z).length() < 2.3 and absf(pos.y - PENT_CENTRO_POS.y) < 2.5:
		_ritual_peer = 0
		_definir("ritual_vela", 0)
		_definir("pentagrama_completo", true)
		return
	_ritual_t += delta
	if _ritual_t >= 0.5:
		var vel: float = pos.distance_to(_ritual_pos_ant) / _ritual_t
		_ritual_pos_ant = pos
		_ritual_t = 0.0
		if vel > 4.8 and vel < 20.0:   # acima disso = teleporte (captura), não corrida
			_apagar_ritual("Você correu: a chama se apagou.")

# ---------------- JAULAS (4 lugares de prender; ver jaulas_mundo.gd) ----------------
var _arrombando: Dictionary = {}   # índice da jaula -> true enquanto forçam o cadeado

var _jm_cache: Node = null
func _jaulas_mundo() -> Node:
	if not is_instance_valid(_jm_cache):
		_jm_cache = get_tree().root.find_child("JaulasMundo", true, false)
	return _jm_cache

# Sem ninguém livre para ajudar, o preso é solto depois de 30 s (evita partida travada)
var _sem_ajuda: Dictionary = {}

func _vigiar_jaulas(delta: float) -> void:
	if multiplayer.multiplayer_peer == null or multiplayer.multiplayer_peer.get_connection_status() != MultiplayerPeer.CONNECTION_CONNECTED or not multiplayer.is_server():
		return
	var jm: Node = _jaulas_mundo()
	if jm == null:
		return
	for i in range(jm.quantidade()):
		var preso: Node = preso_na_jaula(i)
		# O preso saiu da partida (ou morreu) com a jaula fechada: abre e tira o cadeado
		if preso == null and _preso_de.has(i) and not jaula_aberta(i) and not _arrombando.has(i):
			var reg = _preso_de[i]
			if not is_instance_valid(reg) or reg.get("is_dead") == true:
				_preso_de.erase(i)
				_definir("jaula_%d_cadeado" % i, false)
				_definir("jaula_%d_porta" % i, true)
		if preso == null or jaula_aberta(i):
			_sem_ajuda.erase(i)
			continue
		var ha_ajuda := false
		for p in get_tree().get_nodes_in_group("players"):
			if p != preso and is_instance_valid(p) and p.get("is_dead") != true and p is Node3D:
				var livre := true
				for k in range(jm.quantidade()):
					if preso_na_jaula(k) == p:
						livre = false
				if livre:
					ha_ajuda = true
		if ha_ajuda:
			_sem_ajuda.erase(i)
			continue
		_sem_ajuda[i] = float(_sem_ajuda.get(i, 0.0)) + delta
		if _sem_ajuda[i] > (20.0 if solo() else 30.0):
			_sem_ajuda.erase(i)
			_definir("jaula_%d_cadeado" % i, false)
			_definir("jaula_%d_porta" % i, true)

func jaula_aberta(i: int) -> bool:
	return estado.get("jaula_%d_porta" % i, false) == true

func jaula_com_cadeado(i: int) -> bool:
	return estado.get("jaula_%d_cadeado" % i, true) == true

# Quem está preso na jaula: o jogador que o padre registrou ali (ghost.prender_na_jaula), enquanto
# estiver a menos de 1 m do centro. Um amigo que passe por perto nunca conta como preso.
var _preso_de: Dictionary = {}   # índice da jaula -> jogador

func registrar_preso(i: int, jogador: Node) -> void:
	_preso_de[i] = jogador

func preso_na_jaula(i: int) -> Node:
	var jm: Node = _jaulas_mundo()
	if jm == null or i < 0 or i >= jm.quantidade() or not _preso_de.has(i):
		return null
	var p = _preso_de[i]   # sem tipo: o jogador pode já ter sido apagado (saiu da partida); _vigiar_jaulas limpa o registro
	if not is_instance_valid(p) or not (p is Node3D) or p.get("is_dead") == true:
		return null
	var d: Vector3 = (p as Node3D).global_position - jm.centro(i)
	if Vector2(d.x, d.z).length() < 1.0 and absf(d.y) < 2.0:
		return p
	return null

# Primeira jaula sem ninguém dentro (o padre escolhe para prender)
func jaula_livre(perto_de: Vector3 = Vector3.ZERO) -> int:
	var jm: Node = _jaulas_mundo()
	if jm == null:
		return -1
	var melhor: int = -1
	var melhor_d: float = INF
	for i in range(jm.quantidade()):
		if _arrombando.has(i) or preso_na_jaula(i) != null:
			continue
		# Jaula no subsolo só vale com a grade da escada aberta (senão ninguém chega lá para soltar)
		if jm.centro(i).y < -2.0 and not tem("porta_subsolo_aberta") and not Engine.get_meta("modo_noite", false):
			continue
		var d: float = jm.centro(i).distance_to(perto_de)
		if d < melhor_d:
			melhor_d = d
			melhor = i
	return melhor

func _pedido_jaula(i: int, peer: int, jogador: Node) -> void:
	if jogador == null or i < 0 or i > 3 or jaula_aberta(i) or _arrombando.has(i):
		return
	var preso: Node = preso_na_jaula(i)
	if jogador == preso:
		_avisar_peer(peer, "Ninguém vem te ajudar... a porta vai ceder sozinha." if solo() else "A porta está fechada por fora. Grite por ajuda...")
		return
	if not jaula_com_cadeado(i):
		_definir("jaula_%d_porta" % i, true)
		return
	if jogador.has_method("tem_item") and jogador.tem_item("chave_cela"):
		jogador.server_remove_item("chave_cela")
		_definir("jaula_%d_cadeado" % i, false)
		_definir("jaula_%d_porta" % i, true)
	elif jogador.has_method("tem_item") and jogador.tem_item("pe_de_cabra"):
		_arrombar_jaula(i, peer, jogador)
	else:
		_avisar_peer(peer, "Está trancada com um cadeado. Procure algo para quebrá-lo.")

# Quebrar o cadeado com o pé de cabra leva uns 5 segundos e faz um barulho enorme
func _arrombar_jaula(i: int, peer: int, jogador: Node) -> void:
	for k in _arrombando:
		if _arrombando[k] == jogador:
			return        # uma pessoa só quebra um cadeado por vez (um pé de cabra = uma jaula)
	_arrombando[i] = jogador
	_avisar_peer(peer, "Quebrando o cadeado... isso faz MUITO barulho!")
	var jm: Node = _jaulas_mundo()
	var pos: Vector3 = jm.ponto_frente(i)
	for k in range(10):
		_definir("jaula_%d_batida" % i, Time.get_ticks_msec())
		var f: Node = get_tree().get_first_node_in_group("ghost")
		if f and f.has_method("alertar"):
			f.alertar(pos, null)
		await get_tree().create_timer(0.5).timeout
		if not is_inside_tree():
			return
		# Parou (morreu, foi capturado, se afastou ou perdeu o pé de cabra): o cadeado não quebra
		if not is_instance_valid(jogador) or jogador.get("is_dead") == true or jogador.get("_em_captura") == true \
				or not jogador.has_method("tem_item") or not jogador.tem_item("pe_de_cabra") \
				or (jogador as Node3D).global_position.distance_to(pos) > 7.0:
			_arrombando.erase(i)
			if is_instance_valid(jogador):
				_avisar_peer(peer, "Você parou de quebrar o cadeado.")
			return
	_arrombando.erase(i)
	if is_instance_valid(jogador) and jogador.has_method("server_remove_item"):
		jogador.server_remove_item("pe_de_cabra")   # o pé de cabra entorta e some
	_definir("jaula_%d_cadeado" % i, false)
	_definir("jaula_%d_porta" % i, true)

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
				_som_3d("rangido", Vector3(0, 1.0, -43.0), 6.0)
		"vela_0", "vela_1", "vela_2", "vela_3", "vela_4":
			if valor == true:
				_som_3d("pancada", Vector3(0, 1.0, -43.0), -12.0)
		"cofre_alarme", "caixa_alarme":
			var pos: Vector3 = _pos_cofre(id.get_slice("_", 0))
			_som_3d("grito", pos, 8.0)
			_som_3d("pancada", pos, 10.0)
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
	# Cutscene da sala do pentagrama, créditos e as opções (ui/tela_fim.gd)
	var tf := get_tree().get_first_node_in_group("tela_fim")
	if tf and tf.has_method("final"):
		tf.final()
		return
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

	var versao := Label.new()
	versao.text = preload("res://scripts/versao.gd").texto()
	versao.position = Vector2(8, 4)
	versao.add_theme_font_size_override("font_size", 12)
	versao.add_theme_color_override("font_color", Color(1, 1, 1, 0.55))
	_camada.add_child(versao)

	_dica = Label.new()
	_dica.visible = false
	# Rodapé, acima das legendas (antes ficava no alto e cobria a cena; rodada 9, Claude Code)
	_dica.anchor_left = 0.5; _dica.anchor_right = 0.5
	_dica.anchor_top = 1.0; _dica.anchor_bottom = 1.0
	_dica.offset_left = -310.0; _dica.offset_right = 310.0
	_dica.offset_top = -150.0; _dica.offset_bottom = -150.0
	_dica.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_dica.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_dica.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_dica.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_dica.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_dica.custom_minimum_size = Vector2(620, 0)
	_dica.add_theme_font_size_override("font_size", 17)
	_dica.add_theme_color_override("font_color", Color(0.72, 0.9, 0.95, 0.9))
	_dica.add_theme_color_override("font_outline_color", Color.BLACK)
	_dica.add_theme_constant_override("outline_size", 6)
	_camada.add_child(_dica)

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

# Dicas no topo da tela: Casual a cada ~70 s, Médio a cada ~200 s, Pesadelo nunca
func _proxima_dica() -> String:
	if not tem("altar_aberto") and not tem("porta_subsolo_aberta"):
		return "Dica: a grade de ferro ao leste da capela está trancada. A chave aparece no altar quando as velas são acesas na ordem do bilhete do poste."
	if not tem("altar_aberto"):
		return "Dica: acenda as velas do altar. A ordem das cores está num bilhete fora da capela."
	if not tem("porta_subsolo_aberta"):
		return "Dica: pegue a chave do altar, abra a grade de ferro ao leste da capela e desça a escada."
	if not tem("cofre_aberto") and not tem("porta_cripta_aberta"):
		return "Dica: o cofre do cemitério guarda a chave da cripta. Procure bilhetes com os números."
	if not tem("retratos_ok"):
		return "Dica: toque o sino da capela e escute as 4 notas. No subsolo, toque os quadros na mesma ordem (um escuta, outro toca)."
	if not tem("alavancas_ok"):
		return "Dica: as alavancas da sala leste do subsolo precisam ser puxadas quase juntas."
	if not tem("selos_ok"):
		return "Dica: há quatro selos nas pontas do cemitério; os bilhetes dizem a ordem das peças. Com os quatro acesos e a energia religada, o último pertence aparece no fundo do 2º subsolo."
	if not tem("fusiveis_ok"):
		return "Dica: a escada ao norte da sala do pentagrama desce ao 2º subsolo. Ligue os fusíveis como o bilhete manda."
	if not tem("caixa_aberto"):
		return "Dica: na sala sul do subsolo, gire os 3 espelhos um de cada vez, do primeiro ao último, até a luz chegar na caixa de ferro."
	if not tem("pentagrama_cheio"):
		return "Dica: leve os 5 pertences das vítimas até o pentagrama do subsolo."
	if not tem("pentagrama_completo"):
		return "Dica: pegue a vela no altar da capela e leve ao centro do pentagrama, andando e sem apagar."
	return "Dica: leia o diário do padre, no pentagrama."

func _atualiza_dicas(delta: float) -> void:
	if _dica == null:
		return
	var agora: float = Time.get_ticks_msec() / 1000.0
	if _dica.visible and agora > _dica_ate:
		_dica.visible = false
	var d: int = dificuldade()
	if d >= 2 or tem("final") or not estado.has("semente"):
		return
	var noite: Node = get_parent().get_node_or_null("Noite") if get_parent() else null
	if noite and noite.get("monta_casa") == true:
		return   # na Vigília não existe grade, cofre nem pentagrama: a dica mandava procurar coisa que não está lá
	_dica_tempo += delta
	var intervalo: float = 70.0 if d == 0 else 200.0
	if _dica_tempo >= intervalo and _meu_jogador() != null:
		_dica_tempo = 0.0
		_dica.text = _proxima_dica()
		_dica.visible = true
		_dica_ate = agora + 8.0

func _process(_delta: float) -> void:
	if multiplayer.has_multiplayer_peer() and multiplayer.is_server():
		_vigiar_ritual(_delta)
	_atualiza_dicas(_delta)
	_vigiar_jaulas(_delta)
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
	# Espectador sai do grupo "players": procura direto na pasta dos jogadores
	var pasta: Node = get_tree().root.find_child("Players", true, false)
	if pasta:
		for p in pasta.get_children():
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
	_leitura_t = Time.get_ticks_msec() / 1000.0
	var eu: Node3D = _meu_jogador()
	if eu and "cutscene_lock" in eu and not eu.cutscene_lock:
		eu.cutscene_lock = true
		_travei_jogador = true
	_texto.text = texto_nota(id) + "\n\n— Aperte [E] ou [Esc] para fechar e voltar a andar —"
	_painel.visible = true
	_ajustar_painel()
	_inventario_visivel(false)
	if id == "diario":
		pedir.rpc_id(1, "diario_lido")

# Bilhete comprido (fusíveis, "EU ENTENDI TUDO") passava da tela em 720p: alarga o papel
# e, se ainda não couber, diminui a letra. (Rodada 8, Claude Code; só a UI.)
func _ajustar_painel() -> void:
	var alt_tela: float = _painel.get_viewport_rect().size.y if _painel.is_inside_tree() else 720.0
	var limite: float = alt_tela * 0.9
	for cfg in [[520, 19], [720, 19], [820, 18], [880, 16], [900, 14]]:
		_texto.custom_minimum_size = Vector2(cfg[0], 0)
		_painel.custom_minimum_size = Vector2(cfg[0] + 40, 0)
		_texto.add_theme_font_size_override("font_size", cfg[1])
		_texto.size = Vector2(cfg[0], 0)
		_painel.reset_size()
		if _painel.get_combined_minimum_size().y <= limite:
			break
	_painel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)

# Com o bilhete aberto o inventário (canto de baixo) some; ele aparecia por cima do papel.
func _inventario_visivel(sim: bool) -> void:
	var eu: Node = _meu_jogador()
	if eu:
		var inv := eu.get_node_or_null("HUD/InventoryMargin") as CanvasItem
		if inv:
			inv.visible = sim

func fechar_nota() -> void:
	_nota_aberta = ""
	if _painel:
		_painel.visible = false
	_inventario_visivel(true)
	if _travei_jogador:
		_travei_jogador = false
		var eu: Node3D = _meu_jogador()
		if eu and "cutscene_lock" in eu:
			eu.cutscene_lock = false

# E ou Esc fecham o bilhete de qualquer lugar (o jogador fica parado enquanto lê)
func _unhandled_input(event: InputEvent) -> void:
	if _nota_aberta == "" or _painel == null or not _painel.visible:
		return
	if Time.get_ticks_msec() / 1000.0 - _leitura_t < 0.25:
		return
	if event.is_action_pressed("interact") or event.is_action_pressed("ui_cancel"):
		fechar_nota()
		get_viewport().set_input_as_handled()

func _ordem_texto(ordem: Array, nomes: Array) -> String:
	var partes: Array[String] = []
	for i in ordem:
		partes.append(str(nomes[i]))
	return ", ".join(partes)

func _par(codigo: Array, i: int) -> String:
	return "%d e %d" % [codigo[i * 2], codigo[i * 2 + 1]]

func _tres(codigo: Array, ini: int) -> String:
	return "%d, %d e %d" % [codigo[ini], codigo[ini + 1], codigo[ini + 2]]

func texto_nota(id: String) -> String:
	var velas: String = _ordem_texto(dados.get("ordem_velas", [0, 1, 2, 3, 4]), CORES_VELAS)
	var mortes: String = _ordem_texto(dados.get("ordem_retratos", [0, 1, 2, 3]), VITIMAS)
	var cofre: Array = dados.get("cofre", [0, 0, 0, 0, 0, 0])
	var caixa: Array = dados.get("caixa", [0, 0, 0, 0, 0, 0])
	match id:
		# ---------------- HISTÓRIA (lugar fixo) ----------------
		"n_portao":
			return "ORDEM DE SERVIÇO — Pragas & Cia\n\nCliente: ANÔNIMO. Pagou adiantado, em dinheiro: 40 mil.\nLocal: cemitério. Praga: \"umas coisinhas\".\n\nObs.: nunca me pagaram tanto pra matar barata. Se der certo, compro uma churrasqueira.\n\n(Gil disse que o portão fechou sozinho atrás da gente. Gil exagera.)\n\n— Ivo"
		"n_banco":
			return "Tem uma GRADE DE FERRO na escadaria do subsolo, do lado de fora da capela, no lado leste. Está trancada com cadeado.\n\nA chave só aparece no altar quando as velas são acesas na ordem certa. Mas CUIDADO: errar a ordem três vezes já acorda ele.\n\nLá embaixo se chega por uma ESCADA longa. É onde ele guardava tudo.\n\n— Ivo"
		"n_capela_2":
			return "O padre Eugênio sumiu em 1987, depois do incêndio da igreja velha.\n\nA cadeira atrás do altar é a dele. Ninguém mexe nela. Ela ainda está QUENTE.\n\nSe vocês acenderem as velas, ELE levanta. Eu vi.\n\nE o cofre, a caixa de ferro... qualquer barulhão que vocês fizerem por aqui, ele ouve. Ele ouve TUDO.\n\n— Ivo"
		"n_subsolo_1":
			return "Marcas de unha na parede, e um papel preso com um prego:\n\n\"Desci a escada devagar, contando os degraus. Eram trinta e um.\n\nNa volta, contei de novo. Eram trinta e dois.\""
		"n_subsolo_2":
			return "Papel úmido, tinta borrada:\n\n\"Ele não vem aqui embaixo. Eu acho. Por isso eu fico.\n\nMas eu ouço ele andando em cima, de um lado pro outro, a noite toda.\""
		"n_subsolo_3":
			return "EU ENTENDI TUDO.\n\nO padre matou quem veio ajudar na reforma, em 87. Cinco pessoas. Ele guardou o que era de cada uma.\n\nCinco pertences. Coloquem no pentagrama. DEPOIS leiam o diário dele.\n\nEle não quer matar a gente. Ele quer que alguém LEIA.\n\nA cadeira tá arrastando de novo\n\nele tá na escada\n\nele sabe meu nome"
		# ---------------- HISTÓRIA (lugar sorteado) ----------------
		"n_tumulo_1":
			return "Gil sumiu faz uma hora.\n\nDisse que ia \"só ali na capela ver que barulho era aquele de cadeira arrastando\".\n\nQuem em sã consciência vai ver barulho de cadeira em cemitério?\n\nVou atrás dele. Se eu não voltar, a van tá destravada.\n\n— Ivo"
		"n_tumulo_2":
			return "Da equipe de 2019 (acharam o caderno deles na terra):\n\n\"Ele sabe o nosso nome. Chama a gente pelo nome, com a voz de quem a gente ama.\n\nSe ouvir seu nome vindo do escuro, não responda. CORRA.\""
		"n_tumulo_3":
			return "Anotei o que aprendi:\n\n- Ele ouve passos. Andar já faz barulho; correr, muito mais.\n- Ele vê longe e rápido. Não fique no aberto.\n- Ele APRENDE. Se você se esconde no mesmo lugar duas vezes, ele já vai direto lá.\n- Quando ele te pega, te joga numa jaula. O cadeado só quebra com um PÉ DE CABRA (que faz um barulho do inferno). Tem quatro, um por jaula. Na segunda vez ele nem tranca, mas você não abre a porta sozinho.\n\n— Ivo"
		"n_coveiro_2":
			return "CONTRATO (rasgado ao meio)\n\nContratante: \"um amigo da paróquia\".\nPrazo: \"enquanto houver pragas\".\nPagamento: 40 mil.\n\nA letra é a mesma dos bilhetes de NÃO ENTRE.\n\nQuem escreve um bilhete com sangue e depois contrata dedetizador?"
		"n_ruinas":
			return "Escrito com carvão numa parede queimada:\n\n\"o boneco da Lia ainda tá aqui, achem ele\"\n\n(letra de criança)\n\nIgreja velha. Pegou fogo em 87. Ninguém nunca explicou por quê."
		# ---------------- PISTAS (lugar sorteado a cada partida) ----------------
		"n_h_seq_0", "n_h_seq_1", "n_h_seq_2", "n_h_seq_3":
			var kk: int = id.trim_prefix("n_h_seq_").to_int()
			var seq: Array = dados.get("ordem_seq", [[0, 1, 2, 3], [0, 1, 2, 3], [0, 1, 2, 3], [0, 1, 2, 3]])[kk]
			var nomes: Array[String] = []
			for q in seq:
				nomes.append(SEQ_NOMES[kk][q])
			return "Rasgado de um caderno, letra apressada:\n\n\"Nas pontas do cemitério ele escondeu quatro selos. Este é o de %s.\n\nA ordem certa:\n%s\n\nSe errar, o barulho chama ELE.\"\n\nQuando os quatro estiverem acesos (e a energia do subsolo de baixo religada), a cela do fundo se abre.\n\n— Ivo" % [SEQ_TITULO[kk], "\n".join(nomes)]
		"n_h_fusiveis":
			var fz: Array = dados.get("fusiveis", [true, false, true, false, false])
			var ln: Array[String] = []
			for i in range(5):
				ln.append("%d: %s" % [i + 1, "LIGADO" if fz[i] else "desligado"])
			return "Anotação do eletricista, achada longe do painel:\n\n\"Pra religar tudo, deixem os cinco interruptores assim, contando da ESQUERDA para a DIREITA:\n\n%s\n\nA tranca do cofre lá no fundo é elétrica. Ela só solta com a energia certa.\"\n\nO painel fica no 2º subsolo, na parede norte da primeira sala. A escada sai da sala do pentagrama, pelo lado norte.\n\n— Ivo" % "\n".join(ln)
		"n_subsolo_4":
			return "Rabiscado no chão com giz:\n\n\"Dois andares abaixo do cemitério. Quem cavou isto sabia que ia precisar esconder gente.\n\nEu achei a escada atrás do pentagrama. Desci. Subi de novo. Não desço mais.\""
		"n_subsolo_5":
			return "Um recibo amassado, de 1987:\n\n\"Obra: ampliação do porão da igreja velha. Pagamento: em dinheiro, direto com o padre.\n\nObservação do pedreiro: o projeto não tinha segundo porão. Mas o padre mandou cavar assim mesmo.\""
		"n_h_velas":
			return "Achei isto colado atrás de uma porta, letra de coroinha:\n\n\"Na missa dos mortos o padre acendia as velas do altar sempre nesta ordem:\n\n%s.\n\nErrar a ordem era chamar ELE.\"\n\nNão sei quem é ELE. Já tô com medo de descobrir.\n\n— Ivo" % velas
		"n_h_cofre_0":
			return "Caderno do coveiro, Seu Amâncio:\n\n\"O cofre da minha casa tem SEIS números. Escondi metade aqui em cima e metade lá embaixo, no subsolo, pro padre não achar tudo.\n\nOs TRÊS PRIMEIROS números são %s.\"" % _tres(cofre, 0)
		"n_h_cofre_1":
			return "Caderno do coveiro, Seu Amâncio:\n\n\"Cofre de seis números. Os TRÊS ÚLTIMOS são %s.\n\nOs três primeiros eu deixei num papel lá em cima, preso num poste.\n\nSe errar duas vezes, o cofre trava e faz um estrondo. O padre ouve.\"" % _tres(cofre, 3)
		"n_h_cofre_2":
			return "Caderno do coveiro, Seu Amâncio:\n\n\"Cofre de seis números. Os dois ÚLTIMOS são %s.\n\nPadre pagava bem pra eu cavar de noite. Nunca perguntei pra quem era a cova.\"" % _par(cofre, 2)
		"n_h_retratos":
			return "As gavetas da cripta tinham plaquinhas, uma por vítima. O padre mandou pintar o retrato de cada um; os quadros estão no subsolo.\n\nQuando ele queria lembrar a ORDEM em que morreram, ele não escrevia: tocava o SINO da capela. Os quadros respondem com a mesma nota que o sino deu.\n\nOuça o sino (um escuta, outro toca os quadros) e repita a melodia.\n\nE o pertence de cada um ficou guardado com ele. Ele não era um padre. Era um colecionador.\n\n— Ivo"
		"n_h_alavancas":
			return "As alavancas da sala leste do subsolo. Uma de cada lado.\n\nO mecanismo é velho e solta em dois segundinhos. Precisa de DUAS pessoas, ao mesmo tempo. Ou de alguém muito rápido.\n\nEu estava sozinho. Gil, se você estiver me ouvindo... ainda dá tempo de me ajudar."
		"n_h_caixa_0":
			return "Rabiscado a lápis:\n\n\"A caixa de ferro, na sala ao sul do subsolo, não tem mais números: o padre trocou por TRÊS ESPELHOS de pé. Gire cada um, de pouquinho em pouquinho, até a luz acompanhar o caminho até a caixa.\n\nO primeiro espelho tem que acertar a luz; só depois o segundo se ilumina.\""
		"n_h_caixa_1":
			return "Rabiscado a lápis:\n\n\"Espelhos da caixa de ferro: acerte o PRIMEIRO antes de mexer no segundo. A luz só passa adiante quando o anterior está certo.\n\nNão é só dinheiro que tem lá dentro.\n\nFoi o Gil quem me contou, antes de... enfim.\""
		"n_h_caixa_2":
			return "Rabiscado a lápis:\n\n\"Espelhos: são 8 posições cada um, uma volta inteira. Se girou demais, continue: ele volta ao começo.\n\nFoi o Gil quem me contou, antes de... enfim.\""
		"diario":
			return "DIÁRIO DO PADRE EUGÊNIO — última página\n\nEu botei fogo na igreja velha para esconder o que fiz. Cinco pessoas vieram me ajudar a reformar a casa de Deus. Eu as matei, uma a uma, porque descobriram que eu desviei o dinheiro dos pobres.\n\nGuardei o que era de cada uma, porque não consegui jogar fora. Marta, Aurélio, Clara, Tomás. E a pequena Lia, que só queria brincar.\n\nDesde então eu me sento aqui, na minha cadeira, e espero alguém me dizer que acabou. Chamo gente de fora, pago com o que sobrou, e todos fogem — ou eu os assusto de tanta vergonha.\n\nSe você leu isto, eu não preciso mais esperar.\n\nPerdão."
	return "(o papel está ilegível)"
