extends SceneTree
# O padre desce aos subsolos atrás de quem está lá, e grita de vez em quando do nada.
var main: Node
var frames := 0
func ok(c: bool, m: String) -> void: print(("OK   " if c else "FALHA ") + m)
func _initialize() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main); current_scene = main
func _process(_d: float) -> bool:
	frames += 1
	if frames == 5: main._on_host_requested("T", 1)
	if frames == 300: main.get_node("Historia")._definir("porta_subsolo_aberta", true)
	if frames == 1100: _roda()
	return false
func _roda() -> void:
	var g = get_first_node_in_group("ghost")
	var p = get_first_node_in_group("players")
	g.current_phase = g.Phase.ACTIVE
	g.global_position = Vector3(0, 0.5, 0)
	p.global_position = Vector3(25, -6.5, -53)
	ok(g._jogador_no_fundo() == p, "acha o jogador nos subsolos")
	var desceu := 0
	for i in range(60):
		g.global_position = Vector3(0, 0.5, 0)
		g._pick_next_patrol_point()
		if g.nav_agent.target_position.y < -2.0:
			desceu += 1
	print("INFO destinos nos subsolos: %d de 60" % desceu)
	ok(desceu >= 20, "com jogador embaixo o padre escolhe descer (%d de 60)" % desceu)
	p.global_position = Vector3(0, 0.5, 5)
	ok(g._jogador_no_fundo() == null, "jogador em cima: sem preferência pelo fundo")
	# grito ambiente: dispara quando o tempo zera e não durante a perseguição
	g._script_lock = false
	g.current_state = g.State.PATROL
	g._grito_amb_t = 0.01
	g._vigiar_grito_ambiente(0.02)
	ok(g._grito_amb_t > 20.0, "grito ambiente dispara e sorteia o próximo (%.0f s)" % g._grito_amb_t)
	# rodada 10: grito de longe (grave, abafado, com eco), ouvido de qualquer distância
	var gr: AudioStreamPlayer = g.get_node_or_null("GritoAmbiente")
	ok(gr != null and gr.stream != null, "grito ambiente tem som")
	if gr:
		var bi := AudioServer.get_bus_index(gr.bus)
		ok(gr.bus == "GritoLonge" and bi != -1 and AudioServer.get_bus_effect_count(bi) >= 2, "bus GritoLonge com filtro e eco")
		ok(gr.pitch_scale < 0.8, "mais grave que o da perseguição (pitch %.2f)" % gr.pitch_scale)
		ok(gr.volume_db <= -2.0 and gr.volume_db >= -15.0 and not AudioServer.is_bus_mute(bi), "volume audível (%.1f dB)" % gr.volume_db)
	g.current_state = g.State.CHASE
	g._grito_amb_t = 0.01
	g._vigiar_grito_ambiente(0.02)
	ok(is_equal_approx(g._grito_amb_t, 0.01), "não grita durante a perseguição (o tempo nem corre)")
	quit()
