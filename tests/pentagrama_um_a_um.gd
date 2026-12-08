extends SceneTree
# Pentagrama: cada ponta é de uma vítima e o pertence é colocado um por vez; o modelo aparece na ponta.
var main: Node
var frames := 0
func ok(c: bool, m: String) -> void: print(("OK   " if c else "FALHA ") + m)
func _initialize() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main); current_scene = main
func _process(_d: float) -> bool:
	frames += 1
	if frames == 5: main._on_host_requested("T", 1)
	if frames == 200: _roda()
	return false
func _roda() -> void:
	var h: Node = root.find_child("Historia", true, false)
	var p = get_first_node_in_group("players")
	var pm: Node = null
	for n in root.find_children("*", "Node3D", true, false):
		if n.get("_pent_marcas") != null:
			pm = n
			break
	ok(h != null and p != null and pm != null and pm._pent_marcas.size() == 5, "5 pontas com modelo no pentagrama")
	p.global_position = Vector3(25.0, -3.5, -33.0)
	ok(not h._id_valido("pent_5") and not h._id_valido("pent_01") and h._id_valido("pent_4"), "ids pent_0..4 válidos, outros recusados")
	h._servidor_processa("pent_0", 1)
	ok(not h.tem("pentagrama_p1"), "sem o pertence não coloca")
	p.server_try_add_item("pertence_3", "Medalhão de Clara")
	h._servidor_processa("pent_0", 1)
	ok(not h.tem("pentagrama_p1") and p.tem_item("pertence_3"), "pertence de outra vítima na ponta errada não coloca")
	h._servidor_processa("pent_2", 1)
	ok(h.tem("pentagrama_p3") and not p.tem_item("pertence_3") and int(h.estado.get("pentagrama_n", 0)) == 1, "Clara colocada na ponta dela (1 de 5)")
	ok(pm._pent_marcas[2].visible and not pm._pent_marcas[0].visible, "só o modelo da Clara aparece")
	h._servidor_processa("pent_2", 1)
	ok(int(h.estado.get("pentagrama_n", 0)) == 1, "colocar de novo não conta duas vezes")
	for n in [1, 2, 4, 5]:
		p.server_try_add_item("pertence_%d" % n, "x")
	for k in [0, 1, 3, 4]:
		h._servidor_processa("pent_%d" % k, 1)
	ok(h.tem("pentagrama_cheio") and not h.tem("pentagrama_completo") and int(h.estado.get("pentagrama_n", 0)) == 5, "5 pertences, um por um: pentagrama cheio (falta a vela)")
	quit()
