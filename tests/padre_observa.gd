extends SceneTree
# Mexeu num puzzle longe do padre: ele vem, fica a ~10 m olhando e sussurrando; se chegar perto, caça.
var main: Node
var frames := 0
var g: Node
var p: Node
var h: Node
func ok(c: bool, m: String) -> void: print(("OK   " if c else "FALHA ") + m)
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
	h = root.find_child("Historia", true, false)
	g.current_phase = g.Phase.ACTIVE
	g.current_state = g.State.PATROL
	g._wake_timer = 0.0
	g._obs_cd = 0.0
	g._voz_cd = 999.0
	g._conectar_vigia()
	g.global_position = Vector3(0, 0, -40)
	p.global_position = Vector3(0, 0.3, 10)
	print("pre: phase=", g.current_phase, " state=", g.current_state, " wake=", g._wake_timer, " cd=", g._obs_cd, " lock=", g._script_lock)
	g._on_puzzle_mexido("cofre_d9", 1)   # mexeu num puzzle
	await create_timer(1.0).timeout
	ok(g._script_lock, "padre entrou em modo observar")
	await create_timer(14.0).timeout
	var d: float = g.global_position.distance_to(p.global_position)
	print("distancia ", d, " lock=", g._script_lock)
	ok(d > 6.0 and d < 16.0, "ficou de longe olhando (%.1f m)" % d)
	g.global_position = p.global_position + Vector3(0, 0, -4)  # chegou perto
	await physics_frame
	await physics_frame
	await physics_frame
	ok(g.current_state == g.State.CHASE, "chegou perto: vira perseguicao (estado %s)" % g.current_state)
	ok(g._grito_cd > 0.0, "gritou ao comecar a cacar")
	quit()
