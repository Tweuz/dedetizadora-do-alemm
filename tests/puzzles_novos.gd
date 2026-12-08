extends SceneTree
# Sino e órgão, espelhos e luz, procissão da vela.
var main: Node
var frames := 0
func ok(c: bool, m: String) -> void: print(("OK   " if c else "FALHA ") + m)
func _initialize() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main); current_scene = main
func _process(_d: float) -> bool:
	frames += 1
	if frames == 5: main._on_host_requested("T", 1)
	if frames == 400: _roda()
	return false
func _perto(h, id: String, p) -> void:
	for n in get_nodes_in_group("interactables"):
		if n.get("id") == id:
			p.global_position = n.global_position + Vector3(0, -0.9, 0.5)
			return
	print("FALHA sem nó ", id)
func _roda() -> void:
	var h = main.get_node("Historia")
	var p = get_first_node_in_group("players")
	# --- sino: toca, tem cooldown
	_perto(h, "sino", p)
	h._servidor_processa("sino", 1)
	ok(int(h.estado.get("sino_toque", 0)) == 1, "sino toca")
	h._servidor_processa("sino", 1)
	ok(int(h.estado.get("sino_toque", 0)) == 1, "sino tem espera entre toques")
	# --- órgão: a ordem do sino abre o armário (retratos_ok)
	var ordem: Array = h.dados.get("ordem_retratos")
	for q in ordem:
		_perto(h, "retrato_%d" % int(q), p)
		h._servidor_processa("retrato_%d" % int(q), 1)
	ok(h.tem("retratos_ok"), "tocar os quadros na ordem do sino resolve")
	# --- espelhos
	var alvo: Array = h.dados.get("espelhos")
	ok(alvo.size() == 3 and int(alvo[0]) >= 1, "3 ângulos sorteados")
	var ordem_giro := [0, 1, 2]
	for i in ordem_giro:
		_perto(h, "espelho_%d" % i, p)
		# gira o espelho i: o primeiro passa de longe (errado primeiro: gira o 1 antes do 0)
	_perto(h, "espelho_1", p)
	h._servidor_processa("espelho_1", 1)
	ok(int(h.estado.get("espelhos_alcance", 0)) == 0, "espelho 2 antes do 1: a luz não passa")
	for i in range(3):
		_perto(h, "espelho_%d" % i, p)
		var guard := 0
		while int(h.estado.get("espelho_%d" % i, 0)) != int(alvo[i]) and guard < 9:
			h._servidor_processa("espelho_%d" % i, 1)
			guard += 1
		if i < 2:
			ok(int(h.estado.get("espelhos_alcance", 0)) >= i + 1, "espelho %d certo: luz chega ao próximo" % (i + 1))   # >=: o espelho seguinte pode já estar certo (girado antes)
	# o espelho 1 já tinha sido girado antes; se o alcance não fechou, termina de acertar de novo
	for i in range(3):
		var g2 := 0
		_perto(h, "espelho_%d" % i, p)
		while int(h.estado.get("espelho_%d" % i, 0)) != int(alvo[i]) and g2 < 9:
			h._servidor_processa("espelho_%d" % i, 1); g2 += 1
	ok(h.tem("caixa_aberto"), "3 espelhos certos abrem a caixa de ferro")
	# --- procissão da vela
	_perto(h, "ritual_vela", p)
	h._servidor_processa("ritual_vela", 1)
	ok(int(h.estado.get("ritual_vela", 0)) == 0, "sem o pentagrama cheio a vela não acende")
	h._definir("pentagrama_cheio", true)
	h._servidor_processa("ritual_vela", 1)
	ok(int(h.estado.get("ritual_vela", 0)) == 1, "pegou a vela do ritual")
	# correndo apaga
	h._ritual_pos_ant = p.global_position
	p.global_position += Vector3(4.0, 0, 0)
	h._ritual_t = 0.5
	h._vigiar_ritual(0.01)
	ok(int(h.estado.get("ritual_vela", 0)) == 0 and not h.tem("pentagrama_completo"), "correndo, a vela apaga")
	# andando até o centro completa
	_perto(h, "ritual_vela", p)
	h._servidor_processa("ritual_vela", 1)
	ok(int(h.estado.get("ritual_vela", 0)) == 1, "pegou de novo")
	p.global_position = Vector3(25.0, -3.0, -33.0)
	h._vigiar_ritual(0.01)
	ok(h.tem("pentagrama_completo"), "vela viva no centro: pentagrama completo")
	# escondida apaga
	h.estado.erase("pentagrama_completo")
	h._definir("ritual_vela", 0)
	_perto(h, "ritual_vela", p)
	h._servidor_processa("ritual_vela", 1)
	p.escondido_em = 2
	h._vigiar_ritual(0.01)
	ok(int(h.estado.get("ritual_vela", 0)) == 0, "esconder-se com a vela apaga")
	p.escondido_em = -1
	quit()
