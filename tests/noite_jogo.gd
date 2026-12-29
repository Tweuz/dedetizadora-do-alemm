extends SceneTree
# Noite de ponta a ponta com jogadores falsos: relógio, chamados (velas, rezar, água) e Observador.
const Noite = preload("res://scripts/noite.gd")
const Obs = preload("res://scripts/observador_logica.gd")
var falhas := 0
var noite: Node
var jog: CharacterBody3D
var cumpridos: Array = []
var falhou: Array = []
var piscou := [0]
func ok(c: bool, m: String) -> void:
	if not c:
		falhas += 1
		print("FALHA: ", m)

func novo_jogador(nome: String, pos: Vector3) -> CharacterBody3D:
	var p := CharacterBody3D.new()
	p.name = nome
	p.add_to_group("players")
	var cab := Node3D.new()
	cab.name = "Head"
	cab.position = Vector3(0, 1.6, 0)
	p.add_child(cab)
	var cam := Camera3D.new()
	cam.name = "Camera3D"
	cab.add_child(cam)
	root.add_child(p)
	p.global_position = pos
	return p

func nova_noite(sem: int = 11, dif: int = 1) -> void:
	if noite:
		noite.queue_free()
	noite = Noite.new()
	noite.name = "Noite"
	root.add_child(noite)
	noite.chamado_concluido.connect(func(t): cumpridos.append(t))
	noite.chamado_falhou.connect(func(t): falhou.append(t))
	noite.luzes_piscaram.connect(func(): piscou[0] += 1)
	cumpridos.clear()
	falhou.clear()
	piscou[0] = 0
	noite.iniciar(sem, dif, true)

func andar(s: float, passo: float = 0.1) -> void:
	var t := 0.0
	while t < s:
		noite._avancar(passo)
		t += passo

func no_do(id: String) -> Node3D:
	for n in noite.get_children():
		if n is Node3D and n.get("id") == id:
			return n
	return null

func olhar_para(p: Node3D, alvo: Vector3) -> void:
	var d: Vector3 = alvo - p.global_position
	p.rotation.y = atan2(-d.x, -d.z)

func _initialize() -> void:
	process_frame.connect(_rodar, CONNECT_ONE_SHOT)

