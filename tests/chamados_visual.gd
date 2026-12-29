extends "res://tests/noite_solo.gd"
# Sineta, espelhos, fusíveis e rádio: o robô anda, mira e aperta E de verdade; confere o que aparece e o que toca.
# Rodar com --fixed-fps 60.
var cv: Node
func _novo(t: String) -> void:
	n._novo_chamado(t)
	n.chamados[t].restante = 9999.0
	await create_timer(0.4).timeout
func _vai(id: String) -> bool:
	var no := _no(id)
	var r: bool = no != null
	if r and id.begins_with("ch_fus"):
		r = await robo.ir(no.global_position + Vector3(1.4, 0, 0), 0.4)   # de frente para a chave
	elif r:
		r = await robo.ir(no.global_position, 1.6)
	if r:
		r = await robo.usar(no, 0.9)
	ok(r, "%s: chegou, mirou e usou (%s)" % [id, robo.motivo])
	return r
var robo
func _run() -> void:
	Engine.set_meta("modo_noite", true)
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	await create_timer(1.0).timeout
	main.debug_seed = 4242
	main._on_host_requested("Robo", 1, true)
	while p == null:
		await process_frame
		p = get_first_node_in_group("players")
	n = main.get_node("Noite")
	n.t_prox = 9999.0
	await create_timer(3.0).timeout
	cv = main.get_node("CasaVelorio/Chamados")
	var lamp: Light3D = main.get_node("CasaVelorio/Luzes/porao_lampada")
	robo = Robo.new(self, p)
	ok(not cv._panos[0].visible and not cv._radio.playing and lamp.visible, "antes: espelhos descobertos, rádio mudo, porão aceso")
	# rádio
	await _novo("radio")
	ok(cv._radio.playing and cv._radio.stream.resource_path.ends_with("radio_estatica.ogg") and cv._radio_mostrador.visible, "rádio: estática e mostrador aceso")
	await _vai("ch_radio")
	await create_timer(0.2).timeout
	ok(not n.chamados.has("radio") and cv._radio.stream.resource_path.ends_with("radio_desliga.ogg") and not cv._radio_mostrador.visible, "rádio: desligou")
	var ms := Time.get_ticks_msec()          # o som anda no relógio de verdade, não no --fixed-fps
	while cv._radio.playing and Time.get_ticks_msec() - ms < 4000:
		await process_frame
	ok(not cv._radio.playing, "rádio: silêncio")
	# espelhos
	await _novo("espelhos")
	await _vai("ch_esp_0")
	ok(cv._panos[0].visible and not cv._panos[1].visible, "espelhos: pano só no primeiro")
	await _vai("ch_esp_1")
	await create_timer(0.3).timeout
	ok(cv._panos[1].visible and not n.chamados.has("espelhos"), "espelhos: os dois cobertos, e continuam depois de cumprido")
	await _novo("espelhos")
	ok(not cv._panos[0].visible and not cv._panos[1].visible, "espelhos: chamado novo descobre")
	n._limpar_chamado("espelhos")
	# fusíveis
	await _novo("fusiveis")
	n._fus_ordem = [1, 0, 2]
	ok(not lamp.visible and cv._luz_quadro.visible and cv._alavancas[0].rotation.z < -0.9, "fusíveis: alavancas caídas, lâmpada apagada")
	await _vai("ch_fus_1")
	await create_timer(0.2).timeout
	ok(cv._alavancas[1].rotation.z > 0.3 and cv._luzinhas[1].emission.g > 0.9, "fusíveis: a certa sobe e fica verde")
	await _vai("ch_fus_2")
	ok(cv._som_quadro.stream.resource_path.ends_with("fusivel_estalo.ogg"), "fusíveis: errou, estalo")
	await create_timer(0.3).timeout
	ok(cv._alavancas[1].rotation.z < -0.9, "fusíveis: errou, tudo caiu")
	cv._som_quadro.stop()
	await _vai("ch_fus_0")
	ok(cv._som_quadro.playing, "fusíveis: errar com tudo desligado também estala")
	for i in [1, 0, 2]:
		await _vai("ch_fus_%d" % i)
	await create_timer(0.3).timeout
	ok(not n.chamados.has("fusiveis") and lamp.visible and cv._alavancas[2].rotation.z > 0.3, "fusíveis: cumprido, luz do porão volta")
	# sineta
	await _novo("sino")
	await _vai("ch_sino")
	await create_timer(0.3).timeout
	ok(not n.chamados.has("sino") and cv._sino_t < 1.0 and absf(cv._sino.rotation.x) > 0.05 and main.get_node("CasaVelorio/Som")._sino.playing, "sineta: toca e balança")
	print("CHAMADOS VISUAL: %s" % ("OK" if falhas == 0 else "%d FALHAS" % falhas))
	quit(0 if falhas == 0 else 1)
