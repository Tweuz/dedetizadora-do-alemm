extends SceneTree
# Final do jogo: "final" = true roda a cutscene (câmera na sala do pentagrama), créditos e a tela
# com Jogar de novo / Outro mapa (desabilitado) / Outra dificuldade / Menu / Sair.
# Com CAPTURA=1 salva prints em user:// (fim_N.png).
var f := 0
var fase := 0
var falhas := 0
var t0 := 0
var cap := OS.get_environment("CAPTURA") == "1"
var tiros := [3.0, 6.0, 9.0, 11.5, 13.5, 17.0]
var prox := 0
func ok(c: bool, m: String) -> void:
	print(("OK   " if c else "FALHA ") + m)
	if not c: falhas += 1
func _initialize() -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main); current_scene = main
func _tf() -> Node:
	return get_first_node_in_group("tela_fim")
func _seg() -> float:
	return (Time.get_ticks_msec() - t0) / 1000.0
func _process(_d: float) -> bool:
	f += 1
	if fase == 0 and f == 5:
		current_scene._on_host_requested("A", 1, true); fase = 1; f = 0
	elif fase == 1 and f == (760 if cap else 120):
		var h = current_scene.get_node("Historia")
		h._definir("pentagrama_completo", true)
		h._definir("final", true)
		t0 = Time.get_ticks_msec()
		fase = 2
	elif fase == 2:
		var tf := _tf()
		if prox < tiros.size() and _seg() >= tiros[prox]:
			if prox == 1:
				ok(tf._cam != null and tf._cam.current, "câmera da cena ativa")
				ok(get_first_node_in_group("ghost") == null, "padre removido")
				var p = get_nodes_in_group("players")[0]
				ok(p.cutscene_lock, "jogador travado")
			if cap:
				root.get_viewport().get_texture().get_image().save_png("user://fim_%d.png" % prox)
			prox += 1
		if _seg() > 30.0:
			var bs: Array = tf._raiz.find_children("*", "Button", true, false)
			var textos: Array = bs.map(func(b): return b.text)
			ok(bs.size() == 5, "5 botões (%s)" % [textos])
			var mapa = bs.filter(func(b): return b.text.begins_with("OUTRO MAPA"))
			ok(mapa.size() == 1 and mapa[0].disabled, "outro mapa desabilitado")
			ok(Input.mouse_mode == Input.MOUSE_MODE_VISIBLE, "cursor solto")
			ok(tf._cena_fim == null, "cena da câmera apagada")
			if cap:
				root.get_viewport().get_texture().get_image().save_png("user://fim_opcoes.png")
			print("FINAL_JOGO: ", "OK" if falhas == 0 else "%d falhas" % falhas)
			quit(falhas)
	return false
