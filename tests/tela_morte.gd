extends SceneTree
# Tela de morte: morre (solo = todos morreram), aparece "VOCÊ MORREU" com botões;
# "Jogar de novo" do anfitrião recomeça sozinho com a MESMA dificuldade; "Outra dificuldade"
# abre o menu na escolha de dificuldade. Com CAPTURA=1 no ambiente salva prints em user://.
var f := 0
var fase := 0
var falhas := 0
var cap := OS.get_environment("CAPTURA") == "1"
func ok(c: bool, m: String) -> void:
	print(("OK   " if c else "FALHA ") + m)
	if not c: falhas += 1
func _initialize() -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main); current_scene = main
func _tf() -> Node:
	return get_first_node_in_group("tela_fim")
func _shot(nome: String) -> void:
	if cap:
		root.get_viewport().get_texture().get_image().save_png("user://%s.png" % nome)
func _process(_d: float) -> bool:
	f += 1
	if fase == 0 and f == 5:
		current_scene._on_host_requested("A", 2, true); fase = 1; f = 0
	elif fase == 1 and f == (760 if cap else 120):
		ok(_tf() != null, "tela_fim existe")
		var p = get_nodes_in_group("players")[0]
		p._server_set_player_dead()   # solo: morreu = todos morreram
		fase = 2; f = 0
	elif fase == 2 and f == 30:
		_shot("morte_1")
	elif fase == 2 and f == 200:
		var tf := _tf()
		ok(tf._ativo and tf._todos, "tela ativa e marcada como todos mortos")
		ok(tf._titulo.text == "VOCÊ MORREU", "titulo VOCÊ MORREU")
		ok(tf._caixa_botoes.visible and tf._caixa_botoes.get_child_count() >= 3, "3 botões visíveis")
		ok(Input.mouse_mode == Input.MOUSE_MODE_VISIBLE, "cursor solto")
		_shot("morte_2")
		tf._jogar_de_novo(); fase = 3; f = 0
	elif fase == 3 and f == 150:
		var ps := get_nodes_in_group("players")
		var h = current_scene.get_node_or_null("Historia")
		var menu = current_scene.get_node_or_null("UI/Menu")
		ok(ps.size() == 1 and not ps[0].is_dead, "recomeçou com jogador vivo")
		ok(h != null and h.dificuldade() == 2 and h.solo(), "mesma dificuldade (2) e solo")
		ok(menu != null and not menu.visible, "menu escondido")
		ok(not _tf()._ativo, "tela de morte limpa na partida nova")
		current_scene.ir_ao_menu("", "dificuldade", true); fase = 4; f = 0
	elif fase == 4 and f == 30:
		var menu = current_scene.get_node_or_null("UI/Menu")
		var tela_dif = menu._telas.get("dificuldade") if menu else null
		ok(menu != null and menu.visible, "voltou ao menu")
		ok(tela_dif != null and tela_dif.visible, "abriu a escolha de dificuldade")
		ok(get_nodes_in_group("players").is_empty(), "sem jogadores velhos")
		print("TELA_MORTE: ", "OK" if falhas == 0 else "%d falhas" % falhas)
		quit(falhas)
	return false
