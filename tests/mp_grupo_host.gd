extends SceneTree
# Vigília em grupo (anfitrião). Abra junto N-1 clientes: tests/mp_grupo_client.gd -- Nome
# Uso: ... --script tests/mp_grupo_host.gd -- <total de jogadores> [tardio]   (tardio = o último entra com a noite andando)
var falhas := 0
var cmd: Node
var main: Node
var n: Node
var prontos: Dictionary = {}
var resp: Dictionary = {}

func _init() -> void:
	_run.call_deferred()

func ok(c: bool, t: String) -> void:
	if not c:
		falhas += 1
	print(("OK   " if c else "FALHOU ") + t)

func esperar(s: float) -> void:
	await create_timer(s).timeout

func perguntar(id: int, c: String, args: Array = [], chave: String = "estado", limite: float = 70.0):
	resp.erase([id, chave])
	cmd.faz.rpc_id(id, c, args)
	var t := 0.0
	while not resp.has([id, chave]) and t < limite:
		await esperar(0.05)
		t += 0.05
	return resp.get([id, chave])

func jog(id: int) -> CharacterBody3D:
	return main.get_node_or_null("Players/%d" % id)

func rota(id: int, alvo: Vector3) -> PackedVector3Array:
	return NavigationServer3D.map_get_path(root.world_3d.navigation_map, jog(id).global_position, alvo, true)

func no(id: String) -> Node3D:
	for c in n.get_children():
		if c is Node3D and c.get("id") == id and not c.is_queued_for_deletion():
			return c
	return null

