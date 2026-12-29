extends SceneTree
# Teste longo: noites emendadas por 30 min simulados, contando objetos, nós e memória a cada 5 min.
# Uso: godot --headless --fixed-fps 60 --path . --script tests/noite_soak.gd
const Robo := preload("res://tests/robo.gd")
func _init() -> void:
	_run.call_deferred()
func _run() -> void:
	Engine.set_meta("modo_noite", true)
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	await create_timer(1.0).timeout
	main.debug_seed = 99
	main._on_host_requested("Robo", 1, true)
	var p: CharacterBody3D = null
	while p == null:
		await process_frame
		p = get_first_node_in_group("players")
	var n: Node = main.get_node("Noite")
	var g: Node3D = get_first_node_in_group("ghost")
	p._em_captura = true
	var robo := Robo.new(self, p)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var t := 0.0
	var prox := 0.0
	var medidas: Array = []
	var fora := 0
	var pontos := get_nodes_in_group("rota_cacador")
	while t < 1800.0:
		if t >= prox:
			prox += 300.0
			for it in get_nodes_in_group("items"):   # pilha não recolhida não é vazamento
				it.free()
			await process_frame
			var m := [int(t / 60.0), int(Performance.get_monitor(Performance.OBJECT_COUNT)), int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
				int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)), int(OS.get_static_memory_usage() / 1048576.0)]
			medidas.append(m)
			print("min %d: objetos=%d nós=%d órfãos=%d memória=%d MB" % m)
		if n.hora >= 5:
			n.hora = 1          # não deixa amanhecer: a noite segue
		var ini := Engine.get_physics_frames()
		await robo.ir((pontos[rng.randi() % pontos.size()] as Node3D).global_position, 1.0, 40.0)
		if rng.randf() < 0.3:
			await create_timer(rng.randf_range(1.0, 6.0)).timeout
		t += (Engine.get_physics_frames() - ini) / 60.0
		if g.global_position.y < -4.0 or p.global_position.y < -4.0 or g.global_position.y > 8.0:
			fora += 1
	var cresceu: int = medidas[-1][2] - medidas[1][2]
	print("NOITE SOAK: %s (nós cresceram %d depois dos 5 min; fora da casa %d vezes)" % ["OK" if cresceu < 60 and fora == 0 else "FALHOU", cresceu, fora])
	quit(0 if cresceu < 60 and fora == 0 else 1)
