extends SceneTree
# As 4 jaulas: posições navegáveis, cadeado, pé de cabra, 1ª captura (tranca), 2ª (só encosta), preso não abre.
var main: Node
var frames := 0
var g: Node
var p: Node
var h: Node
var jm: Node
var falhas := 0
func ok(c: bool, m: String) -> void:
	print(("OK   " if c else "FALHA ") + m)
	if not c: falhas += 1
func _initialize() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main); current_scene = main
func _process(_d: float) -> bool:
	frames += 1
	if frames == 5: main._on_host_requested("Mateus", 1)
	if frames == 200: _roda()
	return false
func _roda() -> void:
	g = get_first_node_in_group("ghost"); p = get_first_node_in_group("players")
	h = root.find_child("Historia", true, false); jm = root.find_child("JaulasMundo", true, false)
	ok(jm != null and jm.quantidade() == 4, "4 jaulas criadas")
	var map: RID = g.get_world_3d().navigation_map
	for i in range(4):
		var f: Vector3 = jm.ponto_frente(i)
		var pn: Vector3 = NavigationServer3D.map_get_closest_point(map, f + Vector3(0, 0.5, 0))
		ok(Vector2(pn.x - f.x, pn.z - f.z).length() < 0.6, "jaula %d: frente navegável (%s)" % [i, f])
	g.current_phase = g.Phase.ACTIVE
	g._script_lock = true
	# --- sem item: cadeado segura
	p.global_position = jm.ponto_frente(0) + Vector3(0, 0.3, 0)
	h._pedido_jaula(0, 1, p)
	ok(not h.jaula_aberta(0), "sem item não abre")
	# --- com pé de cabra: quebra o cadeado e o pé de cabra some
	p.server_try_add_item("pe_de_cabra", "Pé de Cabra")
	h._pedido_jaula(0, 1, p)
	await create_timer(6.0).timeout
	ok(h.jaula_aberta(0) and not h.jaula_com_cadeado(0), "pé de cabra quebrou o cadeado e abriu")
	ok(not p.tem_item("pe_de_cabra"), "pé de cabra consumido")
	# --- 1ª captura: padre leva, joga, tranca
	p.global_position = Vector3(25, 0.3, 14)
	g.global_position = Vector3(23, 0, 14)
	g._script_lock = false
	await g.prender_na_jaula(p, 2, true)
	var d: Vector3 = p.global_position - jm.centro(2)
	ok(Vector2(d.x, d.z).length() < 1.0, "1ª captura: jogador dentro da jaula 2 (%s)" % p.global_position)
	ok(h.jaula_com_cadeado(2) and not h.jaula_aberta(2), "1ª captura: porta fechada com cadeado")
	ok(h.preso_na_jaula(2) == p, "jogador é o preso da jaula 2")
	# preso não abre
	h._pedido_jaula(2, 1, p)
	ok(not h.jaula_aberta(2), "preso não abre sozinho")
	# jaula 2 ocupada: o padre escolhe outra
	ok(h.jaula_livre(p.global_position) != 2, "jaula ocupada não é escolhida")
	# sem ajuda por 30 s solta o preso (anti-trava)
	h._sem_ajuda[2] = 29.9
	await create_timer(1.5).timeout
	ok(h.jaula_aberta(2) and not h.jaula_com_cadeado(2), "solo: solto depois de 30 s")
	# --- 2ª captura: só encosta (sem cadeado), amigo precisa abrir
	h._definir("jaula_3_porta", false)
	g._script_lock = false
	await g.prender_na_jaula(p, 3, false)
	ok(not h.jaula_com_cadeado(3) and not h.jaula_aberta(3), "2ª captura: porta encostada, sem cadeado")
	h._pedido_jaula(3, 1, p)
	ok(not h.jaula_aberta(3), "2ª captura: preso não abre")
	# o amigo (fora da jaula) abre só encostando
	p.global_position = jm.ponto_frente(3)
	h._pedido_jaula(3, 1, p)
	ok(h.jaula_aberta(3), "amigo abre a porta encostada")
	# preso sai da partida/morre com a jaula fechada: abre e tira o cadeado (nao fica vazia trancada)
	h._definir("jaula_1_porta", false)
	h._definir("jaula_1_cadeado", true)
	h.registrar_preso(1, p)
	p.global_position = jm.centro(1)
	ok(h.preso_na_jaula(1) == p, "registrado como preso da jaula 1")
	p.set("is_dead", true)
	await create_timer(0.5).timeout
	ok(h.jaula_aberta(1) and not h.jaula_com_cadeado(1), "preso saiu: jaula vazia abre sem cadeado")
	p.set("is_dead", false)
	print("FALHAS: ", falhas)
	quit()
