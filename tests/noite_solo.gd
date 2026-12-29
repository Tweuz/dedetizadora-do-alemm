extends SceneTree
# Noite inteira sozinho, com um robô que anda e aperta E de verdade (rode com --fixed-fps 60 para ir mais rápido
# que o relógio). Uso: godot --headless --fixed-fps 60 --path . --script tests/noite_solo.gd [-- semente]
const Robo := preload("res://tests/robo.gd")
var falhas := 0
var main: Node
var n: Node
var g: Node3D
var p: CharacterBody3D
var parado_t := 0.0
var parado_pos := Vector3.ZERO
var travas: Array = []
var desconfiado := 0.0
var feitos: Dictionary = {}
var amanheceu := false

func _init() -> void:
	_run.call_deferred()

func ok(c: bool, t: String) -> void:
	if not c:
		falhas += 1
	print(("OK   " if c else "FALHOU ") + t)

# padre parado mais de 10 s fora das paradas normais
func _physics_process(dt: float) -> bool:
	if g and is_instance_valid(g) and g.current_phase == 2 and not g._script_lock and not amanheceu and not g._is_waiting_at_point and g.current_state != 3:
		if g.global_position.distance_to(parado_pos) > 0.3:
			parado_pos = g.global_position
			parado_t = 0.0
		else:
			parado_t += dt
			if parado_t > 10.0:
				var bate := ""
				for i in g.get_slide_collision_count():
					var c: KinematicCollision3D = g.get_slide_collision(i)
					bate += " [%s n=%v em %v]" % [c.get_collider().name, c.get_normal(), c.get_position()]
				# ele alcançou o robô, que neste teste não pode ser pego: ficar parado ao lado dele é o esperado
				if p._em_captura and g.global_position.distance_to(p.global_position) < 1.6:
					parado_t = 0.0
					return false
				travas.append("%v estado=%d alvo=%v prox=%v bate=%s" % [g.global_position, g.current_state, g.nav_agent.target_position,
					g.nav_agent.get_next_path_position(), bate])
				parado_t = 0.0
	if g and is_instance_valid(g) and g.current_state == 3 and not amanheceu:
		desconfiado += dt
	return false

func _no(id: String) -> Node3D:
	for c in n.get_children():
		if c is Node3D and c.get("id") == id and not c.is_queued_for_deletion():
			return c
	return null

func _run() -> void:
	Engine.set_meta("modo_noite", true)
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	await create_timer(1.0).timeout
	n = main.get_node("Noite")
	n.amanheceu.connect(func(): amanheceu = true)
	n.chamado_concluido.connect(func(t): feitos[t] = int(feitos.get(t, 0)) + 1)
	var args := OS.get_cmdline_user_args()
	main.debug_seed = int(args[0]) if args.size() > 0 else 4242
	main._on_host_requested("Robo", 1, true)
	while p == null:
		await process_frame
		p = root.get_tree().get_first_node_in_group("players")
	g = get_first_node_in_group("ghost")
	p._em_captura = true          # o padre não pega o robô: aqui o assunto são os chamados
	ok(absf(p.global_position.x) < 2.0 and p.global_position.z > 0.0, "nasceu no hall")
	var robo := Robo.new(self, p)
	await create_timer(5.0).timeout
	# pilhas: dá para chegar e pegar cada uma?
	var itens: Array = get_nodes_in_group("items").filter(func(i): return i.item_id == "pilha")
	ok(itens.size() >= 7, "pilhas na casa: %d" % itens.size())
	for it in itens:
		var alt: float = fposmod(it.global_position.y + 3.0, 3.2)
		p.bateria = 10.0
		var pos: Vector3 = it.global_position
		var chao := Vector3(pos.x, 3.4 if pos.y > 3.3 else (-3.0 if pos.y < -0.5 else 0.0), pos.z)
		var c: bool = await robo.ir(chao, 1.3, 60.0)
		var u: bool = await robo.usar(it, 0.0) if c or robo.p.global_position.distance_to(pos) < 2.6 else false
		await create_timer(0.3).timeout
		ok(not is_instance_valid(it) or it.is_queued_for_deletion(), "pilha em %v (chegou=%s usou=%s %s)" % [pos, c, u, robo.motivo])
	while not amanheceu and n.t_noite < 1500.0:
		await physics_frame
		for tipo in n.chamados.keys():
			var ini: float = n.t_noite
			var deu := await _cumprir(tipo, robo)
			ok(deu and not n.chamados.has(tipo), "%dh %s em %.0f s %s" % [n.hora, tipo, n.t_noite - ini, robo.motivo])
			if not deu:
				while n.chamados.has(tipo) and not amanheceu:
					await physics_frame
	ok(amanheceu, "amanheceu (t=%.0f s)" % n.t_noite)
	ok(feitos.size() >= 3, "pelo menos 3 tipos cumpridos: %s" % [feitos])
	print("padre parado escutando barulho: %.0f s da noite" % desconfiado)
	ok(travas.is_empty(), "padre nunca parou > 10 s: %s" % [travas])
	await create_timer(10.0).timeout
	var tf: Node = get_first_node_in_group("tela_fim")
	var bots: Array = tf.find_children("*", "Button", true, false).filter(func(b): return b.is_visible_in_tree() and not b.is_queued_for_deletion())
	ok(bots.size() == 5, "tela AMANHECEU com os botões %s" % [bots.map(func(b): return b.text)])
	if bots.size() > 0:
		bots[0].pressed.emit()
		await create_timer(12.0).timeout
		var m2: Node = current_scene
		var n2: Node = m2.get_node_or_null("Noite") if m2 else null
		ok(n2 != null and n2.ativa and n2.monta_casa and m2.has_node("CasaVelorio"), "jogar de novo recomeça a Vigília")
	print("NOITE SOLO: %s" % ("OK" if falhas == 0 else "%d FALHAS" % falhas))
	quit(0 if falhas == 0 else 1)

func _cumprir(tipo: String, robo) -> bool:
	match tipo:
		"velas":
			for i in 3:
				var v := _no("ch_vela_%d" % i)
				if v == null or not await robo.ir(v.global_position, 1.5) or not await robo.usar(v, 0.2):
					return false
		"sino", "radio":
			var o := _no("ch_" + tipo)
			if o == null or not await robo.ir(o.global_position, 1.5) or not await robo.usar(o):
				return false
		"espelhos":
			for i in 2:
				var e := _no("ch_esp_%d" % i)
				if e == null or not await robo.ir(e.global_position, 1.2) or not await robo.usar(e, 0.2):
					return false
		"fusiveis":
			for k in 3:
				var f := _no("ch_fus_%d" % int(n._fus_ordem[k]))
				if f == null or not await robo.ir(f.global_position + Vector3(1.4, 0, 0), 0.4) or not await robo.usar(f, 0.2):
					return false
		"rezar":
			var a := _no("ch_rezar")
			if not await robo.ir(a.global_position, 1.5) or not await robo.usar(a):
				return false
			await create_timer(9.0).timeout
		"agua":
			var w := _no("ch_poco")
			if not await robo.ir(w.global_position, 1.5) or not await robo.usar(w):
				return false
			var a := _no("ch_agua_altar")
			if not await robo.ir(a.global_position, 1.5, 70.0) or not await robo.usar(a):
				return false
	await create_timer(0.3).timeout
	return true
