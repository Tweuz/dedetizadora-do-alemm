extends SceneTree
# Padre queimado (rodada 9): depois de acordar, o bicho é o modelo do Blender com esqueleto
# e os clipes trocam pelo que ele faz: parado, andar, correr, atordoado (lanterna) e atacar.
var main: Node
var frames := 0
var falhas := 0
var g: Node3D
var ap: AnimationPlayer
var fase := 0
var t0 := 0
func ok(c: bool, m: String) -> void:
	print(("OK   " if c else "FALHA ") + m)
	if not c: falhas += 1
func _initialize() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main); current_scene = main
func _process(d: float) -> bool:
	frames += 1
	if frames == 5: main._on_host_requested("T", 1, true)
	if frames == 200:
		g = get_first_node_in_group("ghost")
		g.set_physics_process(false)
		g.current_phase = 2
		g._wake_timer_visual = 0.0
	if frames == 330:
		var raiz: Node3D = g._creature_root
		ok(raiz != null and raiz.visible, "forma de bicho visível depois de acordar")
		var m := raiz.get_node_or_null("PadreQueimado")
		ok(m != null, "o bicho é o modelo do padre queimado (.glb)")
		ap = raiz.get_meta("anim", null)
		ok(ap != null and ap.current_animation == "parado", "parado toca o clipe 'parado' (%s)" % (ap.current_animation if ap else "-"))
		for n in ["parado", "andar", "correr", "atacar", "atordoado"]:
			ok(ap.has_animation(n), "tem o clipe " + n)
		ok(g._creature_head is BoneAttachment3D, "cabeça presa no osso")
		var olhos := m.find_children("Olho_*", "MeshInstance3D", true, false)
		ok(olhos.size() == 2, "dois olhos em brasa")
		# altura: topo da cabeça entre 1,9 e 2,6 m acima dos pés
		var alt: float = (g._creature_head as Node3D).global_position.y - g.global_position.y
		ok(alt > 1.7 and alt < 2.35, "cabeça a %.2f m do chão" % alt)
		fase = 1; t0 = frames
	if fase == 1:
		g.global_position += Vector3(0, 0, -4.5 * d)   # corre
		if frames - t0 == 40:
			ok(ap.current_animation == "correr", "correndo toca 'correr' (%s, vel %.1f)" % [ap.current_animation, g._anim_speed])
			fase = 2; t0 = frames
	elif fase == 2:
		g.global_position += Vector3(0, 0, -1.8 * d)   # anda
		if frames - t0 == 50:
			ok(ap.current_animation == "andar", "andando toca 'andar' (%s, vel %.1f)" % [ap.current_animation, g._anim_speed])
			g._rpc_atordoado(1.5)
			fase = 3; t0 = frames
	elif fase == 3:
		if frames - t0 == 5:
			ok(ap.current_animation == "atordoado", "lanterna: toca 'atordoado' (%s)" % ap.current_animation)
			fase = 4; t0 = Time.get_ticks_msec()
	elif fase == 4:
		if Time.get_ticks_msec() - t0 > 1800:
			g._sorrir()
			fase = 5; t0 = frames
	elif fase == 5:
		if frames - t0 == 5:
			ok(ap.current_animation == "atacar", "encarando: toca 'atacar' (%s)" % ap.current_animation)
			print("FALHAS: %d" % falhas)
			quit()
	return false
