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
var casos := [
	[Vector3(-0.9, 3.36, -4.8), Vector3(1.4, 0.0, -5.4)],
	[Vector3(-0.9, 3.36, -4.8), Vector3(-1.4, 0.0, 0.8)],
	[Vector3(0.1, -3.0, -4.8), Vector3(0.0, -3.0, 3.5)],
	[Vector3(0.1, -3.0, -4.8), Vector3(1.4, 0.0, -5.4)],
	[Vector3(-1.4, 3.4, -5.5), Vector3(1.4, 0.0, -5.4)],
	[Vector3(0.5, 3.4, -4.0), Vector3(1.4, -3.0, 0.3)],
]
var ci := 0
var t_caso := 0.0
func _process(_d: float) -> bool:
	var t := agora()
	if step == 0 and t > 1.0:
		n = main.get_node("Noite")
		main._on_host_requested("Host", 1, true)
		step = 1
	if step == 1 and n.mundo_pronto and get_first_node_in_group("ghost") != null and t > 12.0:
		g = get_first_node_in_group("ghost")
		n._acordar_padre()
		step = 2; t_caso = t
		_novo_caso()
	if step == 2:
		g.set("_stuck_timer", 0.0)
		var alvo: Vector3 = casos[ci][1]
		var d: float = g.global_position.distance_to(alvo)
		if d < 1.2 or t - t_caso > 25.0:
			print("CASO %d: %s -> %s  d=%.1f  t=%.1f  pos=%v" % [ci, casos[ci][0], alvo, d, t - t_caso, g.global_position])
			ok(d < 1.2, "caso %d chegou" % ci)
			ci += 1
			if ci >= casos.size():
				var nmr: RID = g.nav_agent.get_navigation_map()
				var rn := 0
				for r in get_nodes_in_group("rota_cacador"):
					var qq: Vector3 = NavigationServer3D.map_get_closest_point(nmr, (r as Node3D).global_position)
					if qq.distance_to((r as Node3D).global_position) > 1.0:
						rn += 1
				ok(rn == 0, "todos os pontos da rota ainda têm navegação (%d sem)" % rn)
				print("TRAVA PADRE: ", "OK" if falhas == 0 else "%d falhas" % falhas)
				quit(falhas)
				return true
			_novo_caso()
			t_caso = t
	return false
func _novo_caso() -> void:
	g.global_position = casos[ci][0] + Vector3(0, 0.1, 0)
	g.velocity = Vector3.ZERO
	var nm: RID = g.nav_agent.get_navigation_map()
	g._current_patrol_marker = null
	g.current_state = g.State.PATROL
	g._is_waiting_at_point = false
	g.nav_agent.target_position = casos[ci][1]

func _em_jaula(v: Vector3) -> bool:
	for j in get_nodes_in_group("jaulas"):
		var cj: Vector3 = (j as Node3D).global_position
		if absf(v.x - cj.x) < 0.9 and absf(v.z - cj.z) < 0.9 and absf(v.y - cj.y) < 1.0:
			return true
	return false