func _run() -> void:
	var a := OS.get_cmdline_user_args()
	var total := int(a[0]) if a.size() > 0 else 2
	Engine.set_meta("modo_noite", true)
	cmd = load("res://tests/grupo_cmd.gd").new()
	cmd.name = "Cmd"
	root.add_child(cmd)
	cmd.resposta.connect(func(q, k, v):
		resp[[q, k]] = v
		if k == "pronto": prontos[q] = v)
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	await esperar(1.0)
	main.debug_seed = 4242
	main._on_host_requested("Mateus", 1, false)
	n = main.get_node("Noite")
	while not n.ativa:
		await process_frame
	n.t_prox = 9999.0
	var t := 0.0
	while prontos.size() < total - 1 and t < 90.0:
		await esperar(0.2)
		t += 0.2
	ok(prontos.size() == total - 1, "%d clientes entraram; tempo de cada um: %s s" % [prontos.size(), prontos.values()])
	var ids: Array = prontos.keys()
	if ids.is_empty():
		quit(1)
		return
	for j in get_nodes_in_group("players"):
		j._em_captura = true
	await esperar(1.0)
	# nascimento e nomes
	var ps: Array = get_nodes_in_group("players")
	var minimo := 99.0
	for i in ps.size():
		for k in range(i + 1, ps.size()):
			minimo = minf(minimo, ps[i].global_position.distance_to(ps[k].global_position))
	ok(ps.size() == total and minimo > 0.8, "%d jogadores nasceram separados (mínimo %.1f m)" % [ps.size(), minimo])
	var nomes: Array = ps.map(func(j): return j.player_name)
	ok("Jogador" not in nomes, "nomes no anfitrião: %s" % [nomes])
	var e: Dictionary = await perguntar(ids[0], "estado")
	ok("Jogador" not in e.nomes and e.nomes.size() == total and e.padre, "nomes no cliente: %s" % [e.nomes])
	# porta aberta por um aparece para todos
	var porta: String = str(get_nodes_in_group("porta_casa")[0].name)
	cmd.faz.rpc_id(ids[0], "porta", [porta])
	await esperar(0.6)
	for id in ids:
		e = await perguntar(id, "estado")
		ok(porta in e.portas, "porta aberta por um aparece no cliente %d" % id)
	# badalada: 1 ou 2 chamados
	n.t_prox = 0.01
	await esperar(0.8)
	n.t_prox = 9999.0
	ok(n.chamados.size() == (2 if total >= 3 else 1), "1h: %d chamado(s) com %d jogadores" % [n.chamados.size(), total])
	for id in ids:
		e = await perguntar(id, "estado")
		ok(e.hora == 1 and e.ids.size() > 0, "cliente %d vê a hora e os objetos: %s | %s" % [id, e.ids, e.hud.replace("\n", " / ")])
	for tipo in n.chamados.keys():
		n._limpar_chamado(tipo)
	# velas: dois pedem a mesma no mesmo instante; longe não vale; morto não vale
	n._novo_chamado("velas")
	await esperar(0.5)
	for id in ids:
		cmd.faz.rpc_id(id, "teleporte", [no("ch_vela_0").global_position + Vector3(0, 0, 1.2)])
	await esperar(0.6)
	for id in ids:
		cmd.faz.rpc_id(id, "pedir", ["ch_vela_0"])
	jog(1).global_position = no("ch_vela_0").global_position + Vector3(0, 0, 1.0)
	main.get_node("Historia").pedir.rpc_id(1, "ch_vela_0")
	await esperar(0.6)
	ok(n.chamados.has("velas") and n.chamados.velas.acesas == 1, "todos na mesma vela: conta 1 (%s)" % [n.chamados.get("velas", {}).get("acesas")])
	e = await perguntar(ids[0], "estado")
	ok(e.acesas == 1, "cliente vê 1 vela acesa")
	ok(e.capela_apagada, "cliente vê a capela apagada durante o chamado")
	jog(ids[0]).is_dead = true
	cmd.faz.rpc_id(ids[0], "pedir", ["ch_vela_1"])
	await esperar(0.5)
	ok(n.chamados.velas.acesas == 1, "morto não acende vela")
	jog(ids[0]).is_dead = false
	if total >= 3:
		# falha com vela acesa e nasce de novo: tem que dar para acender a mesma
		n._falhar("velas")
		n._novo_chamado("velas")
		await esperar(0.5)
		cmd.faz.rpc_id(ids[0], "pedir", ["ch_vela_0"])
		await esperar(2.0)
		ok(n.chamados.velas.acesas == 1, "depois de falhar, a vela 0 acende de novo")
	n._limpar_chamado("velas")
	# água: cliente anda com a água pela rede e entrega; outro corre e derrama
	n._novo_chamado("agua")
	await esperar(0.5)
	var poco: Vector3 = no("ch_poco").global_position
	var altar: Vector3 = no("ch_agua_altar").global_position
	cmd.faz.rpc_id(ids[0], "teleporte", [poco + Vector3(0, 0.1, 1.0)])
	await esperar(0.6)
	cmd.faz.rpc_id(ids[0], "pedir", ["ch_poco"])
	await esperar(0.5)
	ok(n._agua.get(ids[0], -1.0) >= 0.0, "cliente pegou a água")
	for id in ids:
		e = await perguntar(id, "estado")
		ok(e.baldes == [ids[0]], "cliente %d vê o balde na mão de quem pegou: %s" % [id, e.baldes])
	var r = await perguntar(ids[0], "ir", [rota(ids[0], altar), altar, false], "ir")
	ok(r != null and r[0] and n._agua.get(ids[0], -1.0) >= 0.0, "cliente ANDOU até o altar sem derramar %s" % [r])
	cmd.faz.rpc_id(ids[0], "teleporte", [poco + Vector3(0, 0.1, 1.0)])
	await esperar(0.6)
	cmd.faz.rpc_id(ids[0], "pedir", ["ch_poco"])
	await esperar(0.5)
	r = await perguntar(ids[0], "ir", [rota(ids[0], altar), altar, true], "ir")
	ok(n._agua.get(ids[0], 0.0) < 0.0, "cliente CORREU: derramou %s" % [r])
	e = await perguntar(ids[0], "estado")
	ok(e.baldes == [], "derramou: o balde some no cliente")
	# visual dos chamados novos no cliente (espelho coberto, alavanca em cima, rádio ligado, sineta balançando)
	n._fus_ordem = [0, 1, 2]
	for tipo in ["espelhos", "radio", "fusiveis"]:
		n._novo_chamado(tipo)
	n._fus_ordem = [0, 1, 2]
	await esperar(0.5)
	e = await perguntar(ids[0], "estado")
	ok(e.vis.panos == [false, false] and e.vis.radio and e.vis.alav == [false, false, false], "cliente vê os chamados abertos: %s" % [e.vis])
	for id in ["ch_esp_1", "ch_fus_0"]:
		cmd.faz.rpc_id(ids[0], "teleporte", [no(id).global_position + (Vector3(0, 0.1, 1.2) if id == "ch_esp_1" else Vector3(1.2, 0.1, 0))])
		await esperar(0.6)
		cmd.faz.rpc_id(ids[0], "pedir", [id])
		await esperar(0.6)
	n._limpar_chamado("radio")
	n._rpc_sineta.rpc()
	await esperar(0.5)
	for id in ids:
		e = await perguntar(id, "estado")
		ok(e.vis.panos == [false, true] and not e.vis.radio and e.vis.alav == [true, false, false] and e.vis.sino, "cliente %d vê o que foi feito: %s" % [id, e.vis])
	n._limpar_chamado("espelhos")
	n._limpar_chamado("fusiveis")
	# Observador no cliente + quem sai com água e com o Observador mirando nele
	n._spawn_observador(ids[-1], true)
	await esperar(0.5)
	for id in ids:
		e = await perguntar(id, "estado")
		ok(e.obs and e.obs_pos.distance_to(n._obs_pos) < 0.1, "Observador no mesmo lugar no cliente %d" % id)
	if total >= 3:
		n._agua[ids[-1]] = 0.0
		cmd.faz.rpc_id(ids[-1], "sair", [])
		await esperar(2.0)
		ok(jog(ids[-1]) == null and not n.obs.ativo() and n._obs_no == null, "saiu no meio: jogador e Observador somem")
		ok(n.chamados.has("agua"), "o chamado continua para os outros")
		ids.pop_back()
	elif n.obs.ativo():
		n.obs.estado = 0
		n._rpc_obs_sumiu.rpc(false)
	# alguém entra com a noite andando (o script de fora abre o cliente quando vê esta linha)
	if a.size() > 1 and a[1] == "tardio":
		n._limpar_chamado("agua")
		n._novo_chamado("velas")
		jog(1).global_position = no("ch_vela_1").global_position + Vector3(0, 0, 1.0)
		await esperar(0.2)
		main.get_node("Historia").pedir.rpc_id(1, "ch_vela_1")
		n.chamados.velas.restante = 9999.0
		var antes := prontos.size()
		print("PODE ENTRAR")
		t = 0.0
		while prontos.size() == antes and t < 60.0:
			await esperar(0.2)
			t += 0.2
		ok(prontos.size() == antes + 1, "entrou no meio da noite em %.1f s" % (prontos.values()[-1] if prontos.size() > antes else -1.0))
		var novo: int = prontos.keys()[-1]
		jog(novo)._em_captura = true
		e = await perguntar(novo, "estado")
		ok(e.hora == n.hora and "ch_vela_0" in e.ids and e.acesas == 1 and e.capela_apagada and porta in e.portas, "vê hora %d, velas %s (%d acesa) e porta aberta" % [e.hora, e.ids, e.acesas])
		ok("Jogador" not in e.nomes, "nomes: %s" % [e.nomes])
		ids.append(novo)
	# morte de um: vira espectador e a noite segue; morte de todos: tela para todos
	jog(ids[0])._server_set_player_dead()
	await esperar(1.0)
	e = await perguntar(ids[0], "estado")
	ok(e.morto and e.tela == "VOCÊ MORREU" and n.ativa, "um morreu: tela só dele, a noite segue")
	for id in ids.slice(1) + [1]:
		jog(id)._server_set_player_dead()
	await esperar(2.0)
	ok(not n.ativa, "todos mortos: a noite para")
	for id in ids:
		e = await perguntar(id, "estado")
		ok(e.tela == "VOCÊ MORREU" and not e.ativa, "tela de morte no cliente %d" % id)
	# jogar de novo: todos voltam para a Vigília sozinhos
	main.recomecar_partida()
	t = 0.0
	while t < 40.0:
		await esperar(0.5)
		t += 0.5
		if t > 3.0 and get_nodes_in_group("players").size() == ids.size() + 1:
			break
	await esperar(2.0)
	var m2: Node = current_scene
	ok(m2 != null and m2.has_node("CasaVelorio") and m2.get_node("Noite").ativa and get_nodes_in_group("players").size() == ids.size() + 1,
		"jogar de novo: %d de volta na casa em %.0f s, nomes %s" % [get_nodes_in_group("players").size(), t, get_nodes_in_group("players").map(func(j): return j.player_name)])
	print("GRUPO %d: %s" % [total, "OK" if falhas == 0 else "%d FALHAS" % falhas])
	quit(0 if falhas == 0 else 1)