func _rodar() -> void:
	jog = novo_jogador("1", Vector3.ZERO)

	# --- Relógio sem jogadores: 6 badaladas, 5 chamados, amanhece
	var horas: Array = []
	var novos: Array = []
	var amanheceu := [false]
	nova_noite()
	jog.remove_from_group("players")
	noite.hora_mudou.connect(func(h): horas.append(h))
	noite.chamado_novo.connect(func(t): novos.append(t))
	noite.amanheceu.connect(func(): amanheceu[0] = true)
	andar(60.0 + 5 * 180.0 + 5.0, 0.5)
	ok(horas == [1, 2, 3, 4, 5, 6], "6 badaladas (%s)" % str(horas))
	ok(novos.size() == 5, "5 chamados nas horas 1 a 5 (%d)" % novos.size())
	ok(amanheceu[0] and not noite.ativa, "amanhece às 6h")
	ok(noite.pressao == 5 and noite.chamados.is_empty(), "ninguém fez nada: pressão 5, casa sem chamados (%d)" % noite.pressao)
	jog.add_to_group("players")

	# --- Velas: acender as 3 cumpre o chamado
	nova_noite()
	noite._novo_chamado("velas")
	ok(noite.chamados.has("velas") and no_do("ch_vela_0") != null, "velas: nasceram 3 velas no mundo")
	jog.global_position = no_do("ch_vela_0").global_position + Vector3(0, 0, 2)
	noite.processar("ch_vela_0", 1)
	ok(noite.chamados["velas"]["acesas"] == 1, "acendeu 1 vela")
	noite.processar("ch_vela_0", 1)
	ok(noite.chamados["velas"]["acesas"] == 1, "a mesma vela não conta duas vezes")
	jog.global_position = Vector3(300, 0, 300)
	noite.processar("ch_vela_1", 1)
	ok(noite.chamados["velas"]["acesas"] == 1, "longe da vela: servidor recusa")
	jog.global_position = no_do("ch_vela_1").global_position
	noite.processar("ch_vela_1", 1)
	noite.processar("ch_vela_9", 1)
	noite.processar("ch_vela_x", 1)
	ok(noite.chamados["velas"]["acesas"] == 2, "ids inválidos não valem")
	noite.processar("ch_vela_2", 1)
	ok(cumpridos == ["velas"] and not noite.chamados.has("velas"), "3 velas cumprem o chamado")
	ok(no_do("ch_vela_0") == null or no_do("ch_vela_0").is_queued_for_deletion(), "velas somem do mundo")

	# --- Rezar: fica parado 8 s; olhar pra trás chama o Observador
	nova_noite()
	jog.rotation.y = 0.0
	noite._novo_chamado("rezar")
	jog.global_position = no_do("ch_rezar").global_position + Vector3(0, 0, 1.5)
	noite.processar("ch_rezar", 1)
	ok(noite._rezar.has(1), "começou a rezar")
	andar(8.5)
	ok(cumpridos == ["rezar"], "ficou 8 s parado: cumpriu")
	nova_noite()
	noite._novo_chamado("rezar")
	jog.rotation.y = 0.0
	jog.global_position = no_do("ch_rezar").global_position + Vector3(0, 0, 1.5)
	noite.processar("ch_rezar", 1)
	andar(3.0)
	jog.rotation.y = PI    # virou pra trás
	andar(0.5)
	ok(not noite._rezar.has(1) and noite.chamados.has("rezar"), "olhou pra trás: a reza falha")
	ok(noite.obs.ativo(), "olhou pra trás: o Observador aparece")
	# Ele aparece ATRÁS de onde ele olhava antes (do outro lado agora está na frente dele)
	var pos_obs: Vector3 = noite._obs_pos
	var a_frente: Vector3 = Vector3(0, 0, 1)   # virado pra +Z (rotation.y = PI)
	var ate_ele: Vector3 = pos_obs - jog.global_position
	ok(a_frente.dot(ate_ele) < -3.0 and ate_ele.length() < 8.0, "Observador surgiu atrás de quem olhou (%v)" % ate_ele)

	# --- Observador: olhar direto -> some devagar -> só então as luzes piscam
	nova_noite()
	jog.rotation.y = 0.0
	jog.global_position = Vector3.ZERO
	noite._spawn_observador(1, true)
	ok(noite.obs.ativo(), "Observador ativo")
	andar(2.0)
	ok(noite.obs.estado == Obs.Estado.ENCARANDO and piscou[0] == 0, "de costas, ele só fica encarando")
	olhar_para(jog, noite._obs_pos)
	andar(1.0)
	ok(noite.obs.estado == Obs.Estado.ENCARANDO, "1 s olhando ainda não basta")
	andar(0.8)
	ok(noite.obs.estado == Obs.Estado.DESVANECENDO and piscou[0] == 0, "olhou direto: começa a sumir e as luzes NÃO piscam ainda")
	andar(2.0)
	ok(piscou[0] == 0, "no meio do sumiço ainda sem piscar")
	andar(2.0)
	ok(not noite.obs.ativo() and piscou[0] == 1, "sumiu por completo: as luzes piscam (uma vez)")

	# --- Observador ignorado
	nova_noite()
	jog.rotation.y = 0.0
	noite._spawn_observador(1, true)
	var t0: float = noite.diretor.tensao_de(1)
	andar(26.0)
	ok(not noite.obs.ativo() and piscou[0] == 0, "ninguém olhou: some sem piscar")
	ok(noite.diretor.tensao_de(1) >= t0 + 14.0, "ignorar o Observador sobe a tensão")

	# --- Água: correr derrama; andar entrega
	nova_noite()
	noite._novo_chamado("agua")
	var poco: Node3D = no_do("ch_poco")
	var altar: Node3D = no_do("ch_agua_altar")
	ok(poco != null and altar != null and poco.global_position.distance_to(altar.global_position) > 10.0, "poço e altar longe um do outro")
	jog.global_position = poco.global_position
	noite.processar("ch_agua_altar", 1)
	ok(cumpridos.is_empty(), "sem água não entrega")
	noite.processar("ch_poco", 1)
	ok(float(noite._agua[1]) >= 0.0, "pegou a água")
	var dest: Vector3 = altar.global_position
	var passos := 0
	while jog.global_position.distance_to(dest) > 4.0 and passos < 400 and float(noite._agua[1]) >= 0.0:
		jog.global_position = jog.global_position.move_toward(dest, 6.0 * 0.1)   # correndo (6 m/s)
		noite._avancar(0.1)
		passos += 1
	ok(float(noite._agua[1]) < 0.0 and cumpridos.is_empty(), "correndo com a água: derrama")
	noite.processar("ch_agua_altar", 1)
	ok(cumpridos.is_empty(), "derramou: não entrega")
	jog.global_position = poco.global_position
	noite.processar("ch_poco", 1)
	passos = 0
	while jog.global_position.distance_to(dest) > 3.0 and passos < 800:
		jog.global_position = jog.global_position.move_toward(dest, 3.5 * 0.1)   # andando
		noite._avancar(0.1)
		passos += 1
	noite.processar("ch_agua_altar", 1)
	ok(cumpridos == ["agua"], "andando até o altar: entrega a água")

	# --- Chamado que estoura o tempo
	nova_noite()
	noite._novo_chamado("velas")
	andar(151.0, 0.5)
	ok(falhou == ["velas"] and noite.pressao == 1, "estourou o tempo: falha e pressão sobe")

	# --- Regra nao_correr atrai o padre (barulho)
	nova_noite()
	noite.regra = "nao_correr"
	var barulhos := [0]
	var fantasma := Node3D.new()
	fantasma.add_to_group("ghost")
	fantasma.set_script(load("res://tests/_fantasma_falso.gd"))
	root.add_child(fantasma)
	jog.global_position = Vector3.ZERO
	for i in 60:
		jog.global_position += Vector3(0.6, 0, 0)   # 6 m/s
		noite._avancar(0.1)
	ok(fantasma.barulhos >= 1, "correr na casa faz barulho que o padre ouve (%d)" % fantasma.barulhos)
	fantasma.free()
	print("NOITE JOGO: ", "OK" if falhas == 0 else "%d falhas" % falhas)
	quit(falhas)
