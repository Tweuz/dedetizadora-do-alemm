extends SceneTree
# FPS numa partida de verdade (rode COM tela): o robô passeia pela casa com 3 jogadores, padre solto, lanterna,
# luz piscando e Observador. Uso: --resolution 1280x720 --script tests/mp_fps_host.gd -- <jogadores> <qualidade 0-2>
const Robo := preload("res://tests/robo.gd")
const Config := preload("res://scripts/configuracoes.gd")
var tempos: PackedFloat32Array = []
var medir := false
func _init() -> void:
	_run.call_deferred()
func _process(dt: float) -> bool:
	if medir:
		tempos.append(dt)
	return false
func _run() -> void:
	var a := OS.get_cmdline_user_args()
	Config.carregar()
	Config.aplicar_preset(int(a[1]))
	Config.tela_cheia = false
	Config.vsync = false
	Config.aplicar(self)
	Engine.set_meta("modo_noite", true)
	var cmd: Node = load("res://tests/grupo_cmd.gd").new()
	cmd.name = "Cmd"
	root.add_child(cmd)
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	await create_timer(1.0).timeout
	main.debug_seed = 4242
	var t0 := Time.get_ticks_msec()
	main._on_host_requested("Mateus", 1, false)
	var n: Node = main.get_node("Noite")
	while get_nodes_in_group("players").size() < int(a[0]):
		await create_timer(0.3).timeout
	print("todos dentro em %.1f s" % ((Time.get_ticks_msec() - t0) / 1000.0))
	await create_timer(2.0).timeout
	for p in get_nodes_in_group("players"):
		p._em_captura = true
	var eu: CharacterBody3D = main.get_node("Players/1")
	eu.get_node("Head/Flashlight").visible = true
	n.t_prox = 0.1
	await create_timer(4.0).timeout
	var robo := Robo.new(self, eu)
	var linha := ""
	for alvo in [Vector3(-5, 0, 3.0), Vector3(-5, 0, -1.5), Vector3(5, 0, 1.0), Vector3(5, 0, -4.4), Vector3(0, 0, -8.0), Vector3(0.5, 3.4, 2.0),
			Vector3(4.5, 3.4, 3.5), Vector3(0, -3, 3.0), Vector3(-4.0, -3, -4.4)]:
		for id in root.multiplayer.get_peers():   # os amigos vão junto
			var p: Node3D = main.get_node("Players/%d" % id)
			cmd.faz.rpc_id(id, "ir", [NavigationServer3D.map_get_path(root.world_3d.navigation_map, p.global_position, alvo, true), alvo, false])
		var ini := tempos.size()
		n._spawn_observador(1, true)
		medir = true
		var deu: bool = await robo.ir(alvo, 1.2, 30.0)
		for k in 60:
			eu.rotation.y += TAU / 60.0
			await physics_frame
			await physics_frame
		medir = false
		var s := 0.0
		for i in range(ini, tempos.size()):
			s += tempos[i]
		if not deu:
			print("não chegou a %v: %s | todos em %s" % [alvo, robo.motivo, get_nodes_in_group("players").map(func(j): return j.global_position)])
		linha += " %.0f%s" % [(tempos.size() - ini) / s, "" if deu else "(x)"]
	var soma := 0.0
	for t in tempos:
		soma += t
	var ord := Array(tempos)
	ord.sort()
	print("FPS q=%d média=%.0f pior1%%=%.0f travadas>50ms=%d de %d | por trecho:%s" % [int(a[1]), tempos.size() / soma,
		1.0 / ord[int(ord.size() * 0.99)], ord.filter(func(t): return t > 0.05).size(), ord.size(), linha])
	quit()
