extends SceneTree
# Padre pega o jogador 3 vezes na casa: onde ele é solto, se dá para continuar jogando, tela de morte e "jogar de novo".
const Robo := preload("res://tests/robo.gd")
var falhas := 0

func _init() -> void:
	_run.call_deferred()

func ok(c: bool, t: String) -> void:
	if not c:
		falhas += 1
	print(("OK   " if c else "FALHOU ") + t)

func _run() -> void:
	Engine.set_meta("modo_noite", true)
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	await create_timer(1.0).timeout
	main.debug_seed = 4242
	main._on_host_requested("Robo", 1, true)
	var p: CharacterBody3D = null
	while p == null:
		await process_frame
		p = get_first_node_in_group("players")
	var g: Node3D = get_first_node_in_group("ghost")
	var n: Node = main.get_node("Noite")
	await create_timer(1.0).timeout
	print("jaulas=%d esconderijos=%d captured_spots=%d" % [get_nodes_in_group("jaulas").size(),
		get_nodes_in_group("interactables").filter(func(i): return str(i.get("id")).begins_with("esc_")).size(),
		get_nodes_in_group("captured_spots").size()])
	n.t_prox = 0.1
	await create_timer(1.0).timeout
	for k in 3:
		var antes: int = p.lives
		var t := 0.0
		# em cômodos diferentes: andar de cima, porão, térreo
		p.global_position = [Vector3(4.5, 3.6, 3.5), Vector3(-5.0, -2.8, 3.9), Vector3(5.0, 0.2, 1.0)][k]
		while p.lives == antes and t < 150.0:
			await physics_frame
			t += 1.0 / 60.0
			g._last_seen_player_pos = p.global_position
			if fmod(t, 5.0) < 0.02 and g.current_state != 1 and not g._script_lock:
				g._chase_cooldown_timer = 0.0
				g.alertar(p.global_position, p)
		ok(p.lives == antes - 1, "captura %d em %.0f s" % [k + 1, t])
		t = 0.0
		while (g._script_lock or p.cutscene_lock) and t < 60.0 and not p.is_dead:
			await physics_frame
			t += 1.0 / 60.0
		if p.is_dead:
			break
		await create_timer(1.0).timeout
		var pos := p.global_position
		var mapa: RID = p.get_world_3d().navigation_map
		var perto := NavigationServer3D.map_get_closest_point(mapa, pos)
		print("  solto em %v depois de %.1f s, padre em %v" % [pos, t, g.global_position])
		ok(pos.distance_to(perto) < 0.8, "lugar onde soltou é chão da casa (%.2f m da navegação)" % pos.distance_to(perto))
		ok(g.global_position.distance_to(pos) > 0.0, "distância do padre: %.1f m" % g.global_position.distance_to(pos))
		p._em_captura = true
		var robo := Robo.new(self, p)
		var h := await robo.ir(Vector3(0, 0, 4.0), 1.0, 60.0)
		ok(h, "consegue andar dali até o hall %s" % robo.motivo)
		p._em_captura = false
	ok(p.is_dead, "morreu na 3ª")
	await create_timer(5.0).timeout
	var tf: Node = get_first_node_in_group("tela_fim")
	var textos: Array = tf.find_children("*", "Label", true, false).filter(func(l): return l.is_visible_in_tree()).map(func(l): return l.text)
	print("  tela: %s" % [textos])
	ok(not str(textos).contains("cemitério"), "tela de morte não fala em cemitério")
	ok(not n.ativa, "a noite para quando todos morrem")
	var bots: Array = tf.find_children("*", "Button", true, false).filter(func(b): return b.is_visible_in_tree())
	ok(bots.size() == 3, "3 botões")
	bots[0].pressed.emit()
	await create_timer(12.0).timeout
	var n2: Node = current_scene.get_node_or_null("Noite") if current_scene else null
	ok(n2 != null and n2.ativa and current_scene.has_node("CasaVelorio"), "jogar de novo volta para a Vigília")
	ok(get_nodes_in_group("players").size() == 1, "jogador nasceu de novo")
	print("NOITE CAPTURA: %s" % ("OK" if falhas == 0 else "%d FALHAS" % falhas))
	quit(0 if falhas == 0 else 1)
