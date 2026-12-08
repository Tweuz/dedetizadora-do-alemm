extends SceneTree
# Feixe forte (botão direito): só com a luz acesa e pilha; gasta 4x; atordoa em 0,4 s, por 1,6x o tempo,
# custa 35; desliga junto com a lanterna e com a pilha fraca. A luz fica mais estreita e forte.
var main: Node
var f := 0
var falhas := 0
var t0 := 0
var fase := 0
var g; var p
func ok(c: bool, m: String) -> void:
	print(("OK   " if c else "FALHA ") + m)
	if not c: falhas += 1
func _initialize() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main); current_scene = main
func _process(_d: float) -> bool:
	f += 1
	if f == 5: main._on_host_requested("T", 1, true)
	if f == 250:
		g = get_first_node_in_group("ghost"); p = get_first_node_in_group("players")
		# sem luz não liga
		p.set_flashlight_state(false)
		p._pedir_feixe(true)
		ok(not p.feixe_forte, "lanterna apagada: sem feixe forte")
		p.set_flashlight_state(true)
		p.bateria = 100.0
		p._pedir_feixe(true)
		ok(p.feixe_forte and p.flashlight.get_meta("forte", false), "lanterna acesa + botão direito: feixe forte")
		# gasta 4x
		p._bateria_servidor(10.0)
		var gasto: float = 100.0 - p.bateria
		ok(gasto > 4.0 * 100.0 / 480.0 * 10.0 * 0.95, "gasta 4x (%.1f em 10 s)" % gasto)
		# atordoa mais tempo e custa mais
		p.bateria = 100.0
		g.current_phase = g.Phase.ACTIVE
		var normal: float = g._stun_dur
		g._atordoar_com_luz(p)
		ok(absf(g._stun_t - normal * g.FEIXE_DUR) < 0.01, "atordoa %.1f s (normal %.1f)" % [g._stun_t, normal])
		ok(absf(p.bateria - 65.0) < 0.5, "custa 35 de pilha (ficou %.1f)" % p.bateria)
		ok(g.FEIXE_TEMPO < g.LUZ_TEMPO and g.FEIXE_ALCANCE > g.LUZ_ALCANCE, "mais rápido e de mais longe")
		# soltar desliga; apagar a lanterna desliga
		p._pedir_feixe(false)
		ok(not p.feixe_forte, "soltou o botão: normal")
		p._pedir_feixe(true)
		p.set_flashlight_state(false)
		ok(not p.feixe_forte and not p.flashlight.get_meta("forte", false), "apagou a lanterna: sem feixe")
		# pilha fraca: servidor desliga
		p.set_flashlight_state(true)
		p.bateria = 8.3
		p._pedir_feixe(true)
		p._bat_envio = 0.0
		p._bateria_servidor(0.5)
		ok(not p.feixe_forte, "pilha fraca: o servidor desliga o feixe (%.1f)" % p.bateria)
		p.set_feixe_forte(false)
		p.bateria = 3.0
		p._pedir_feixe(true)
		ok(not p.feixe_forte, "pilha abaixo de 8: não liga")
		# visual: luz estreita e forte
		p.bateria = 100.0
		p.rpc_bateria(100.0)
		p._pedir_feixe(true)
		t0 = Time.get_ticks_msec(); fase = 1
	if fase == 1 and Time.get_ticks_msec() - t0 > 800:
		ok(p.flashlight.spot_angle < 25.0 and p.flashlight.spot_range > 30.0, "luz estreita (%.0f graus) e longa (%.0f m)" % [p.flashlight.spot_angle, p.flashlight.spot_range])
		print("LANTERNA_FORTE: ", "OK" if falhas == 0 else "%d falhas" % falhas)
		quit(falhas)
	return false
