extends SceneTree
# Correções da revisão: destrava do padre, ids com formato exato, arrombar com um pé de cabra só.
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
	var g = get_first_node_in_group("ghost")
	var h: Node = root.find_child("Historia", true, false)
	g._script_lock = true
	g.liberar_trava()
	ok(g._script_lock == false, "liberar_trava solta o padre")
	g._script_lock = true
	g.current_phase = g.Phase.ACTIVE
	g._lock_t = 61.0
	g._physics_process(0.016)
	ok(g._script_lock == false, "watchdog solta o padre depois de 60 s")
	ok(not h._id_valido("vela_1_x") and not h._id_valido("jaula_2_x") and not h._id_valido("fus_1_9") and h._id_valido("vela_4") and h._id_valido("jaula_3"), "ids com formato exato")
	ok(not h._id_valido("vela_01") and not h._id_valido("seq_0_+1") and not h._id_valido("fus_01") and not h._id_valido("jaula_00") and h._id_valido("seq_3_2"), "ids com zero à esquerda/sinal recusados")
	ok(h.SPOTS["s_cima_12"][1].x == 33.5, "bilhete s_cima_12 fica no poste (33,5)")
	# jaula do subsolo só vale com a grade da escada aberta
	var jm: Node = h._jaulas_mundo()
	var i_ok: int = h.jaula_livre(Vector3(-20, 0, 10))
	ok(i_ok >= 0 and jm.centro(i_ok).y > -2.0, "grade fechada: o padre só prende em jaula de cima (jaula %d)" % i_ok)
	h._definir("porta_subsolo_aberta", true)
	var perto_sub: int = h.jaula_livre(Vector3(12.5, -3.5, -25.5))
	ok(perto_sub >= 0 and jm.centro(perto_sub).y < -2.0, "grade aberta: jaula do subsolo volta a valer (jaula %d)" % perto_sub)
	# preso que saiu da partida (nó apagado): a limpeza abre a jaula e não dá erro
	var fantasma := Node3D.new()
	root.add_child(fantasma)
	h.registrar_preso(1, fantasma)
	fantasma.free()
	h._vigiar_jaulas(0.1)
	ok(h.jaula_aberta(1) and h.preso_na_jaula(1) == null, "jaula do jogador que saiu é reaberta")
	quit()
