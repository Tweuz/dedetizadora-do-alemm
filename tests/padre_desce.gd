extends SceneTree
# O padre desce ANDANDO da superfície até o 2º subsolo (rodada 10). Antes a cápsula dele (2,4 m,
# 0,5 m acima do chão) batia na laje do teto do subsolo (pé-direito 2,45 m) na saída da escada e
# ele ficava parado em (9,65; -3; -23,5) até desistir. Hoje a cápsula tem 1,8 m.
var main: Node
var f := 0
var g
var t0 := 0
var falhas := 0
const ALVO := Vector3(43, -7, -56)
func ok(c: bool, m: String) -> void:
	print(("OK   " if c else "FALHA ") + m)
	if not c: falhas += 1
func _initialize() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main); current_scene = main
func _process(_d: float) -> bool:
	f += 1
	if f == 5: main._on_host_requested("T", 1, true)
	if f == 300: main.get_node("Historia")._definir("porta_subsolo_aberta", true)
	if f == 900:
		g = get_first_node_in_group("ghost")
		var p = get_first_node_in_group("players")
		p.set_physics_process(false)
		p.global_position = Vector3(-40, 0.5, 20)
		g.current_phase = g.Phase.ACTIVE
		g._wake_timer = 0.0
		g.current_state = g.State.PATROL
		g.global_position = Vector3(8.75, 0.5, -6.0)
		g.nav_agent.target_position = ALVO
		t0 = Time.get_ticks_msec()
	if t0 > 0:
		if g.nav_agent.target_position.distance_to(ALVO) > 0.5:
			g.nav_agent.target_position = ALVO     # a patrulha não troca o destino no meio do teste
		var s := (Time.get_ticks_msec() - t0) / 1000.0
		if g.global_position.y < -6.0 or s > 60.0:
			ok(g.global_position.y < -6.0, "chegou ao 2º subsolo andando (y %.1f em %.0f s)" % [g.global_position.y, s])
			print("FALHAS: %d" % falhas)
			quit()
	return false
