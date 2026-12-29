extends SceneTree
# Cliente do teste de grupo (par de tests/mp_grupo_host.gd). Uso: ... --script tests/mp_grupo_client.gd -- Nome [atraso_ms]
const Robo := preload("res://tests/robo.gd")
var cmd: Node
var main: Node
var nome := "C"
var atraso := 0.0
var t0 := 0

func _init() -> void:
	_run.call_deferred()

func eu() -> CharacterBody3D:
	for p in main.get_node("Players").get_children():
		if p is CharacterBody3D and str(p.name) == str(root.multiplayer.get_unique_id()):
			return p
	return null

func estado() -> Dictionary:
	var n: Node = main.get_node("Noite")
	var ids: Array = []
	var luzes := 0
	for c in n.get_children():
		if c is Node3D and c.get("id") != null and not c.is_queued_for_deletion():
			ids.append(str(c.get("id")))
			if c.enabled == false:
				luzes += 1
	ids.sort()
	var tf: Node = get_first_node_in_group("tela_fim")
	var p := eu()
	var capela: Node = main.get_node_or_null("CasaVelorio/Luzes/capela_altar")
	var cv: Node = main.get_node_or_null("CasaVelorio/Chamados")
	var vis := {}
	if cv:
		vis = {"panos": cv._panos.map(func(q): return q.visible), "radio": cv._radio_mostrador.visible,
			"alav": cv._alavancas.map(func(q): return q.rotation.z > 0.0), "sino": cv._sino_t < 5.0}
	return {"vis": vis, "baldes": get_nodes_in_group("balde_na_mao").filter(func(b): return not b.is_queued_for_deletion()).map(func(b): return b.peer),
		"capela_apagada": capela != null and not capela.visible, "hora": n._hud_hora, "ids": ids, "acesas": luzes, "hud": n._hud.text, "ativa": n.ativa,
		"obs": n._obs_no != null, "obs_pos": n._obs_no.global_position if n._obs_no else Vector3.ZERO,
		"portas": get_nodes_in_group("porta_casa").filter(func(d): return d.aberta).map(func(d): return str(d.name)),
		"pos": p.global_position if p else Vector3.ZERO, "morto": p.is_dead if p else false,
		"nomes": main.get_node("Players").get_children().filter(func(q): return q is CharacterBody3D and q.name != "Ghost").map(func(q): return q.player_name),
		"tela": tf._titulo.text if tf and tf._raiz.visible and is_instance_valid(tf._titulo) else "",
		"padre": main.get_node_or_null("Players/Ghost") != null}

func _run() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0: nome = a[0]
	if a.size() > 1: atraso = float(a[1]) / 1000.0
	cmd = load("res://tests/grupo_cmd.gd").new()
	cmd.name = "Cmd"
	root.add_child(cmd)
	cmd.executar = _faz
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	await create_timer(1.0).timeout
	t0 = Time.get_ticks_msec()
	if a.size() > 2:   # porta de um proxy UDP que simula internet ruim
		main._my_player_name = nome
		main._ultimo_ip = "127.0.0.1"
		var par := ENetMultiplayerPeer.new()
		par.create_client("127.0.0.1", int(a[2]))
		root.multiplayer.multiplayer_peer = par
	else:
		main._on_join_requested("127.0.0.1", nome)
	while eu() == null:
		await process_frame
		if Time.get_ticks_msec() - t0 > 60000:
			print(nome, " FALHOU não entrou em 60 s")
			quit(1)
			return
	print("%s entrou em %.1f s" % [nome, (Time.get_ticks_msec() - t0) / 1000.0])
	await create_timer(1.0).timeout
	cmd.diz.rpc_id(1, "pronto", (Time.get_ticks_msec() - t0) / 1000.0 - 1.0)
	root.multiplayer.server_disconnected.connect(func():
		await create_timer(3.0).timeout
		var m: Node = current_scene
		print("%s anfitrião saiu: menu=%s casa=%s" % [nome, m != null and m.get_node("UI/Menu").visible, m != null and m.has_node("CasaVelorio")])
		quit(0))

func _faz(c: String, args: Array) -> void:
	if atraso > 0.0:
		await create_timer(atraso).timeout
	var p := eu()
	match c:
		"estado":
			cmd.diz.rpc_id(1, "estado", estado())
		"pedir":
			main.get_node("Historia").pedir.rpc_id(1, args[0])
		"ir":   # [rota, alvo, correr]
			var r := Robo.new(self, p)
			r.rota = args[0]
			var deu: bool = await r.ir(args[1], 1.2, 60.0, args[2])
			cmd.diz.rpc_id(1, "ir", [deu, r.motivo])
		"teleporte":
			p.global_position = args[0]
		"porta":
			for d in get_nodes_in_group("porta_casa"):
				if str(d.name) == args[0]:
					d.pedir_alternar.rpc_id(1)
		"sair":
			print(nome, " saindo a pedido")
			quit(0)
		"olhar":
			Robo.new(self, p).virar_para(args[0])
