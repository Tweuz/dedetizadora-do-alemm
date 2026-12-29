extends SceneTree
# Vigília completa no servidor: troca o cemitério pela casa, jogador nasce no hall, padre dorme na cripta,
# acorda na 1ª badalada e anda pela casa; pilhas nascem nos pontos de item.
var main: Node
var n: Node
var t0 := 0.0
var step := 0
var falhas := 0
var g: Node
var pos0 := Vector3.ZERO
var max_y := -99.0
var visitou := {}
func ok(c: bool, m: String) -> void:
	if not c:
		falhas += 1
		print("FALHA: ", m)
	else:
		print("OK   ", m)
func _initialize() -> void:
	Engine.set_meta("modo_noite", true)
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main); current_scene = main
	t0 = Time.get_ticks_msec() / 1000.0
func agora() -> float: return Time.get_ticks_msec() / 1000.0 - t0
func _process(_d: float) -> bool:
	var t := agora()
	if step == 0 and t > 1.0:
		n = main.get_node("Noite")
		main._on_host_requested("Host", 1, true)
		step = 1; set_meta("t1", t)
	if step == 1 and n.mundo_pronto and get_nodes_in_group("players").size() >= 1 and get_first_node_in_group("ghost") != null:
		ok(main.get_node_or_null("Cemiterio") == null, "cemitério removido")
		ok(main.get_node_or_null("CasaVelorio") != null, "casa montada")
		var p: Node3D = get_nodes_in_group("players")[0]
		var spawns := get_nodes_in_group("spawn_jogador")
		var perto := false
		for s in spawns:
			if p.global_position.distance_to((s as Node3D).global_position) < 1.0:
				perto = true
		ok(perto, "jogador nasceu num ponto spawn_jogador (%v)" % p.global_position)
		g = get_first_node_in_group("ghost")
		ok(g.current_phase == g.Phase.PRESENCE, "padre dorme (vigília)")
		ok(g.global_position.y < -2.0, "padre dorme na cripta (%v)" % g.global_position)
		ok(get_nodes_in_group("patrol_points").size() >= 30, "rota do padre = pontos de patrulha (%d)" % get_nodes_in_group("patrol_points").size())
		var pilhas := 0
		for it in get_nodes_in_group("items"):
			if str(it.get("item_id")) == "pilha":
				pilhas += 1
		ok(pilhas >= 5, "pilhas nasceram na casa (%d)" % pilhas)
		print("casa montada em ", snappedf(t - get_meta("t1"), 0.1), " s")
		n.escala_tempo = 1.0
		n._badalada()
		ok(g.current_phase == g.Phase.PRESENCE and n._acordar_em > 20.0, "1ª badalada: o padre ainda dorme (folga de %.0f s)" % n._acordar_em)
		n._acordar_em = 0.05
		set_meta("t2", t); step = 2
	if step == 2 and t - get_meta("t2") > 1.0:
		ok(g.current_phase == g.Phase.ACTIVE, "depois da folga o padre acorda")
		ok(get_nodes_in_group("jaulas").size() == 4, "4 jaulas na casa (%d)" % get_nodes_in_group("jaulas").size())
		ok(g.casa_ouvido <= 0.41, "padre ouve menos na casa (x%.2f)" % g.casa_ouvido)
		var pk := 0
		for it in get_nodes_in_group("items"):
			if str(it.get("item_id")) == "pe_de_cabra":
				pk += 1
		ok(pk == 4, "4 pés de cabra na casa (%d)" % pk)
		pos0 = g.global_position
		set_meta("t3", t); step = 3
	if step == 3:
		max_y = maxf(max_y, g.global_position.y)
		visitou[Vector2i(int(g.global_position.x / 4.0), int(g.global_position.z / 4.0))] = true
	if step == 3 and t - get_meta("t3") > 120.0:
		ok(max_y > 0.0, "padre sobe a escada até o térreo (y máx %.1f)" % max_y)
		ok(visitou.size() >= 6, "padre passeia por vários cantos da casa (%d)" % visitou.size())
		var d: float = g.global_position.distance_to(pos0)
		ok(d > 4.0, "padre anda pela casa (%.1f m em 120 s)" % d)
		ok(g.global_position.y > -10.0 and g.global_position.y < 8.0 and absf(g.global_position.x) < 20.0 and g.global_position.z > -30.0 and g.global_position.z < 20.0, "padre continua dentro da casa (%v)" % g.global_position)
		ok(n.hora >= 1, "passou da 1h (hora=%d)" % n.hora)
		ok(n.chamados.size() >= 1, "nasceu um chamado (%s)" % str(n.chamados.keys()))
		var em: Node = main.find_child("EsconderijosMundo", true, false)
		ok(em != null and em.lugares.size() == 9, "9 esconderijos nos marcadores da casa (%d)" % (em.lugares.size() if em else -1))
		var marc := get_nodes_in_group("esconderijo")
		var casam := 0
		if em:
			for l in em.lugares:
				for m in marc:
					if (m as Node3D).global_position.distance_to(l.pos) < 0.05:
						casam += 1
						break
		ok(casam == 9, "cada esconderijo está num marcador (%d)" % casam)
		var itens_pos: Array = []
		var sobre := 0
		for it in get_nodes_in_group("items"):
			for q in itens_pos:
				if (q as Vector3).distance_to((it as Node3D).global_position) < 0.4:
					sobre += 1
			itens_pos.append((it as Node3D).global_position)
		ok(sobre == 0, "nenhum item em cima de outro (%d)" % sobre)
		print("NOITE CASA: ", "OK" if falhas == 0 else "%d falhas" % falhas)
		quit(falhas)
	return false
