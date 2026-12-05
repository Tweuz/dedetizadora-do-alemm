extends SceneTree
var main: Node
var frames := 0
var p: Node
var h: Node
func ok(c: bool, m: String) -> void:
	print(("OK   " if c else "FALHA ") + m)
func _initialize() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main); current_scene = main
func _process(_d: float) -> bool:
	frames += 1
	if frames == 5: main._on_host_requested("T", 1)
	if frames == 100: main._on_gate_slammed()
	if frames == 300:
		p = get_first_node_in_group("players"); h = main.get_node("Historia")
		# 1) pegar item duas vezes no mesmo frame
		var pk: Node = null
		for n in get_nodes_in_group("items"):
			pk = n; break
		if pk == null:
			for n in main.find_children("*", "Node3D", true, false):
				if n.has_method("interact_pickup"): pk = n; break
		print("pickup=", pk)
		if pk:
			p.global_position = pk.global_position
			var antes: int = p.inventory.size()
			pk._server_process_pickup(p); pk._server_process_pickup(p)
			ok(p.inventory.size() == antes + 1, "item pego uma vez só (inventário %d -> %d)" % [antes, p.inventory.size()])
		# 1b) longe não pega
		var pk2: Node = null
		for n in main.find_children("*", "Node3D", true, false):
			if n.has_method("interact_pickup") and n != pk: pk2 = n; break
		if pk2:
			p.global_position = pk2.global_position + Vector3(30, 0, 0)
			var a2: int = p.inventory.size()
			pk2._server_process_pickup(p)
			ok(p.inventory.size() == a2, "item longe não é pego")
		# 2) morrer lendo bilhete: destrava e fecha
		p.global_position = Vector3(0, 0.3, 5)
		h.ler_nota("n_banco", Vector3(0, 0, 5))
		ok(p.cutscene_lock, "lendo: travado")
		p.server_try_add_item("chave_teste", "Chave", Color.WHITE)
		p._server_set_player_dead()
	if frames == 330:
		ok(not p.cutscene_lock, "morreu lendo: destravou")
		ok(h._meu_jogador() == p, "_meu_jogador acha o espectador")
		h._leitura_t -= 1.0
		var ev := InputEventAction.new(); ev.action = "interact"; ev.pressed = true
		h._unhandled_input(ev)
		ok(h._nota_aberta == "", "espectador fecha o bilhete")
		ok(p.inventory.size() == 0, "inventário solto na morte")
		var soltos := 0
		for n in main.find_children("*", "Node3D", true, false):
			if n.has_method("interact_pickup") and n.global_position.distance_to(p.global_position) < 2.0: soltos += 1
		ok(soltos >= 1, "itens apareceram no chão perto (%d)" % soltos)
		quit()
	return false
