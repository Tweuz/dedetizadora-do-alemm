extends SceneTree
# Stamina (sensação): FOV abre um pouco correndo e volta; cansado toca o ofegante; passos mais rápidos correndo.
var f := 0
var fase := 0
var falhas := 0
var fov0 := 0.0
var t0 := 0
func ok(c: bool, m: String) -> void:
	print(("OK   " if c else "FALHA ") + m)
	if not c: falhas += 1
func _initialize() -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main); current_scene = main
func _p() -> Node:
	return get_nodes_in_group("players")[0]
func _process(_d: float) -> bool:
	f += 1
	if fase == 0 and f == 5:
		current_scene._on_host_requested("A", 1, true); fase = 1; f = 0
	elif fase == 1 and f == 700:
		var p := _p()
		p.cutscene_lock = false
		fov0 = p.camera.fov
		Input.action_press("sprint"); Input.action_press("move_forward")
		fase = 2; f = 0; t0 = Time.get_ticks_msec()
	elif fase == 2 and Time.get_ticks_msec() - t0 > 1500:
		var p := _p()
		ok(p.camera.fov > fov0 + 2.0 and p.camera.fov <= fov0 + 5.5, "FOV abre correndo (%.1f -> %.1f)" % [fov0, p.camera.fov])
		ok(p._step_timer <= p.sprint_step_interval, "passo de corrida mais curto (%.2f)" % p._step_timer)
		Input.action_release("sprint"); Input.action_release("move_forward")
		p.stamina = 0.0; p.cansado = true
		fase = 3; f = 0; t0 = Time.get_ticks_msec()
	elif fase == 3 and Time.get_ticks_msec() - t0 > 1500:
		var p := _p()
		ok(absf(p.camera.fov - fov0) < 0.5, "FOV volta ao parar")
		var hud = p.get_node("HUD/StaminaHUD")
		ok(hud._ofegante != null and hud._ofegante.playing, "ofegante tocando cansado")
		print("STAMINA_VISUAL: ", "OK" if falhas == 0 else "%d falhas" % falhas)
		quit(falhas)
	return false
