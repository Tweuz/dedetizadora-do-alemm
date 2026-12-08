extends SceneTree
# Atordoado pela lanterna: o visual do padre treme/recua em todas as máquinas e volta ao normal
# depois (o deslocamento não se acumula na animação).
var main: Node
var frames := 0
var falhas := 0
var g: Node3D
var base_pos: Vector3
var base_rot: Vector3
var max_desl := 0.0
var fase := 0
var t0 := 0
func ok(c: bool, m: String) -> void:
	print(("OK   " if c else "FALHA ") + m)
	if not c: falhas += 1
func _initialize() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main); current_scene = main
func _process(_d: float) -> bool:
	frames += 1
	if frames == 5: main._on_host_requested("T", 1, true)
	if frames == 200:
		g = get_first_node_in_group("ghost")
		g.set_physics_process(false)
		g.current_phase = 2
		g._wake_timer_visual = 0.0
	if frames == 320:
		base_pos = g._visual.position
		base_rot = g._visual.rotation
		g._rpc_atordoado(1.0)
		ok(g._stun_vis > 0.0, "rpc liga o atordoamento visual")
		ok(g.get_children().any(func(c): return c is AudioStreamPlayer3D and c.playing), "toca o som do atordoado")
		fase = 1
		t0 = Time.get_ticks_msec()
	if fase == 1:
		max_desl = maxf(max_desl, (g._visual.rotation - base_rot).length() + (g._visual.position - base_pos).length())
		if Time.get_ticks_msec() - t0 > 1600:
			ok(max_desl > 0.1, "o padre treme/recua (desvio máx. %.2f)" % max_desl)
			var volta: float = (g._visual.rotation - base_rot).length() + Vector3(g._visual.position.x - base_pos.x, 0, g._visual.position.z - base_pos.z).length()
			ok(volta < 0.03 and g._tremor_pos == Vector3.ZERO, "volta ao normal depois (resto %.3f)" % volta)
			print("FALHAS: %d" % falhas)
			quit()
	return false
