extends SceneTree
var main: Node
var frames := 0
var g: Node
var p: Node
var cen := 0
var t_ini := 0.0
var cenarios := [
	["capela_vao_leste", Vector3(6.35, 0.3, -30), Vector3(0.0, 0.3, -25.0)],
	["capela_vao_leste_fundo", Vector3(6.35, 0.3, -41), Vector3(0.0, 0.3, -25.0)],
	["atras_do_altar", Vector3(2.5, 0.3, -44.5), Vector3(0.0, 0.3, -25.0)],
	["canto_oeste_altar", Vector3(-6.3, 0.3, -44.0), Vector3(0.0, 0.3, -25.0)],
	["oeste_entre_bancos", Vector3(-5.6, 0.3, -22.8), Vector3(0.0, 0.3, -18.0)],
]
var estado := 0
func _initialize() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main); current_scene = main
func _process(_d: float) -> bool:
	frames += 1
	if frames == 5: main._on_host_requested("T", 1)
	if frames < 300: return false
	if frames == 300:
		g = get_first_node_in_group("ghost"); p = get_first_node_in_group("players")
		g.current_phase = g.Phase.ACTIVE
		g.caught_cooldown_time = 0.0
		estado = 1
	var now := Time.get_ticks_msec() / 1000.0
	if estado == 1:
		var c = cenarios[cen]
		p.lives = 3; p._em_captura = false; p.is_dead = false
		p.cutscene_lock = false
		g._script_lock = false
		p.global_position = c[1]; p.velocity = Vector3.ZERO
		g.global_position = c[2]; g.velocity = Vector3.ZERO
		g._current_target_player = p
		g._enter_chase(p)
		t_ini = now; estado = 2; return false
	if estado == 2:
		p.global_position = cenarios[cen][1]; p.velocity = Vector3.ZERO
		p.cutscene_lock = true  # parado
		if p.lives < 3:
			print("PEGOU   ", cenarios[cen][0], " em ", snappedf(now - t_ini, 0.1), "s")
			cen += 1; estado = 4 if cen < cenarios.size() else 3; t_ini = now; return false
		if now - t_ini > 20.0:
			print("NAO PEGOU ", cenarios[cen][0], " ghost em ", g.global_position, " estado=", g.current_state, " dist=", snappedf(g.global_position.distance_to(p.global_position),0.1))
			cen += 1; estado = 1 if cen < cenarios.size() else 3
	# Depois de uma captura o padre carrega o jogador (cena longa): espera acabar antes do próximo cenário
	if estado == 4:
		p.cutscene_lock = false
		if now - t_ini > 25.0:
			estado = 1
	if estado == 3: quit()
	return false
