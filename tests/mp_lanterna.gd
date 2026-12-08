extends SceneTree
# Rede (dois terminais): godot --headless --path . --script tests/mp_lanterna.gd -- --host  e depois  -- --cli
# Pilha do cliente gasta e chega a ele; ícone aparece; lanterna fraca do host aparece fraca no cliente;
# pilha do cliente acaba no servidor -> a lanterna dele apaga em todos; sem pilha não liga.
# Lanterna em grupo: --host ou --cli. Host gasta a pilha do cliente e a própria; cliente confere o que vê.
var main: Node
var f := 0
var host := false
var t := 0.0
var t_conn := -1.0
var feito := {}
func _initialize() -> void:
	host = "--host" in OS.get_cmdline_user_args()
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main); current_scene = main
func _eu() -> Node:
	for p in get_nodes_in_group("players"):
		if p.is_multiplayer_authority(): return p
	return null
func _outro() -> Node:
	for p in get_nodes_in_group("players"):
		if not p.is_multiplayer_authority(): return p
	return null
func _p(m: String) -> void:
	print("[%s %.1f] %s" % ["HOST" if host else "CLI", t, m])
func _process(dt: float) -> bool:
	f += 1; t += dt
	if f == 5:
		if host: main._on_host_requested("Host", 1)
		else: main._on_join_requested("127.0.0.1", "Cli")
	if f < 10: return false
	var eu := _eu(); var outro := _outro()
	if t_conn < 0.0 and eu and outro: t_conn = t; _p("dois jogadores")
	if t_conn < 0.0:
		if t > 40.0: _p("FALHA sem conexão"); quit()
		return false
	var dt2 := t - t_conn
	if not host:
		if dt2 > 2.0 and not feito.has("liga"):
			feito["liga"] = 1; _p("minha lanterna começa ligada=%s" % eu.flashlight.visible)
		if dt2 > 9.0 and not feito.has("c1"):
			feito["c1"] = 1
			_p(("OK   " if eu.bateria < 99.0 else "FALHA ") + "minha pilha gasta e chega do servidor: %.1f" % eu.bateria)
		if dt2 > 16.0 and not feito.has("c2"):
			feito["c2"] = 1
			var hud: Control = eu.get_node("HUD/PilhaHUD")
			_p(("OK   " if eu.bateria < 15.0 else "FALHA ") + "servidor baixou minha pilha: %.1f" % eu.bateria)
			_p(("OK   " if hud.visible and hud.modulate.a > 0.5 else "FALHA ") + "ícone da pilha aparece (alfa %.2f)" % hud.modulate.a)
			var fl: SpotLight3D = outro.flashlight
			var fat: float = float(fl.get_meta("bateria_fator", 1.0))
			_p(("OK   " if fl.visible and fat < 0.8 else "FALHA ") + "lanterna do host aparece fraca aqui: visível=%s fator=%.2f energia=%.2f" % [fl.visible, fat, fl.light_energy])
			var fl2: SpotLight3D = eu.flashlight
			_p("minha lanterna: fator=%.2f energia=%.2f" % [float(fl2.get_meta("bateria_fator", 1.0)), fl2.light_energy])
		if dt2 > 26.0 and not feito.has("c3"):
			feito["c3"] = 1
			_p(("OK   " if not eu.flashlight.visible and eu.bateria <= 0.0 else "FALHA ") + "pilha acabou: minha lanterna apagou (visível=%s, pilha %.1f)" % [eu.flashlight.visible, eu.bateria])
			eu.toggle_flashlight()
		if dt2 > 28.0 and not feito.has("c4"):
			feito["c4"] = 1
			_p(("OK   " if not eu.flashlight.visible else "FALHA ") + "sem pilha não liga (visível=%s)" % eu.flashlight.visible)
		if dt2 > 29.0: quit()
	else:
		if dt2 > 8.0 and not feito.has("h1"):
			feito["h1"] = 1
			_p("pilha do cliente no servidor: %.1f, lanterna dele=%s" % [outro.bateria, outro.flashlight.visible])
			outro.server_gastar_bateria(outro.bateria - 10.0)
			eu.set_flashlight_state.rpc(true)
			eu.server_gastar_bateria(eu.bateria - 8.0)
			_p("baixei: cliente %.1f, eu %.1f" % [outro.bateria, eu.bateria])
		if dt2 > 18.0 and not feito.has("h2"):
			feito["h2"] = 1
			outro.server_gastar_bateria(outro.bateria - 0.5)
			_p("pilha do cliente quase zero: %.1f" % outro.bateria)
		if dt2 > 25.0 and not feito.has("h3"):
			feito["h3"] = 1
			_p("no servidor: lanterna do cliente visível=%s pilha %.1f" % [outro.flashlight.visible, outro.bateria])
		if dt2 > 31.0: quit()
	return false
