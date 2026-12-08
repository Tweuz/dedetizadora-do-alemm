extends SceneTree
# Esconderijos: lugares achados, entrar/sair, padre vem, debocha, abre e pega.
var main: Node
var frames := 0
func ok(c: bool, m: String) -> void: print(("OK   " if c else "FALHA ") + m)
func _initialize() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main); current_scene = main
func _process(_d: float) -> bool:
	frames += 1
	if frames == 5: main._on_host_requested("T", 1)
	if frames == 1600: _roda()
	return false
func _roda() -> void:
	var em = main.find_child("EsconderijosMundo", true, false)
	ok(em != null, "nó EsconderijosMundo existe")
	print("INFO lugares: %d, fase %d" % [em.lugares.size(), em._fase])
	ok(em.lugares.size() >= 3, "achou lugares (%d)" % em.lugares.size())
	if em.lugares.size() < 1:
		quit(); return
	var h = main.get_node("Historia")
	var g = get_first_node_in_group("ghost")
	var p = get_first_node_in_group("players")
	var l: Dictionary = em.lugares[0]
	var no = h._no_esconderijo(l.id)
	ok(no != null, "interagível do primeiro lugar")
	p.global_position = (l.pos as Vector3) + (l.frente as Vector3) * 1.5
	h._servidor_processa(l.id, 1)
	await create_timer(0.2).timeout
	ok(p.escondido_em == 0, "entrou no esconderijo")
	ok(p.global_position.distance_to(l.pos) < 0.3, "ficou dentro do armário")
	h._servidor_processa("esc_sair", 1)
	await create_timer(0.2).timeout
	ok(p.escondido_em == -1, "saiu")
	ok(p.global_position.distance_to((l.pos as Vector3) + (l.frente as Vector3) * 1.1) < 0.3, "saiu pela frente")
	# padre longe, em fase ativa, sem ver: não vem; perto: vem; visto: vem sempre
	g.current_phase = g.Phase.ACTIVE
	g._script_lock = false
	g._chase_cooldown_timer = 0.0
	g.current_state = g.State.PATROL
	g.global_position = (l.pos as Vector3) + Vector3(0, 0.3, 0) + (l.frente as Vector3) * 40.0
	h._servidor_processa(l.id, 1)
	await create_timer(0.2).timeout
	ok(g.current_state != g.State.ESCONDERIJO, "longe e sem ver: ainda não sabe")
	g.global_position = (l.pos as Vector3) + Vector3(0, 0.3, 0) + (l.frente as Vector3) * 10.0
	g._esc_vigia_t = 0.0
	g._vigiar_escondidos(0.1)
	ok(g.current_state == g.State.ESCONDERIJO, "perto: sente o jogador e vai")
	# chega e debocha
	g.global_position = (l.pos as Vector3) + Vector3(0, 0.3, 0) + (l.frente as Vector3) * 1.1
	g._state_esconderijo_process(0.1)
	ok(g._esc_fase == 1, "chegou na porta: debocha")
	h._servidor_processa("esc_sair", 1)
	ok(p.escondido_em == 0, "não sai com ele na porta")
	var antes: int = p.lives
	g._esc_t = 4.9
	g._state_esconderijo_process(0.1)
	await create_timer(0.3).timeout
	ok(p.lives == antes - 1 or p._em_captura, "abriu a porta e pegou")
	ok(p.escondido_em == -1, "tirado do armário na captura")
	ok(FalasPadre_ok(), "falas de esconderijo com nome")
	quit()
func FalasPadre_ok() -> bool:
	var F = load("res://scripts/falas_padre.gd")
	return F.ESCONDERIJO.size() >= 4 and F.ESCONDERIJO[0].find("%s") >= 0
