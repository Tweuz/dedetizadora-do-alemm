extends SceneTree
# Servidor ignora pedidos de objetos longe do jogador
var main: Node
var frames := 0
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
		var p: Node3D = get_first_node_in_group("players"); var h: Node = main.get_node("Historia")
		var alav: Node3D = null
		for n in get_nodes_in_group("interactables"):
			if n.get("id") == "alavanca_a": alav = n
		ok(alav != null, "alavanca existe")
		p.global_position = alav.global_position + Vector3(40, 0, 0)
		h._servidor_processa("alavanca_a", 1)
		ok(int(h._alavanca_ms["alavanca_a"]) < 0, "longe: alavanca ignorada")
		p.global_position = alav.global_position + Vector3(1.5, 0, 0)
		h._servidor_processa("alavanca_a", 1)
		ok(int(h._alavanca_ms["alavanca_a"]) > 0, "perto: alavanca aceita")
		# diario longe nao finaliza
		h.estado["pentagrama_completo"] = true
		p.global_position = Vector3(0, 0, 30)
		h._servidor_processa("diario_lido", 1)
		ok(not h.tem("final"), "diario longe nao finaliza")
		quit()
	return false
